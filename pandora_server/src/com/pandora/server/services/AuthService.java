package com.pandora.server.services;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.UserModule.AuthSessionOperations;

import com.pandora.server.services.UserModule.CurrentActorPort;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.Position;
import com.pandora.server.services.UserModule.AuthOperations;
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
 * <h2>管理端准入</h2>
 *
 * <p>仅通过凭据与账号有效性校验的管理员可以建立管理端会话。
 * 后续管理端请求重新检查当前角色，资源操作继续由权限矩阵判定。
 *
 * <p>本类是公开 Service 门面：登录入口不包外层事务，事务由
 * {@link AuthOperations} 内短只读/短写事务承担，口令哈希计算留在事务外；当前会话
 * 只读事务、刷新代理事务与退出事务保持不变。业务实现位于
 * {@link AuthOperations}（{@code services.UserModule} 包），它直接依赖
 * {@code AuthSessionOperations}。刷新走
 * {@link AuthSessionService#executeRefresh} 的代理事务，事务结束后才抛
 * 统一拒绝异常。
 */
@Service
public class AuthService {

    private final AuthSessionService sessions;
    private final AuthOperations operations;
    private final EmployeeContractExpiryReminderService reminders;

    /**
     * 门面注入真实实现对象与会话门面；刷新经会话门面的代理事务执行。
     */
    @Autowired
    public AuthService(AuthSessionService sessions, AuthOperations operations,
                       EmployeeContractExpiryReminderService reminders) {
        this.sessions = sessions;
        this.operations = operations;
        this.reminders = reminders;
    }

    /**
     * 既有直接构造测试兼容：按原参数组装认证实现，并将会话门面的刷新
     * 事务内逻辑回接为本次组装的实现（同一实例，行为与原单类一致）。
     */
    public AuthService(UserRepository users, AuthSessionService sessions,
                       LoginAttemptGuard guard, AuthMetrics metrics, Clock clock,
                       EmployeeContractExpiryReminderService reminders) {
        this(sessions, new AuthOperations(users, sessions.operations, guard, metrics, clock), reminders);
        sessions.authOperations = this.operations;
    }

    /**
     * 员工端登录；事务边界与口令哈希位置由 {@link AuthOperations} 承担。
     */
    public AuthDtos.LoginResult login(String username, String password, String source) {
        return operations.login(username, password, source);
    }

    /**
     * 管理端登录：与员工端共用凭据校验，通过后签发管理端通道会话。
     *
     * <p>持有效凭据的管理员可取得管理端会话与 GRANTED 结论。
     */
    public AuthDtos.LoginResult loginAdminConsole(String username, String password, String source) {
        AuthDtos.LoginResult result = operations.loginAdminConsole(username, password, source);
        if (Position.ADMIN.label().equals(result.user().position())) {
            reminders.onAdminLogin(result.user().userId());
        }
        return result;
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
     * @param adminConsole 是否要求管理端通道
     */
    @Transactional(readOnly = true)
    public AuthDtos.SessionInfo currentSession(String authorization, boolean adminConsole) {
        return operations.currentSession(authorization, adminConsole);
    }

    /**
     * 供共享 {@code CurrentActorPort} 使用的当前操作者标识。
     *
     * <p>管理端会话必须符合当前管理员准入要求。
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
