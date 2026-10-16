package com.pandora.server.tests;

import com.pandora.server.requests.AuthDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.AuthMetrics;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.LoginAttemptGuard;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.SessionRegistry;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 认证链路：统一失败、频控防护、管理端准入、本人改密、管理员重置、退出撤销。
 */
class AuthServiceTest {

    private static final String SOURCE = "203.0.113.9";

    private static final AtomicLong IDS = new AtomicLong(700);

    private final MutableClock clock = new MutableClock();
    private final InMemoryUserRepository repository = new InMemoryUserRepository();
    private final SessionRegistry sessions = new SessionRegistry(clock, 1);
    private final LoginAttemptGuard guard = new LoginAttemptGuard(clock, 5, 20, 60, 30, 120);
    private final PermissionService permissions = new PermissionService(new InMemoryRolePermissionRepository());
    private final AuthMetrics metrics = new AuthMetrics();

    private AuthService authService;

    @BeforeEach
    void setUp() {
        authService = new AuthService(repository, sessions, guard, permissions, metrics);
    }

    private User givenUser(String username, String password, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        repository.saveWithPassword(user, password);
        return user;
    }

    @Test
    @DisplayName("登录成功：签发可撤销的凭据，并给出当前身份")
    void successfulLoginIssuesToken() {
        User alice = givenUser("alice", "correct-horse", Position.STAFF);

        AuthDtos.LoginResult result = authService.login("alice", "correct-horse", SOURCE);

        assertNotNull(result.token());
        assertFalse(result.token().isBlank());
        assertEquals(alice.getId(), result.user().userId());
        assertEquals("员工", result.user().position());
        assertTrue(sessions.resolve(result.token()).isPresent());
    }

    @Test
    @DisplayName("三种失败输入产生同一对外结果：code、HTTP 状态与文案都一致")
    void loginFailuresAreIndistinguishable() {
        givenUser("alice", "correct-horse", Position.STAFF);
        User disabled = givenUser("carol", "correct-horse", Position.STAFF);
        disabled.setStatus(AccountStatus.DISABLED);
        repository.save(disabled);

        ApiException unknown = assertThrows(ApiException.class,
                () -> authService.login("nobody", "whatever", SOURCE));
        ApiException wrongPassword = assertThrows(ApiException.class,
                () -> authService.login("alice", "wrong", SOURCE));
        ApiException disabledAccount = assertThrows(ApiException.class,
                () -> authService.login("carol", "correct-horse", SOURCE));

        assertEquals(ApiException.UNAUTHENTICATED, unknown.getCode());
        assertEquals(unknown.getCode(), wrongPassword.getCode());
        assertEquals(unknown.getCode(), disabledAccount.getCode());
        assertEquals(unknown.getStatus(), wrongPassword.getStatus());
        assertEquals(unknown.getStatus(), disabledAccount.getStatus());
        assertEquals(unknown.getMessage(), wrongPassword.getMessage());
        assertEquals(unknown.getMessage(), disabledAccount.getMessage());
        // 文案不得转述可区分的服务端原话。
        assertFalse(unknown.getMessage().contains("不存在"));
        assertFalse(unknown.getMessage().contains("密码错误"));
        // 也不得靠字段差异区分。
        assertTrue(unknown.getFields().isEmpty());
        assertTrue(wrongPassword.getFields().isEmpty());
    }

    @Test
    @DisplayName("连续失败达阈值后，即使提交正确凭据也不放行")
    void guardBlocksEvenCorrectCredentials() {
        givenUser("alice", "correct-horse", Position.STAFF);
        for (int i = 0; i < 5; i++) {
            assertThrows(ApiException.class, () -> authService.login("alice", "wrong", SOURCE));
        }

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.login("alice", "correct-horse", SOURCE));

