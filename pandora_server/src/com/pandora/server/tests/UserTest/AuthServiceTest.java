package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.EntityIds;
import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.AuthService;
import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.services.EmployeeContractExpiryReminderService;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderOperations;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderSender;
import com.pandora.server.services.UserModule.AuthOperations;
import com.pandora.server.services.UserModule.AuthSessionOperations;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.messaging.MessageDelivery;
import org.mockito.ArgumentCaptor;
import org.springframework.scheduling.TaskScheduler;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionStatus;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.*;

/**
 * 认证合同：统一失败、真实凭据、管理端准入、会话撤销与停用校验。
 *
 * <p>用的仍是生产 {@code UserRepository} 的默认口令入口与会话服务；测试替身
 * 只替换存储，不替换被测逻辑。
 */
public class AuthServiceTest {

    private static final String SOURCE = "203.0.113.10";
    private static final String PASSWORD = "correct-horse";

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final InMemoryAuthSessionRepository sessionRepository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-10-18T00:00:00Z");
    private final AuthMetrics metrics = new AuthMetrics();
    private final TaskScheduler scheduler = mock(TaskScheduler.class);
    private final EmployeeContractRepository contracts = mock(EmployeeContractRepository.class);
    private final MessageDelivery delivery = mock(MessageDelivery.class);
    private final BusinessDate dates = new BusinessDate(clock, "+08:00");
    private final EmployeeContractExpiryReminderOperations reminderOperations = spy(
            new EmployeeContractExpiryReminderOperations(contracts, users, dates,
                    new EmployeeContractExpiryReminderSender(delivery)));
    private final EmployeeContractExpiryReminderService reminders =
            new EmployeeContractExpiryReminderService(reminderOperations, scheduler, clock);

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
        return new AuthService(users, sessionService, guard, metrics, clock, reminders);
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

    private User adminWithExpiringContract() {
        var admin = givenUser("admin", Position.ADMIN, PASSWORD);
        admin.setEmail("admin@example.com");
        var today = dates.today();
        var contract = new EmployeeContract(admin.getId(), "key", "HT-1", "FIXED",
                today.minusMonths(1), today.minusMonths(1), today,
                new java.math.BigDecimal("12000.00"));
        EntityIds.assign(contract, "id", 42L);
        when(contracts.findByEndsOnIn(anyCollection())).thenReturn(List.of(contract));
        return admin;
    }

    @Test
    void adminWebLoginSchedulesContractDigestAfterSessionCommit() {
        var admin = adminWithExpiringContract();
        when(delivery.sendEmail(anyString(), anyString(), anyString()))
                .thenReturn(new MessageDelivery.SendResult(MessageDelivery.Status.ACCEPTED, ""));
        var transactions = mock(PlatformTransactionManager.class);
        var read = mock(TransactionStatus.class);
        var write = mock(TransactionStatus.class);
        when(transactions.getTransaction(any())).thenReturn(read, write);
        var sessions = new AuthSessionOperations(sessionRepository, clock, 3600);
        var operations = new AuthOperations(users, sessions,
                new LoginAttemptGuard(clock, 10, 50, 900, 300, 600), metrics, clock, transactions);
        var service = new AuthService(sessionService, operations, reminders);

        var result = service.loginAdminConsole("admin", PASSWORD, SOURCE);

        assertEquals(Position.ADMIN.label(), result.user().position());
        assertEquals(admin.getId(), result.user().userId());
        assertEquals(AuthChannel.ADMIN, sessionService.resolve(bearer(result)).orElseThrow().getChannel());
        var task = ArgumentCaptor.forClass(Runnable.class);
        var order = inOrder(transactions, scheduler);
        order.verify(transactions).commit(write);
        order.verify(scheduler).schedule(task.capture(), eq(clock.instant()));
        verifyNoMoreInteractions(scheduler);
        verifyNoInteractions(contracts, delivery, reminderOperations);
        task.getValue().run();
        verify(reminderOperations).runForAdmin(admin.getId());
        verify(contracts).findByEndsOnIn(anyCollection());
        verify(delivery).sendEmail(eq(admin.getEmail()), anyString(), contains("HT-1"));
    }

