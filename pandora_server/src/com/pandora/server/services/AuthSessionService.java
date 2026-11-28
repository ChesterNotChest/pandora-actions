package com.pandora.server.services;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.repositories.UserRepository.AuthSessionRepository;

import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.services.UserModule.AuthOperations;
import com.pandora.server.services.UserModule.AuthSessionOperations;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.util.Optional;

/**
 * 会话凭据的签发、解析、刷新与撤销。
 *
 * <h2>不透明随机串 + 服务端登记</h2>
 *
 * <p>规格要求退出后服务端撤销凭据。自包含签名令牌在服务端不留痕，退出时无从
 * 撤销，因此这里签发 32 字节随机串，只把摘要写进 {@code auth_session}。
 * 令牌本身不携带身份，也不可从摘要还原。
 *
 * <h2>访问凭据与员工端长期刷新凭据</h2>
 *
 * <p>所有访问凭据都有确定的绝对到期时刻，解析时只做「现在是否早于它」的
 * 判断。员工端（{@link AuthChannel#FIELD}）登录时另发一枚不随时间到期的
 * 刷新凭据；访问凭据过期后，APP 用刷新凭据换取新的访问凭据，而不是重新输入
 * 密码。刷新凭据只在显式退出、改密、重置、停用等安全撤销时失效，因此从用户
 * 视角只有主动登出（及安全失效）才会结束登录。管理端（{@link AuthChannel#ADMIN}）
 * 没有刷新凭据，仍按签发时的绝对到期时刻失效。
 *
 * <p>刷新只签发新的访问记录，不改变刷新凭据本身，也不会让已撤销的会话恢复；
 * 退出时同一刷新凭据下的全部访问记录一并撤销。改造前签发、没有刷新摘要的
 * 历史会话不能刷新，过期后仍按未认证处理。
 *
 * <p>本类是公开 Service 门面：保留原入口与事务属性；业务实现位于
 * {@link AuthSessionOperations}（{@code services.UserModule} 包），它同时是
 * 生产 {@code SessionRevocation} 的唯一实现。本类另承载刷新的代理事务
 * {@link #executeRefresh}，供 {@code AuthService.refresh} 在事务提交后才抛
 * 统一拒绝异常。
 */
@Service
public class AuthSessionService {

    /** 会话实现；包内可见，供 {@code AuthService} 遗留构造器回接。 */
    final AuthSessionOperations operations;

    /** 刷新事务内逻辑；由 {@code AuthService} 遗留构造器回接或生产装配注入。 */
    AuthOperations authOperations;

    private final PlatformTransactionManager transactionManager;

    /**
     * 门面注入真实实现对象与刷新事务内逻辑；事务管理器为空时
     * {@link #executeRefresh} 直接执行（既有直接构造测试路径）。
     */
    @Autowired
    public AuthSessionService(AuthSessionOperations operations,
                              AuthOperations authOperations,
                              PlatformTransactionManager transactionManager) {
        this.operations = operations;
        this.authOperations = authOperations;
        this.transactionManager = transactionManager;
    }

    /**
     * 既有直接构造测试兼容：仓储 + 时钟 + 有效期直接组装会话实现。
     * 刷新事务内逻辑由 {@code AuthService} 的遗留构造器回接。
     */
    public AuthSessionService(AuthSessionRepository sessions, Clock clock, long sessionSeconds) {
        this(new AuthSessionOperations(sessions, clock, sessionSeconds), null, null);
    }

    /**
     * 签发一条新会话。
     *
     * <p>员工端额外生成一枚长期刷新凭据；管理端不生成。两者都只保存摘要，
     * 原文只在此刻交付一次。
     *
     * @param userId  持有者
     * @param channel 签发通道
     * @return 明文访问令牌、员工端刷新令牌与已持久化的会话记录
     */
    @Transactional
    public IssuedSession issue(long userId, AuthChannel channel) {
        return operations.issue(userId, channel);
    }

    /**
     * 按 {@code Authorization} 头解析当前有效的访问凭据。
     *
     * <p>缺失、格式不对、不存在、已撤销与已过期一律返回空；调用方按未认证
     * 处理，不区分是哪一种。本方法只校验访问凭据，不刷新、不顺延。
     *
     * @param authorization 原始请求头
     */
    @Transactional(readOnly = true)
    public Optional<AuthSession> resolve(String authorization) {
        return operations.resolve(authorization);
    }

