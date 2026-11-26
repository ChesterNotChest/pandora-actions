package com.pandora.server.services;
import com.pandora.server.services.UserModule.AuthSessionOperations;

import com.pandora.server.services.UserModule.CurrentActorPort;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.services.UserModule.AuthOperations;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;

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
 *
 * <p>本类是公开 Service 门面：保留原入口与事务属性；业务实现位于
 * {@link AuthOperations}（{@code services.UserModule} 包），它直接依赖
 * {@code AuthSessionOperations}。刷新走
 * {@link AuthSessionService#executeRefresh} 的代理事务，事务结束后才抛
 * 统一拒绝异常。
 */
@Service
public class AuthService {

    private final AuthSessionService sessions;
    private final AuthOperations operations;

    /**
     * 门面注入真实实现对象与会话门面；刷新经会话门面的代理事务执行。
     */
    @Autowired
    public AuthService(AuthSessionService sessions, AuthOperations operations) {
        this.sessions = sessions;
        this.operations = operations;
    }

    /**
     * 既有直接构造测试兼容：按原参数组装认证实现，并将会话门面的刷新
     * 事务内逻辑回接为本次组装的实现（同一实例，行为与原单类一致）。
     */
    public AuthService(UserRepository users, AuthSessionService sessions,
                       LoginAttemptGuard guard, AuthMetrics metrics, Clock clock) {
        this(sessions, new AuthOperations(users, sessions.operations, guard, metrics, clock));
        sessions.authOperations = this.operations;
    }

    /**
     * 员工端登录。
     */
    @Transactional
    public AuthDtos.LoginResult login(String username, String password, String source) {
        return operations.login(username, password, source);
    }

    /**
     * 管理端登录：与员工端共用凭据校验，通过后签发管理端通道会话。
     *
     * <p>不按职位准入：员工凭有效凭据同样取得管理端会话与 GRANTED 结论。
     */
    @Transactional
    public AuthDtos.LoginResult loginAdminConsole(String username, String password, String source) {
        return operations.loginAdminConsole(username, password, source);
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
        AuthSessionService.RefreshOutcome outcome = sessions.executeRefresh(authorization);
        if (outcome.failure() != null) {
            // 401 必须在事务提交/回滚完成之后再抛：停用账号的防御性撤销
            // 属于已审定的安全拒绝结果，不能随拒绝异常一起回滚。
            throw outcome.failure();
        }
        return outcome.result();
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
        return operations.currentSession(authorization, adminConsole);
    }

    /**
     * 供共享 {@code CurrentActorPort} 使用的当前操作者标识。
     *
     * <p>管理端会话只校验会话本身，不按当前职位复核；职位变化不会使会话失效。
     */
    @Transactional(readOnly = true)
    public long currentActorId(String authorization) {
        return operations.currentActorId(authorization);
    }

    /**
     * 退出当前会话。撤销是服务端动作，重复退出不恢复凭据。
     */
    @Transactional
    public void logout(String authorization) {
        operations.logout(authorization);
    }
}
