package com.pandora.server.services;




import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;

/**
 * 认证与凭据管理：登录、当前身份校验、退出。
 *
 * <h2>登录失败对外只有一种样子</h2>
 *
 * <p>账号不存在、口令错误、账号已停用产生同一个 code、HTTP 状态与安全文案，
 * 并且三条路径都执行一次 BCrypt 比对。少了等价比对，「不存在」那条路径会
 * 快上几个数量级，用响应时间就能枚举账号。
 *
 * <h2>防护在凭据之前</h2>
 *
 * <p>先问防护、再比对凭据。反过来的话，持有一个正确口令就能穿过防护继续
 * 试探别的账号。被防护挡下的尝试继续计入失败。
 *
 * <h2>管理端准入不按职位拦截</h2>
 *
 * <p>凭据、账号有效性与既有登录限制通过后，任何职位都签发管理端通道会话，
 * 并在登录/当前会话响应中给出 {@code adminAdmission=GRANTED}。管理端通道的
 * 后续请求只校验会话与通道，不按当前职位复核，也不因职位变化撤销会话；
 * 资源操作仍由权限矩阵按当前职位判定。员工端通道不受影响。
 */
@Service
public class AuthService {

    private static final String RATE_LIMITED_MESSAGE = "登录尝试暂不可用，请稍后再试";

    private final UserRepository users;
    private final AuthSessionService sessions;
    private final LoginAttemptGuard guard;
    private final AuthMetrics metrics;
    private final Clock clock;
    private final PlatformTransactionManager transactionManager;

    /**
     * 兼容既有直接构造测试：没有事务管理器时由调用方/测试控制事务，
     * 刷新仍按同一业务顺序执行。
     */
    public AuthService(UserRepository users,
                       AuthSessionService sessions,
                       LoginAttemptGuard guard,
                       AuthMetrics metrics,
                       Clock clock) {
        this(users, sessions, guard, metrics, clock, null);
    }

    @Autowired
    public AuthService(UserRepository users,
                       AuthSessionService sessions,
                       LoginAttemptGuard guard,
                       AuthMetrics metrics,
                       Clock clock,
                       PlatformTransactionManager transactionManager) {
        this.users = users;
        this.sessions = sessions;
        this.guard = guard;
        this.metrics = metrics;
        this.clock = clock;
        this.transactionManager = transactionManager;
    }

    /**
     * 员工端登录。
     */
    @Transactional
    public AuthDtos.LoginResult login(String username, String password, String source) {
        return authenticate(username, password, source, false);
    }

    /**
     * 管理端登录：与员工端共用凭据校验，通过后签发管理端通道会话。
     *
     * <p>不按职位准入：员工凭有效凭据同样取得管理端会话与 GRANTED 结论。
     */
    @Transactional
    public AuthDtos.LoginResult loginAdminConsole(String username, String password, String source) {
        return authenticate(username, password, source, true);
    }

    private AuthDtos.LoginResult authenticate(String username, String password, String source,
                                              boolean adminConsole) {
        String account = normalize(username);
        Optional<Duration> guarded = guard.guardFor(account, source);
        if (guarded.isPresent()) {
            metrics.record(AuthMetrics.Event.REJECTED, source, account, guarded.get());
            guard.recordRejected(account, source);
            throw rateLimited();
        }
        metrics.record(AuthMetrics.Event.ATTEMPT, source, account, null);

        User user = users.findByUsername(account).orElse(null);
        if (user == null) {
            // 等价比对：抹平「账号不存在」与真实 BCrypt 比对的耗时差。
            compareUnknownPassword(password);
            throw fail(source, account);
        }
        if (!passwordMatches(user, password) || !user.isActive()) {
            // 口令错误与停用账号合并处理；停用账号也先跑一次真实比对。
            throw fail(source, account);
        }

        if (users.passwordNeedsUpgrade(user)) {
            // 提高工作因子后的一次性重算：用的是本次登录提供的明文。
            user = users.saveWithPassword(user, password);
        }

        guard.recordSuccess(account);
        AuthChannel channel = adminConsole ? AuthChannel.ADMIN : AuthChannel.FIELD;
        AuthSessionService.IssuedSession issued = sessions.issue(user.getId(), channel);
        metrics.record(AuthMetrics.Event.SUCCESS, source, account, null);

        String admission = adminConsole
                ? AuthDtos.ADMISSION_GRANTED
                : AuthDtos.ADMISSION_NOT_APPLICABLE;
        return new AuthDtos.LoginResult(
                issued.token(),
                expiresAt(issued.session()),
                toAuthUser(user),
                admission,
                issued.refreshToken());
    }

    /**
     * 用员工端长期刷新凭据换取新的访问凭据。
     *
     * <p>刷新凭据只由员工端登录签发；管理端没有刷新能力。刷新记录已撤销、
     * 账号已停用或凭据无效时一律返回统一 401；停用账号还会撤销其全部会话。
     * 刷新不会让旧访问凭据重新可用，也不会恢复已撤销的记录。
     *
     * <p>刷新事务使用 {@code READ_COMMITTED}，使家族撤销检查看到并发退出/
     * 停用已提交的最新状态，而不是本事务开始时的旧快照。
     *
     * @param authorization 携带刷新凭据的原始请求头
     */
    public AuthDtos.LoginResult refresh(String authorization) {
        RefreshOutcome outcome = executeRefresh(authorization);
        if (outcome.failure() != null) {
            // 401 必须在事务提交/回滚完成之后再抛：停用账号的防御性撤销
            // 属于已审定的安全拒绝结果，不能随拒绝异常一起回滚。
            throw outcome.failure();
        }
        return outcome.result();
    }