    @Test
    void fieldLoginAndSessionOperationsDoNotScheduleContractDigest() {
        var admin = givenUser("admin", Position.ADMIN, PASSWORD);
        var result = loginField("admin", PASSWORD);
        assertEquals(admin.getId(), auth.currentActorId(bearer(result)));
        assertEquals(admin.getId(), auth.currentSession(bearer(result), false).user().userId());
        var refreshed = auth.refresh("Bearer " + result.refreshToken());
        assertEquals(admin.getId(), auth.currentActorId(bearer(refreshed)));
        auth.logout(bearer(refreshed));
        verifyNoInteractions(scheduler, contracts, delivery);
    }

    @Test
    void failedAdminLoginDoesNotScheduleContractDigest() {
        givenUser("admin", Position.ADMIN, PASSWORD);
        givenUser("disabled", Position.ADMIN, PASSWORD).setStatus(AccountStatus.DISABLED);
        givenUser("employee", Position.STAFF, PASSWORD);
        assertEquals(401, assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("admin", "wrong", SOURCE)).status());
        assertEquals(401, assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("disabled", PASSWORD, SOURCE)).status());
        assertEquals("DENIED", assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("employee", PASSWORD, SOURCE)).fields().get("adminAdmission"));
        verifyNoInteractions(scheduler, contracts, delivery);
    }

    @Test
    void contractDigestFailureOrPendingTaskKeepsLoginSuccessful() throws Exception {
        var admin = adminWithExpiringContract();
        var sending = new CountDownLatch(1);
        var release = new CountDownLatch(1);
        when(delivery.sendEmail(anyString(), anyString(), anyString())).thenAnswer(call -> {
            sending.countDown();
            assertTrue(release.await(5, TimeUnit.SECONDS));
            throw new IllegalStateException();
        });
        var first = auth.loginAdminConsole("admin", PASSWORD, SOURCE);
        assertEquals(admin.getId(), auth.currentActorId(bearer(first)));
        verifyNoInteractions(contracts, delivery);
        var task = ArgumentCaptor.forClass(Runnable.class);
        verify(scheduler).schedule(task.capture(), eq(clock.instant()));
        var pending = CompletableFuture.runAsync(task.getValue());
        try {
            assertTrue(sending.await(5, TimeUnit.SECONDS));
            assertFalse(pending.isDone());
            assertEquals(admin.getId(), auth.currentActorId(bearer(first)));
        } finally {
            release.countDown();
        }
        pending.get(5, TimeUnit.SECONDS);
        verify(delivery).sendEmail(eq(admin.getEmail()), anyString(), anyString());
        assertEquals(admin.getId(), auth.currentActorId(bearer(first)));

        when(contracts.findByEndsOnIn(anyCollection())).thenThrow(new IllegalStateException());
        clearInvocations(scheduler);
        var second = auth.loginAdminConsole("admin", PASSWORD, SOURCE);
        verify(scheduler).schedule(task.capture(), eq(clock.instant()));
        task.getValue().run();
        assertEquals(admin.getId(), auth.currentActorId(bearer(second)));

        doThrow(new RejectedExecutionException()).when(scheduler).schedule(any(Runnable.class), any(Instant.class));
        var third = auth.loginAdminConsole("admin", PASSWORD, SOURCE);
        assertEquals(admin.getId(), auth.currentActorId(bearer(third)));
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
    @DisplayName("员工端访问凭据过期后可用刷新凭据换取新访问凭据")
    void refreshAfterAccessExpiryRotatesAccess() {
        givenUser("alice", Position.STAFF, PASSWORD);
        AuthDtos.LoginResult first = loginField("alice", PASSWORD);
        assertNotNull(first.refreshToken());

        clock.advance(Duration.ofSeconds(3601));
        assertThrows(BusinessException.class,
                () -> auth.currentActorId(bearer(first)));

        AuthDtos.LoginResult refreshed =
                auth.refresh("Bearer " + first.refreshToken());

        assertNotEquals(first.token(), refreshed.token());
        assertEquals(first.refreshToken(), refreshed.refreshToken());
        assertTrue(sessionService.resolve("Bearer " + refreshed.token()).isPresent());
        assertTrue(sessionService.resolve(bearer(first)).isEmpty(),
                "刷新不得让旧访问凭据复活");
    }

    @Test
    @DisplayName("退出后同族刷新凭据被拒")
    void logoutRejectsRefreshFamily() {
        givenUser("alice", Position.STAFF, PASSWORD);
        AuthDtos.LoginResult result = loginField("alice", PASSWORD);

        auth.logout(bearer(result));

        BusinessException error = assertThrows(BusinessException.class,
                () -> auth.refresh("Bearer " + result.refreshToken()));
        assertEquals("UNAUTHENTICATED", error.code());
        assertTrue(sessionService.resolve(bearer(result)).isEmpty());
    }

    @Test
    @DisplayName("停用账号刷新被拒并撤销全部会话")
    void disabledUserRefreshIsRejectedAndRevokesAccess() {
        User user = givenUser("alice", Position.STAFF, PASSWORD);
        AuthDtos.LoginResult result = loginField("alice", PASSWORD);
        user.setStatus(AccountStatus.DISABLED);
        users.save(user);

        BusinessException error = assertThrows(BusinessException.class,
                () -> auth.refresh("Bearer " + result.refreshToken()));
        assertEquals("UNAUTHENTICATED", error.code());
        assertTrue(sessionService.resolve(bearer(result)).isEmpty());
        assertThrows(BusinessException.class,
                () -> auth.refresh("Bearer " + result.refreshToken()));
    }

    @Test
    @DisplayName("管理端登录没有刷新凭据，访问凭据不能当刷新凭据")
    void adminSessionHasNoRefreshCredential() {
        givenUser("admin", Position.ADMIN, PASSWORD);
        AuthDtos.LoginResult admin = auth.loginAdminConsole("admin", PASSWORD, SOURCE);

        assertNull(admin.refreshToken());
        BusinessException error = assertThrows(BusinessException.class,
                () -> auth.refresh("Bearer " + admin.token()));
        assertEquals("UNAUTHENTICATED", error.code());
    }

    @Test
    @DisplayName("失败潮的防护计数可观测，指标与日志不含口令和令牌")
    void guardMetricsCountBurstAndLogsRedactCredentials() {
        auth = authWith(2, 50);
        givenUser("metrics-burst", Position.STAFF, PASSWORD);
        ch.qos.logback.classic.Logger logger =
                (ch.qos.logback.classic.Logger) org.slf4j.LoggerFactory
                        .getLogger("pandora.auth");
        ch.qos.logback.core.read.ListAppender<ch.qos.logback.classic.spi.ILoggingEvent>
                appender = new ch.qos.logback.core.read.ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        try {
            for (int i = 0; i < 2; i++) {
                assertThrows(BusinessException.class,
                        () -> auth.login("metrics-burst", "wrong-password", SOURCE));
            }
            BusinessException blocked = assertThrows(BusinessException.class,
                    () -> auth.login("metrics-burst", PASSWORD, SOURCE));
            assertEquals("RATE_LIMITED", blocked.code());

            givenUser("metrics-ok", Position.STAFF, PASSWORD);
            AuthDtos.LoginResult success =
                    auth.login("metrics-ok", PASSWORD, SOURCE + "-ok");

            var snapshot = metrics.snapshot();
            assertEquals(3L, snapshot.get("ATTEMPT"));
            assertEquals(2L, snapshot.get("FAILURE"));
            assertEquals(1L, snapshot.get("GUARD_TRIGGERED"));
            assertEquals(1L, snapshot.get("REJECTED"));
            assertEquals(1L, snapshot.get("SUCCESS"));

            String logs = appender.list.stream()
                    .map(ch.qos.logback.classic.spi.ILoggingEvent::getFormattedMessage)
                    .reduce("", (a, b) -> a + b);
            assertTrue(logs.contains("event=FAILURE"));
            assertTrue(logs.contains("event=GUARD_TRIGGERED"));
            assertTrue(logs.contains("event=REJECTED"));
            assertTrue(logs.contains("event=SUCCESS"));
            assertTrue(logs.contains("sourceDisplay=" + SOURCE));
            assertTrue(logs.contains("sourceKey=h:"));
            assertTrue(logs.contains("account=metrics-burst"));
            assertTrue(logs.contains("at="));
            assertFalse(logs.contains(PASSWORD));
            assertFalse(logs.contains("wrong-password"));
            assertFalse(logs.contains(success.token()));
            assertFalse(logs.contains(success.refreshToken()));
            assertFalse(snapshot.toString().contains(PASSWORD));
            assertFalse(snapshot.toString().contains(success.token()));
            assertFalse(snapshot.toString().contains(success.refreshToken()));
        } finally {
            logger.detachAppender(appender);
            appender.stop();
        }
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

        // 管理端入口对未知账号、错误密码与停用账号同样只返回统一认证失败。
        BusinessException adminMissing = assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("nobody", PASSWORD, SOURCE));
        BusinessException adminWrong = assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("alice", "wrong-password", SOURCE));
        BusinessException adminStopped = assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("disabled", PASSWORD, SOURCE));
        for (BusinessException error : new BusinessException[]{adminMissing, adminWrong, adminStopped}) {
            assertEquals("UNAUTHENTICATED", error.code());
            assertEquals(401, error.status());
            assertEquals("登录信息无效或已过期", error.getMessage());
            assertFalse(error.fields().containsKey("adminAdmission"));
        }
        // 超长口令也不能变成 500；仍是统一凭据失败。
        BusinessException huge = assertThrows(BusinessException.class,
                () -> auth.login("alice", "x".repeat(1024), SOURCE));
        assertEquals("UNAUTHENTICATED", huge.code());
        assertTrue(metrics.snapshot().get("FAILURE") >= 4);
    }

    @Test
    void invalidOrDisabledCredentialsNeverReadPosition() {
        UserRepository repository = org.mockito.Mockito.mock(UserRepository.class);
        User wrongPasswordUser = org.mockito.Mockito.mock(User.class);
        User disabledUser = org.mockito.Mockito.mock(User.class);
        org.mockito.Mockito.when(repository.findByUsername("wrong"))
                .thenReturn(Optional.of(wrongPasswordUser));
        org.mockito.Mockito.when(repository.findByUsername("disabled"))
                .thenReturn(Optional.of(disabledUser));
        org.mockito.Mockito.when(repository.passwordMatches(wrongPasswordUser, "bad"))
                .thenReturn(false);
        org.mockito.Mockito.when(repository.passwordMatches(disabledUser, PASSWORD))
                .thenReturn(true);
        org.mockito.Mockito.when(disabledUser.isActive()).thenReturn(false);
        AuthService underTest = new AuthService(repository, sessionService,
                new LoginAttemptGuard(clock, 10, 50, 900, 300, 600), metrics, clock, reminders);

        for (String[] attempt : new String[][]{{"wrong", "bad"}, {"disabled", PASSWORD}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> underTest.loginAdminConsole(attempt[0], attempt[1], SOURCE));
            assertEquals("UNAUTHENTICATED", failure.code());
            assertEquals(401, failure.status());
        }
        org.mockito.Mockito.verify(wrongPasswordUser, org.mockito.Mockito.never()).getPosition();
        org.mockito.Mockito.verify(disabledUser, org.mockito.Mockito.never()).getPosition();
    }

    @Test
    @DisplayName("同一账号连续失败达到阈值后，正确凭据也被拒绝")
    void accountThresholdBlocksCorrectCredentials() {
        auth = authWith(2, 50);
        User alice = givenUser("alice", Position.STAFF, PASSWORD);

        for (int i = 0; i < 2; i++) {
            assertThrows(BusinessException.class,
                    () -> auth.login("alice", "wrong-password", SOURCE));
        }
        BusinessException blocked = assertThrows(BusinessException.class,
                () -> auth.login("alice", PASSWORD, SOURCE));

        assertEquals("RATE_LIMITED", blocked.code());
        assertEquals(429, blocked.status());
        assertEquals(AccountStatus.ENABLED,
                users.findById(alice.getId()).orElseThrow().getStatus(),
                "防护不得改写账号状态");
        assertTrue(users.passwordMatches(alice, PASSWORD), "防护不得改写口令");
    }

    @Test
    void failedLoginThresholdAppliesToAdministratorsAndEmployees() {
        auth = authWith(2, 50);
        givenUser("rate-admin", Position.ADMIN, PASSWORD);
        givenUser("rate-staff", Position.STAFF, PASSWORD);

        for (String username : new String[]{"rate-admin", "rate-staff"}) {
            for (int attempt = 0; attempt < 2; attempt++) {
                BusinessException failure = assertThrows(BusinessException.class,
                        () -> auth.loginAdminConsole(username, "wrong-password", SOURCE));
                assertEquals("UNAUTHENTICATED", failure.code());
            }
            BusinessException blocked = assertThrows(BusinessException.class,
                    () -> auth.loginAdminConsole(username, PASSWORD, SOURCE));
            assertEquals("RATE_LIMITED", blocked.code());
            assertEquals(429, blocked.status());
        }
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
    void employeeCannotLoginToAdminConsole() {
        givenUser("staff", Position.STAFF, PASSWORD);
        BusinessException denied = assertThrows(BusinessException.class,
                () -> auth.loginAdminConsole("staff", PASSWORD, SOURCE));
        assertEquals("DENIED", denied.fields().get("adminAdmission"));

        AuthDtos.LoginResult field = loginField("staff", PASSWORD);
        assertEquals(AuthDtos.ADMISSION_NOT_APPLICABLE, field.adminAdmission());
        assertEquals(AuthChannel.FIELD,
                sessionService.resolve(bearer(field)).orElseThrow().getChannel());
    }

    @Test
    void positionChangeDeniesAdminSession() {
        User user = givenUser("admin", Position.ADMIN, PASSWORD);
        AuthDtos.LoginResult admin = auth.loginAdminConsole("admin", PASSWORD, SOURCE);
        assertNotNull(auth.currentSession(bearer(admin), true));
        user.setPosition(Position.STAFF);
        users.save(user);
        assertEquals("DENIED", assertThrows(BusinessException.class,
                () -> auth.currentActorId(bearer(admin))).fields().get("adminAdmission"));
        assertEquals("DENIED", assertThrows(BusinessException.class,
                () -> auth.currentSession(bearer(admin), true)).fields().get("adminAdmission"));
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

    @Test
    @DisplayName("登录升级不覆盖并发改密后的新散列")
    void upgradeHashDoesNotOverwriteConcurrentPasswordReset() {
        String newHash = new BCryptPasswordEncoder(12).encode("reset-by-admin");
        InMemoryUserRepository repository = new InMemoryUserRepository() {
            @Override
            public boolean passwordMatches(User user, String rawPassword) {
                boolean matched = super.passwordMatches(user, rawPassword);
                if (matched) {
                    // 模拟已验证后、签发前另一事务修改口令：写入新散列，旧登录必须失败。
                    replacePasswordHashIfCurrent(user.getId(), user.getPasswordHash(),
                            newHash, Instant.parse("2026-10-18T00:00:01Z"));
                }
                return matched;
            }

            @Override
            public Optional<User> findByUsername(String username) {
                // 让登录拿到与仓储分离的锁前快照，避免内存引用把并发改密直接带进快照。
                return super.findByUsername(username).map(stored -> {
                    User snapshot = new User(stored.getUsername(), stored.getRealName(),
                            stored.getPosition());
                    snapshot.setPasswordHash(stored.getPasswordHash());
                    snapshot.setStatus(stored.getStatus());
                    EntityIds.assign(snapshot, "id", stored.getId());
                    return snapshot;
                });
            }
        };
        User legacy = new User("legacy-reset", "Legacy Reset", Position.STAFF);
        legacy.setPasswordHash(new BCryptPasswordEncoder(4).encode(PASSWORD));
        repository.save(legacy);
        InMemoryAuthSessionRepository localSessions = new InMemoryAuthSessionRepository();
        AuthSessionService localSessionService =
                new AuthSessionService(localSessions, clock, 3600);
        AuthService localAuth = new AuthService(repository, localSessionService,
                new LoginAttemptGuard(clock, 10, 50, 900, 300, 600),
                new AuthMetrics(), clock, reminders);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> localAuth.login("legacy-reset", PASSWORD, SOURCE));

        assertEquals("UNAUTHENTICATED", failure.code());
        assertEquals(newHash, repository.findById(legacy.getId()).orElseThrow().getPasswordHash());
        assertEquals(0, localSessions.size());
    }
}
