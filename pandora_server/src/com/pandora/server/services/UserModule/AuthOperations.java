package com.pandora.server.services.UserModule;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import com.pandora.server.services.AuthService;

/**
 * 认证与凭据管理的业务实现：登录、当前身份校验、退出与刷新事务内逻辑。
 *
 * <p>原 {@code AuthService} 实现整块搬入；公开门面
 * {@link com.pandora.server.services.AuthService} 保留原入口与事务属性。
 * 本类直接依赖 {@link AuthSessionOperations}，不依赖门面，避免依赖环。
 */
@Component
public class AuthOperations {

    private static final String RATE_LIMITED_MESSAGE = "登录尝试暂不可用，请稍后再试";

    private final UserRepository users;
    private final AuthSessionOperations sessions;
    private final LoginAttemptGuard guard;
    private final AuthMetrics metrics;
    private final Clock clock;

    @Autowired
    public AuthOperations(UserRepository users,
                          AuthSessionOperations sessions,
                          LoginAttemptGuard guard,
                          AuthMetrics metrics,
                          Clock clock) {
        this.users = users;
        this.sessions = sessions;
        this.guard = guard;
        this.metrics = metrics;
        this.clock = clock;
    }

    /**
     * 员工端登录（事务由门面承担）。
     */
    public AuthDtos.LoginResult login(String username, String password, String source) {
        return authenticate(username, password, source, false);
    }

    /**
     * 管理端登录：与员工端共用凭据校验，通过后签发管理端通道会话。
     *
     * <p>只有通过职位准入的账号可取得管理端会话。
     */
    public AuthDtos.LoginResult loginAdminConsole(String username, String password, String source) {
        return authenticate(username, password, source, true);
    }

    public AuthDtos.LoginResult authenticate(String username, String password, String source,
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
        if (adminConsole) requireWebAdmission(user);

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
     * 刷新事务内逻辑：校验刷新凭据、解析在职用户并在停用时执行防御性撤销。
     *
     * <p>由门面 {@code AuthSessionService.executeRefresh} 的代理事务调用；
     * 返回拒绝决策而不是在事务内抛出——停用账号的防御性撤销属于已审定的
     * 安全拒绝结果，随本次事务提交，调用方随后才抛统一 401。
     *
     * @param authorization 携带刷新凭据的原始请求头
     */
    public AuthSessionService.RefreshOutcome refreshInTransaction(String authorization) {
        Optional<AuthSessionService.IssuedSession> refreshed = sessions.refresh(authorization);
        if (refreshed.isEmpty()) {
            return AuthSessionService.RefreshOutcome.rejected(unauthenticated());
        }
        AuthSessionService.IssuedSession issued = refreshed.get();
        User user;
        try {
            user = activeUser(issued.session().getUserId());
        } catch (BusinessException unavailable) {
            // 返回拒绝决策而不是在事务内抛出：回调正常结束，撤销随本次
            // 事务提交；调用方随后收到统一的 401。
            sessions.revokeAllOf(issued.session().getUserId());
            return AuthSessionService.RefreshOutcome.rejected(unavailable);
        }
        return AuthSessionService.RefreshOutcome.accepted(new AuthDtos.LoginResult(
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
     * @param adminConsole 是否要求管理端通道
     */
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
     * <p>管理端通道请求复核当前职位。
     */
    public long currentActorId(String authorization) {
        return requireAuthenticated(authorization, false).user().getId();
    }

    /**
     * 退出当前会话。撤销是服务端动作，重复退出不恢复凭据。
     */
    public void logout(String authorization) {
        sessions.revoke(authorization);
        metrics.record(AuthMetrics.Event.LOGOUT, null, null, null);
    }

    private Authenticated requireAuthenticated(String authorization, boolean adminConsole) {
        AuthSession session = sessions.resolve(authorization).orElseThrow(AuthOperations::unauthenticated);
        User user = activeUser(session.getUserId());
        if (adminConsole && session.getChannel() != AuthChannel.ADMIN) {
            throw BusinessException.adminAdmissionDenied();
        }
        if (session.getChannel() == AuthChannel.ADMIN) requireWebAdmission(user);
        return new Authenticated(user, session);
    }

    private static void requireWebAdmission(User user) {
        Position position = user.getPosition();
        if (position == null || !PermissionEvaluator.canEnterAdmin(position.role())) {
            throw BusinessException.adminAdmissionDenied("仅管理员可以登录管理端");
        }
    }

    private User activeUser(Long userId) {
        return users.findById(userId)
                .filter(User::isActive)
                .orElseThrow(AuthOperations::unauthenticated);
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
}