        assertEquals(ApiException.RATE_LIMITED, ex.getCode());
        assertEquals(429, ex.getStatus().value());
        // 防护不改变账号状态。
        assertEquals(AccountStatus.ENABLED, repository.findByUsername("alice").orElseThrow().getStatus());
    }

    @Test
    @DisplayName("防护到期后合法凭据可再次登录，无需改库")
    void guardRecoversAutomatically() {
        givenUser("alice", "correct-horse", Position.STAFF);
        for (int i = 0; i < 5; i++) {
            assertThrows(ApiException.class, () -> authService.login("alice", "wrong", SOURCE));
        }
        clock.advance(java.time.Duration.ofSeconds(121));

        AuthDtos.LoginResult result = authService.login("alice", "correct-horse", SOURCE);

        assertNotNull(result.token());
    }

    @Test
    @DisplayName("管理端登录：先验凭据，凭据不过时返回统一凭据失败，不提前进入准入")
    void adminLoginChecksCredentialFirst() {
        givenUser("staff", "correct-horse", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.loginAdminConsole("staff", "wrong", SOURCE));

        assertEquals(ApiException.UNAUTHENTICATED, ex.getCode());
    }

    @Test
    @DisplayName("凭据通过但职位不在准入名单：返回准入拒绝，不改写成凭据失败")
    void adminLoginDeniesStaffByPosition() {
        givenUser("staff", "correct-horse", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.loginAdminConsole("staff", "correct-horse", SOURCE));

        assertEquals(ApiException.FORBIDDEN, ex.getCode());
        assertEquals(403, ex.getStatus().value());
    }

    @Test
    @DisplayName("团队长及以上可进入管理端")
    void adminLoginAllowsLeadership() {
        givenUser("lead", "correct-horse", Position.TEAM_LEAD);

        AuthDtos.LoginResult result = authService.loginAdminConsole("lead", "correct-horse", SOURCE);

        assertTrue(sessions.resolve(result.token()).orElseThrow().channel() == SessionRegistry.Channel.ADMIN);
    }

    @Test
    @DisplayName("退出：服务端撤销凭据，重复退出不恢复")
    void logoutRevokesOnServer() {
        givenUser("alice", "correct-horse", Position.STAFF);
        AuthDtos.LoginResult result = authService.login("alice", "correct-horse", SOURCE);

        authService.logout(result.token(), SOURCE);
        authService.logout(result.token(), SOURCE);

        assertEquals(ApiException.UNAUTHENTICATED,
                assertThrows(ApiException.class,
                        () -> authService.requireAuthenticated(result.token())).getCode());
    }

    @Test
    @DisplayName("过期凭据按未认证处理")
    void expiredTokenIsUnauthenticated() {
        givenUser("alice", "correct-horse", Position.STAFF);
        AuthDtos.LoginResult result = authService.login("alice", "correct-horse", SOURCE);

        clock.advance(java.time.Duration.ofHours(2));

        assertThrows(ApiException.class, () -> authService.requireAuthenticated(result.token()));
    }

    @Test
    @DisplayName("账号停用后，已持有的凭据不再放行")
    void disabledAccountCannotUseExistingToken() {
        User alice = givenUser("alice", "correct-horse", Position.STAFF);
        AuthDtos.LoginResult result = authService.login("alice", "correct-horse", SOURCE);

        alice.setStatus(AccountStatus.DISABLED);
        repository.save(alice);

        assertThrows(ApiException.class, () -> authService.requireAuthenticated(result.token()));
    }

    @Test
    @DisplayName("本人改密：需核验当前口令；成功后新口令可用、旧口令失效")
    void changeOwnPasswordRequiresCurrentPassword() {
        User alice = givenUser("alice", "correct-horse", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.changeOwnPassword(alice, "not-my-password", "brand-new-password", SOURCE));
        assertEquals(ApiException.UNAUTHENTICATED, ex.getCode());
        // 失败不改变有效口令。
        assertNotNull(authService.login("alice", "correct-horse", SOURCE));

        authService.changeOwnPassword(alice, "correct-horse", "brand-new-password", SOURCE);

        assertNotNull(authService.login("alice", "brand-new-password", SOURCE));
        assertThrows(ApiException.class, () -> authService.login("alice", "correct-horse", SOURCE));
    }

    @Test
    @DisplayName("本人改密不接受过短的新口令，且不改变有效口令")
    void changeOwnPasswordRejectsWeakPassword() {
        User alice = givenUser("alice", "correct-horse", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.changeOwnPassword(alice, "correct-horse", "short", SOURCE));

        assertEquals(ApiException.VALIDATION_FAILED, ex.getCode());
        assertNotNull(authService.login("alice", "correct-horse", SOURCE));
    }

    @Test
    @DisplayName("管理员重置：生成新口令一次性交付，旧口令立即失效，旧会话全部撤销")
    void adminResetDeliversNewPasswordOnce() {
        User admin = givenUser("root", "admin-password", Position.ADMIN);
        User target = givenUser("bob", "bob-password", Position.STAFF);
        AuthDtos.LoginResult bobSession = authService.login("bob", "bob-password", SOURCE);

        UserDtos.InitialPasswordDelivered delivered = authService.resetPassword(admin, target.getId());

        assertEquals(target.getId(), delivered.userId());
        assertNotEquals("bob-password", delivered.initialPassword());
        assertTrue(delivered.initialPassword().length() >= 8);
        assertNotNull(authService.login("bob", delivered.initialPassword(), SOURCE));
        assertThrows(ApiException.class, () -> authService.login("bob", "bob-password", SOURCE));
        assertTrue(sessions.resolve(bobSession.token()).isEmpty());
    }

    @Test
    @DisplayName("非管理员重置：按管理员限制拦截，不生成也不返回新口令")
    void nonAdminCannotReset() {
        User founder = givenUser("founder", "founder-password", Position.FOUNDER);
        User target = givenUser("bob", "bob-password", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.resetPassword(founder, target.getId()));

        assertEquals(ApiException.FORBIDDEN, ex.getCode());
        assertNotNull(authService.login("bob", "bob-password", SOURCE));
    }

    @Test
    @DisplayName("重置不存在的用户：NOT_FOUND，与无权限分开")
    void resetMissingUserIsNotFound() {
        User admin = givenUser("root", "admin-password", Position.ADMIN);

        ApiException ex = assertThrows(ApiException.class,
                () -> authService.resetPassword(admin, 99999L));

        assertEquals(ApiException.NOT_FOUND, ex.getCode());
    }

    @Test
    @DisplayName("认证计数可观测：尝试、失败、防护触发、被拒绝都记得到")
    void metricsRecordAuthEvents() {
        givenUser("alice", "correct-horse", Position.STAFF);
        authService.login("alice", "correct-horse", SOURCE);
        assertThrows(ApiException.class, () -> authService.login("alice", "wrong", SOURCE));

        var snapshot = metrics.snapshot();

        assertTrue(snapshot.get("ATTEMPT") >= 2);
        assertTrue(snapshot.get("FAILURE") >= 1);
        assertTrue(snapshot.containsKey("GUARD_TRIGGERED"));
        assertTrue(snapshot.containsKey("REJECTED"));
    }
}
