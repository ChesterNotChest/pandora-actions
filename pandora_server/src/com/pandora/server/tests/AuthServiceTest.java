package com.pandora.server.tests;

import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthMetrics;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.LoginAttemptGuard;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 认证合同：统一失败、真实凭据、管理端准入、会话撤销与停用校验。
 *
 * <p>用的仍是生产 {@code UserRepository} 的默认口令入口与会话服务；测试替身
 * 只替换存储，不替换被测逻辑。
 */
class AuthServiceTest {

    private static final String SOURCE = "203.0.113.10";
    private static final String PASSWORD = "correct-horse";

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final InMemoryAuthSessionRepository sessionRepository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-10-18T00:00:00Z");
    private final AuthMetrics metrics = new AuthMetrics();

    private AuthSessionService sessionService;
    private AuthService auth;

    @BeforeEach
    void setUp() {
        auth = authWith(10, 50);
        sessionService = new AuthSessionService(sessionRepository, clock, 3600);
    }

    private AuthService authWith(int accountThreshold, int sourceThreshold) {
        LoginAttemptGuard guard = new LoginAttemptGuard(
                clock, accountThreshold, sourceThreshold, 900, 300, 600);
        sessionService = new AuthSessionService(sessionRepository, clock, 3600);
        return new AuthService(users, sessionService, guard, metrics, clock);
    }

    private User givenUser(String username, Position position, String password) {
        return users.saveWithPassword(new User(username, username + "姓名", position), password);
    }

    private AuthDtos.LoginResult loginField(String username, String password) {
        return auth.login(username, password, SOURCE);
    }

    private static String bearer(AuthDtos.LoginResult result) {
        return "Bearer " + result.token();
    }

    @Test
    @DisplayName("登录签发不透明令牌：库中只有摘要，会话可解析")
    void loginStoresOnlyDigest() {
        User user = givenUser("alice", Position.STAFF, PASSWORD);

        AuthDtos.LoginResult result = loginField("alice", PASSWORD);

        assertNotNull(result.token());
        assertEquals(43, result.token().length());
        assertEquals(user.getId(), result.user().userId());
        assertEquals("员工", result.user().position());
        assertEquals(AuthDtos.ADMISSION_NOT_APPLICABLE, result.adminAdmission());
        assertEquals(clock.instant().plusSeconds(3600), result.expiresAt());
        assertTrue(sessionService.resolve(bearer(result)).isPresent());
        // 令牌明文不在会话表中，只有 SHA-256 摘要。
        assertEquals(1, sessionRepository.size());
        assertTrue(sessionRepository.findById(AuthSessionService.digest(result.token())).isPresent());
        assertFalse(sessionRepository.findById(result.token()).isPresent());
        assertEquals(user.getId(), auth.currentActorId(bearer(result)));
    }

    @Test
    @DisplayName("账号不存在、口令错误、账号停用：同一 code、状态与文案")
    void credentialFailuresAreIndistinguishable() {
        givenUser("alice", Position.STAFF, PASSWORD);
        User disabled = givenUser("disabled", Position.STAFF, PASSWORD);
        disabled.setStatus(AccountStatus.DISABLED);
        users.save(disabled);

        BusinessException missing = assertThrows(BusinessException.class,
                () -> auth.login("nobody", PASSWORD, SOURCE));
        BusinessException wrong = assertThrows(BusinessException.class,
                () -> auth.login("alice", "wrong-password", SOURCE));
        BusinessException stopped = assertThrows(BusinessException.class,
                () -> auth.login("disabled", PASSWORD, SOURCE));

        for (BusinessException error : new BusinessException[]{missing, wrong, stopped}) {
            assertEquals("UNAUTHENTICATED", error.code());
            assertEquals(401, error.status());
            assertEquals("登录信息无效或已过期", error.getMessage());
            assertFalse(error.getMessage().contains("不存在"));
            assertFalse(error.getMessage().contains("密码错误"));
        }
        // 超长口令也不能变成 500；仍是统一凭据失败。
        BusinessException huge = assertThrows(BusinessException.class,
                () -> auth.login("alice", "x".repeat(1024), SOURCE));
        assertEquals("UNAUTHENTICATED", huge.code());
        assertTrue(metrics.snapshot().get("FAILURE") >= 4);
    }

    @Test
    @DisplayName("同一账号连续失败达到阈值后，正确凭据也被拒绝")
    void accountThresholdBlocksCorrectCredentials() {
        auth = authWith(2, 50);
        givenUser("alice", Position.STAFF, PASSWORD);

        for (int i = 0; i < 2; i++) {
            assertThrows(BusinessException.class,
                    () -> auth.login("alice", "wrong-password", SOURCE));
        }
        BusinessException blocked = assertThrows(BusinessException.class,
                () -> auth.login("alice", PASSWORD, SOURCE));

        assertEquals("RATE_LIMITED", blocked.code());
        assertEquals(429, blocked.status());
    }