    /**
     * 用员工端长期刷新凭据换取新的访问凭据。
     *
     * <p>刷新凭据必须存在、属于员工端且未撤销。旧访问记录不会被改成可用，
     * 也不会被顺延；刷新签发一条新的访问记录，登录状态本身延续。刷新凭据
     * 始终只以摘要查找，明文不落库。
     *
     * <p>本事务使用 {@code READ_COMMITTED}：家族撤销检查必须看到其他事务
     * 刚刚提交的撤销，不能沿用 REPEATABLE READ 的旧快照；否则并发退出后仍
     * 可能从快照里读到“未撤销”并签发新凭据。签发后的复查与访问解析的家族
     * 撤销检查共同兜底。
     *
     * @param authorization 携带刷新凭据的原始 {@code Authorization} 头
     * @return 新的访问凭据；刷新凭据无效时为空
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Optional<IssuedSession> refresh(String authorization) {
        return operations.refresh(authorization);
    }

    /**
     * 撤销当前凭据。幂等且单向。
     *
     * <p>如果当前访问凭据属于员工端长期会话，本次撤销覆盖同一刷新凭据下的
     * 全部访问记录，避免只退出一枚短期访问凭据而让长期会话继续刷新。
     *
     * @param authorization 原始请求头
     * @return 是否确实有可用记录被本次调用撤销
     */
    @Transactional
    public boolean revoke(String authorization) {
        return operations.revoke(authorization);
    }

    /**
     * 撤销某用户的全部可用会话。改密、重置与停用都经这一条；员工端的
     * 长期刷新凭据也随所在行一起撤销。
     */
    @Transactional
    public void revokeAllOf(long userId) {
        operations.revokeAllOf(userId);
    }

    /**
     * 刷新的代理事务入口：REQUIRED、READ_COMMITTED，事务提交/回滚完成后
     * 才把结果（含拒绝决策）交还调用方。
     *
     * <p>{@code AuthService.refresh} 据此在事务结束后才抛统一拒绝异常，
     * 保证停用账号的防御性撤销不随拒绝异常回滚。没有事务管理器时直接执行
     * 同一业务顺序（既有直接构造测试路径，行为不变）。
     *
     * @param authorization 携带刷新凭据的原始 {@code Authorization} 头
     */
    public RefreshOutcome executeRefresh(String authorization) {
        if (transactionManager == null) {
            return authOperations.refreshInTransaction(authorization);
        }
        TransactionTemplate transaction = new TransactionTemplate(transactionManager);
        transaction.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
        return transaction.execute(status -> authOperations.refreshInTransaction(authorization));
    }

    /**
     * 令牌摘要。只对摘要落库与比对，明文不留存。
     */
    public static String digest(String token) {
        return AuthSessionOperations.digest(token);
    }

    static Optional<String> rawToken(String authorization) {
        return AuthSessionOperations.rawToken(authorization);
    }

    /**
     * 一次签发的内部结果。
     *
     * @param token        明文访问令牌；不得写入日志
     * @param refreshToken 员工端明文刷新令牌；管理端为空；不得写入日志
     * @param session      已持久化的会话记录
     */
    public record IssuedSession(String token, String refreshToken, AuthSession session) {

        /** 两枚明文令牌都不得经默认 record {@code toString()} 进入日志。 */
        @Override
        public String toString() {
            return "IssuedSession(userId=" + (session == null ? null : session.getUserId())
                    + ", expiresAt=" + (session == null ? null : session.getExpiresAt())
                    + ", refreshable=" + (refreshToken != null)
                    + ", token=<redacted>, refreshToken=<redacted>)";
        }
    }

    /**
     * 刷新事务的结果：成功载荷或已审定的拒绝决策。
     *
     * @param result  刷新成功后的登录结果；拒绝时为空
     * @param failure 统一拒绝异常；成功时为空
     */
    public record RefreshOutcome(AuthDtos.LoginResult result, BusinessException failure) {

        public static RefreshOutcome accepted(AuthDtos.LoginResult result) {
            return new RefreshOutcome(result, null);
        }

        public static RefreshOutcome rejected(BusinessException failure) {
            return new RefreshOutcome(null, failure);
        }
    }
}