    private RefreshOutcome executeRefresh(String authorization) {
        if (transactionManager == null) {
            return refreshInTransaction(authorization);
        }
        TransactionTemplate transaction = new TransactionTemplate(transactionManager);
        transaction.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
        return transaction.execute(status -> refreshInTransaction(authorization));
    }

    private RefreshOutcome refreshInTransaction(String authorization) {
        Optional<AuthSessionService.IssuedSession> refreshed = sessions.refresh(authorization);
        if (refreshed.isEmpty()) {
            return RefreshOutcome.rejected(unauthenticated());
        }
        AuthSessionService.IssuedSession issued = refreshed.get();
        User user;
        try {
            user = activeUser(issued.session().getUserId());
        } catch (BusinessException unavailable) {
            // 返回拒绝决策而不是在事务内抛出：回调正常结束，撤销随本次
            // 事务提交；调用方随后收到统一的 401。
            sessions.revokeAllOf(issued.session().getUserId());
            return RefreshOutcome.rejected(unavailable);
        }
        return RefreshOutcome.accepted(new AuthDtos.LoginResult(
                issued.token(),
                expiresAt(issued.session()),
                toAuthUser(user),
                AuthDtos.ADMISSION_NOT_APPLICABLE,
                issued.refreshToken()));
    }

    /**
     * 校验当前访问会话并返回当前身份。
     *
     * <p>本方法不刷新、不顺延：访问凭据过期后由员工端用长期刷新凭据换取
     * 新访问凭据；管理端没有刷新能力，过期即失效。
     *
     * @param adminConsole 是否要求管理端通道（不按职位复核）
     */
    @Transactional(readOnly = true)
    public AuthDtos.SessionInfo currentSession(String authorization, boolean adminConsole) {
        Authenticated authenticated = requireAuthenticated(authorization, adminConsole);
        return new AuthDtos.SessionInfo(
                expiresAt(authenticated.session()),
                toAuthUser(authenticated.user()),
                adminConsole ? AuthDtos.ADMISSION_GRANTED : AuthDtos.ADMISSION_NOT_APPLICABLE);
    }

    /**
     * 供共享 {@code CurrentActorPort} 使用的当前操作者标识。
     *
     * <p>管理端会话只校验会话本身，不按当前职位复核；职位变化不会使会话失效。
     */
    @Transactional(readOnly = true)
    public long currentActorId(String authorization) {
        AuthSession session = sessions.resolve(authorization).orElseThrow(AuthService::unauthenticated);
        User user = activeUser(session.getUserId());
        return user.getId();
    }

    /**
     * 退出当前会话。撤销是服务端动作，重复退出不恢复凭据。
     */
    @Transactional
    public void logout(String authorization) {
        sessions.revoke(authorization);
        metrics.record(AuthMetrics.Event.LOGOUT, null, null, null);
    }

    private Authenticated requireAuthenticated(String authorization, boolean adminConsole) {
        AuthSession session = sessions.resolve(authorization).orElseThrow(AuthService::unauthenticated);
        User user = activeUser(session.getUserId());
        if (adminConsole && session.getChannel() != AuthChannel.ADMIN) {
            // 员工端令牌不能冒充管理端通道；这是通道隔离，不是职位准入。
            throw BusinessException.adminAdmissionDenied();
        }
        return new Authenticated(user, session);
    }

    private User activeUser(Long userId) {
        return users.findById(userId)
                .filter(User::isActive)
                .orElseThrow(AuthService::unauthenticated);
    }

    private AuthDtos.AuthUser toAuthUser(User user) {
        Position position = user.getPosition();
        return new AuthDtos.AuthUser(
                user.getId(),
                user.getUsername(),
                user.getRealName(),
                position == null ? null : position.label());
    }

    private Instant expiresAt(AuthSession session) {
        return session.getExpiresAt();
    }

    private BusinessException fail(String source, String account) {
        metrics.record(AuthMetrics.Event.FAILURE, source, account, null);
        if (guard.recordFailure(account, source)) {
            metrics.record(AuthMetrics.Event.GUARD_TRIGGERED, source, account, null);
        }
        return unauthenticated();
    }

    private static BusinessException rateLimited() {
        return new BusinessException("RATE_LIMITED", 429, RATE_LIMITED_MESSAGE);
    }

    private static BusinessException unauthenticated() {
        return new BusinessException("UNAUTHENTICATED", 401, "登录信息无效或已过期");
    }

    /** 超长或其它非法字符令 BCrypt 拒绝时，也必须是统一的凭据失败。 */
    private boolean passwordMatches(User user, String password) {
        try {
            return users.passwordMatches(user, password);
        } catch (RuntimeException rejected) {
            return false;
        }
    }

    private void compareUnknownPassword(String password) {
        try {
            users.passwordMatchesUnknown(password);
        } catch (RuntimeException ignored) {
            // 等价比对失败不改变对外结果。
        }
    }

    private static String normalize(String username) {
        return username == null ? "" : username.trim();
    }

    private record Authenticated(User user, AuthSession session) {
    }

    private record RefreshOutcome(AuthDtos.LoginResult result, BusinessException failure) {

        private static RefreshOutcome accepted(AuthDtos.LoginResult result) {
            return new RefreshOutcome(result, null);
        }

        private static RefreshOutcome rejected(BusinessException failure) {
            return new RefreshOutcome(null, failure);
        }
    }
}