    @Test
    @DisplayName("同一来源横扫多个账号达到阈值：来源维度独立生效")
    void sourceThresholdBlocksAcrossAccounts() {
        auth = authWith(50, 2);
        givenUser("alice", Position.STAFF, PASSWORD);
        givenUser("bob", Position.STAFF, PASSWORD);

        assertThrows(BusinessException.class, () -> auth.login("alice", "bad", SOURCE));
        assertThrows(BusinessException.class, () -> auth.login("bob", "bad", SOURCE));
        BusinessException blocked = assertThrows(BusinessException.class,
                () -> auth.login("alice", PASSWORD, SOURCE));

        assertEquals("RATE_LIMITED", blocked.code());
    }

    @Test
    @DisplayName("员工以正确凭据登录管理端：403 准入拒绝，员工端仍可登录")
    void employeeIsDeniedAdminButKeepsFieldAccess() {
        givenUser("staff", Position.STAFF, PASSWORD);

        BusinessException denied = assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("staff", PASSWORD, SOURCE));
        assertEquals("FORBIDDEN", denied.code());
        assertEquals(403, denied.status());
        assertEquals("DENIED", denied.fields().get("adminAdmission"));

        AuthDtos.LoginResult field = loginField("staff", PASSWORD);
        assertEquals(AuthDtos.ADMISSION_NOT_APPLICABLE, field.adminAdmission());
    }

    @Test
    @DisplayName("管理端会话每次按当前职位复核；降级只影响管理端通道")
    void adminDowngradeTakesEffectOnNextRequest() {
        User user = givenUser("lead", Position.TEAM_LEAD, PASSWORD);
        AuthDtos.LoginResult admin = auth.loginAdminConsole("lead", PASSWORD, SOURCE);
        AuthDtos.LoginResult field = loginField("lead", PASSWORD);
        assertEquals(AuthDtos.ADMISSION_GRANTED, admin.adminAdmission());
        assertNotNull(auth.currentSession(bearer(admin), true));

        user.setPosition(Position.STAFF);
        users.save(user);

        BusinessException downgraded = assertThrows(BusinessException.class,
                () -> auth.currentActorId(bearer(admin)));
        assertEquals("FORBIDDEN", downgraded.code());
        assertEquals(403, downgraded.status());
        assertEquals("DENIED", downgraded.fields().get("adminAdmission"));
        assertThrows(BusinessException.class, () -> auth.currentSession(bearer(admin), true));
        // 员工端通道仍有效，职位名按当前事实返回。
        assertEquals(user.getId(), auth.currentActorId(bearer(field)));
        assertEquals("员工", auth.currentSession(bearer(field), false).user().position());
    }

    @Test
    @DisplayName("管理员登录通道不能拿员工端令牌冒充")
    void fieldTokenCannotEnterAdminSession() {
        givenUser("admin", Position.ADMIN, PASSWORD);
        AuthDtos.LoginResult field = loginField("admin", PASSWORD);

        BusinessException denied = assertThrows(BusinessException.class,
                () -> auth.currentSession(bearer(field), true));
        assertEquals("DENIED", denied.fields().get("adminAdmission"));
    }

    @Test
    @DisplayName("退出在服务端撤销，重复退出不恢复")
    void logoutRevokesAndRepeatedLogoutDoesNotRestore() {
        givenUser("alice", Position.STAFF, PASSWORD);
        AuthDtos.LoginResult result = loginField("alice", PASSWORD);
        String authorization = bearer(result);

        auth.logout(authorization);
        assertThrows(BusinessException.class, () -> auth.currentActorId(authorization));
        auth.logout(authorization);
        assertThrows(BusinessException.class, () -> auth.currentActorId(authorization));
        assertTrue(sessionService.resolve(authorization).isEmpty());
    }

    @Test
    @DisplayName("过期凭据按未认证处理")
    void expiredSessionIsRejected() {
        givenUser("alice", Position.STAFF, PASSWORD);
        AuthDtos.LoginResult result = loginField("alice", PASSWORD);

        clock.advance(Duration.ofSeconds(3601));

        assertTrue(sessionService.resolve(bearer(result)).isEmpty());
        BusinessException error = assertThrows(BusinessException.class,
                () -> auth.currentActorId(bearer(result)));
        assertEquals(401, error.status());
    }

    @Test
    @DisplayName("停用用户即使持有未过期会话也被拒绝")
    void disabledUserSessionIsRejected() {
        User user = givenUser("alice", Position.STAFF, PASSWORD);
        AuthDtos.LoginResult result = loginField("alice", PASSWORD);

        user.setStatus(AccountStatus.DISABLED);
        users.save(user);

        assertThrows(BusinessException.class, () -> auth.currentActorId(bearer(result)));
        assertThrows(BusinessException.class, () -> auth.currentSession(bearer(result), false));
    }

    @Test
    @DisplayName("登录成功时按当前参数重散列旧口令")
    void loginUpgradesLegacyHash() {
        User user = givenUser("alice", Position.STAFF, PASSWORD);
        String legacy = new BCryptPasswordEncoder(4).encode(PASSWORD);
        user.setPasswordHash(legacy);
        users.save(user);

        loginField("alice", PASSWORD);

        String stored = users.findById(user.getId()).orElseThrow().getPasswordHash();
        assertNotEquals(legacy, stored);
        assertTrue(users.passwordMatches(users.findById(user.getId()).orElseThrow(), PASSWORD));
    }
}
