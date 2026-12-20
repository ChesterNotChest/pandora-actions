package com.pandora.server.services.UserModule;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import java.util.function.Supplier;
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
    private final TransactionTemplate readTransaction;
    private final TransactionTemplate writeTransaction;

    /** 既有直接构造测试兼容：无事务管理器时顺序执行短读取与短写入步骤。 */
    public AuthOperations(UserRepository users,
                          AuthSessionOperations sessions,
                          LoginAttemptGuard guard,
                          AuthMetrics metrics,
                          Clock clock) {
        this(users, sessions, guard, metrics, clock, null);
    }

    @Autowired
    public AuthOperations(UserRepository users,
                          AuthSessionOperations sessions,
                          LoginAttemptGuard guard,
                          AuthMetrics metrics,
                          Clock clock,
                          PlatformTransactionManager transactions) {
        this.users = users;
        this.sessions = sessions;
        this.guard = guard;
        this.metrics = metrics;
        this.clock = clock;
        if (transactions == null) {
            this.readTransaction = null;
            this.writeTransaction = null;
        } else {
            TransactionTemplate read = new TransactionTemplate(transactions);
            read.setReadOnly(true);
            this.readTransaction = read;
            this.writeTransaction = new TransactionTemplate(transactions);
        }
    }

    /**
     * 员工端登录：短只读读取、事务外口令校验、短写事务当前事实复核与签发。
     */
    public AuthDtos.LoginResult login(String username, String password, String source) {
        return authenticate(username, password, source, false);
    }

    /**
     * 管理端登录：与员工端共用凭据校验，通过后签发管理端通道会话。
     *
     * <p>只有通过当前职位准入的账号可取得管理端会话。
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

        // 短只读事务只读账号事实；事务结束即释放连接，供后续 BCrypt 在事务外执行。
        User user = inReadTransaction(() -> users.findByUsername(account).orElse(null));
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

        boolean needsUpgrade = users.passwordNeedsUpgrade(user);
        // 升级散列与口令比对同样在数据库事务/连接之外计算。
        String upgradedHash = needsUpgrade ? users.encodePassword(password) : null;

        LoginIssued issued;
        try {
            issued = inWriteTransaction(() ->
                    revalidateAndIssue(user, adminConsole, needsUpgrade, upgradedHash));
        } catch (CurrentFactRejected rejected) {
            // 短写事务已回滚：统一失败契约与频控记录按原失败路径处理。
            throw fail(source, account);
        }

        guard.recordSuccess(account);
        metrics.record(AuthMetrics.Event.SUCCESS, source, account, null);
        String admission = adminConsole
                ? AuthDtos.ADMISSION_GRANTED
                : AuthDtos.ADMISSION_NOT_APPLICABLE;
        return new AuthDtos.LoginResult(
                issued.issued().token(),
                expiresAt(issued.issued().session()),
                toAuthUser(user.getId(), user.getUsername(), user.getRealName(), issued.position()),
                admission,
                issued.issued().refreshToken());
    }

    /**
     * 同一短写事务：锁账号行并当前读复核存在/启用/当前散列/管理端职位，再按需条件
     * 升级散列并写会话。任一步失败整体回滚。
     */
    private LoginIssued revalidateAndIssue(User snapshot, boolean adminConsole,
                                           boolean needsUpgrade, String upgradedHash) {
        long userId = snapshot.getId();
        String verifiedHash = snapshot.getPasswordHash();
        users.lockById(userId);
        UserRepository.FreshLoginFacts fresh = users.findFreshLoginFacts(userId)
                .orElseThrow(CurrentFactRejected::new);
        if (fresh.status() != AccountStatus.ENABLED
                || fresh.passwordHash() == null
                || !fresh.passwordHash().equals(verifiedHash)) {
            throw new CurrentFactRejected();
        }
        if (adminConsole) requireWebAdmission(fresh.position());
        if (needsUpgrade) {
            int updated = users.replacePasswordHashIfCurrent(
                    userId, verifiedHash, upgradedHash, clock.instant());
            if (updated != 1) {
                throw new CurrentFactRejected();
            }
        }
        AuthChannel channel = adminConsole ? AuthChannel.ADMIN : AuthChannel.FIELD;
        AuthSessionService.IssuedSession issued = sessions.issue(userId, channel);
        return new LoginIssued(issued, fresh.position());
    }

    private <T> T inReadTransaction(Supplier<T> operation) {
        return readTransaction == null
                ? operation.get()
                : readTransaction.execute(status -> operation.get());
    }

    private <T> T inWriteTransaction(Supplier<T> operation) {
        return writeTransaction == null
                ? operation.get()
                : writeTransaction.execute(status -> operation.get());
    }

    /** 短写事务内当前事实不再成立时的内部回滚信号，对外映射为统一凭据失败。 */
    private static final class CurrentFactRejected extends RuntimeException {
        private CurrentFactRejected() {
            super(null, null, false, false);
        }
    }

    private record LoginIssued(AuthSessionService.IssuedSession issued, Position position) {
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
        requireWebAdmission(user.getPosition());
    }

    private static void requireWebAdmission(Position position) {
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
        return toAuthUser(user.getId(), user.getUsername(), user.getRealName(), user.getPosition());
    }

    private static AuthDtos.AuthUser toAuthUser(long id, String username, String realName,
                                                Position position) {
        return new AuthDtos.AuthUser(
                id,
                username,
                realName,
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
