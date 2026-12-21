package com.pandora.server.tests.UserTest;
import com.pandora.server.repositories.UserRepository.AuthSessionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.UserModule.AuthSessionOperations;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.shared.BusinessException;
import com.zaxxer.hikari.HikariDataSource;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.mockito.stubbing.Answer;

import javax.sql.DataSource;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

/** 生产刷新仓储与真实事务路径：刷新、家族撤销与历史会话。 */
@SpringBootTest(properties = "pandora.auth.session-seconds=60")
@ActiveProfiles("test")
@Import(AuthSessionRefreshMysqlTest.ClockConfig.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuthSessionRefreshMysqlTest {

    private static final MutableClock CLOCK =
            MutableClock.utc("2026-11-17T00:00:00Z");

    @TestConfiguration(proxyBeanMethods = false)
    static class ClockConfig {
        @Bean
        @Primary
        Clock testClock() {
            return CLOCK;
        }
    }

    @Autowired
    private AuthSessionService sessions;
    @Autowired
    private AuthSessionRepository sessionRepository;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private AuthService auth;
    @Autowired
    private AuthMetrics authMetrics;
    @Autowired
    private DataSource dataSource;
    @MockitoSpyBean
    private UserRepository userRepository;
    @MockitoSpyBean
    private LoginAttemptGuard loginAttemptGuard;
    @MockitoSpyBean
    private AuthSessionOperations authSessionOperations;

    private static final String PASSWORD = "Correct-Horse-4821";
    private static final AtomicLong USER_SEQ = new AtomicLong();

    private final List<Long> userIds = new ArrayList<>();
    private final List<Long> appUserIds = new ArrayList<>();
    private final AtomicReference<Probe> probeRef = new AtomicReference<>(new Probe());
    private final AtomicReference<Runnable> afterPasswordMatches = new AtomicReference<>();
    private Answer<?> realRepositoryAnswer;

    @BeforeEach
    void resetProbes() {
        probeRef.set(new Probe());
        afterPasswordMatches.set(null);
        appUserIds.clear();
        var settings = org.mockito.Mockito.mockingDetails(userRepository)
                .getMockCreationSettings();
        assertNotNull(settings, "userRepository 必须是 Mockito spy");
        realRepositoryAnswer = settings.getDefaultAnswer();
        assertNotNull(realRepositoryAnswer, "spy 必须保留真实仓储委托");
    }

    @AfterEach
    void removeSessions() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        for (long userId : userIds) {
            jdbc.update("delete from auth_session where user_id=?", userId);
        }
        for (long userId : appUserIds) {
            jdbc.update("delete from auth_session where user_id=?", userId);
            jdbc.update("delete from app_user where user_id=?", userId);
        }
    }

    private long nextUserId() {
        long userId = jdbc.queryForObject(
                "select coalesce(max(user_id),0)+1 from auth_session", Long.class);
        userIds.add(userId);
        return userId;
    }

    @Test
    @DisplayName("真实刷新仓储：访问凭据过期后刷新成功，撤销后整族不可刷新")
    void refreshUsesDatabaseRefreshIndexAndRevokesFamily() {
        long userId = nextUserId();
        AuthSessionService.IssuedSession initial = sessions.issue(userId, AuthChannel.FIELD);
        assertNotNull(initial.refreshToken());
        String oldAccess = "Bearer " + initial.token();
        String refresh = "Bearer " + initial.refreshToken();
        assertTrue(sessions.resolve(oldAccess).isPresent());

        CLOCK.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve(oldAccess).isEmpty());

        AuthSessionService.IssuedSession refreshed = sessions.refresh(refresh).orElseThrow();
        assertNotEquals(initial.token(), refreshed.token());
        assertEquals(initial.refreshToken(), refreshed.refreshToken());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
        assertTrue(sessions.resolve(oldAccess).isEmpty(), "刷新不得复活旧访问凭据");

        assertEquals(2, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=?", Integer.class, userId));
        assertEquals(1, jdbc.queryForObject(
                "select count(distinct refresh_digest) from auth_session where user_id=?",
                Integer.class, userId));

        assertTrue(sessions.revoke("Bearer " + refreshed.token()));
        assertTrue(sessions.refresh(refresh).isEmpty());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=? and revoked=false",
                Integer.class, userId));
    }

    @Test
    @DisplayName("真实刷新仓储：按用户撤销全部会话后刷新被拒")
    void revokeAllOfUsesDatabaseAndRejectsRefresh() {
        long userId = nextUserId();
        AuthSessionService.IssuedSession initial = sessions.issue(userId, AuthChannel.FIELD);

        sessions.revokeAllOf(userId);

        assertTrue(sessions.refresh("Bearer " + initial.refreshToken()).isEmpty());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=? and revoked=false",
                Integer.class, userId));
    }

    @Test
    @DisplayName("真实刷新仓储：管理端与历史无刷新摘要会话不可刷新")
    void adminAndLegacySessionsCannotRefresh() {
        long adminId = nextUserId();
        AuthSessionService.IssuedSession admin = sessions.issue(adminId, AuthChannel.ADMIN);
        assertNull(admin.refreshToken());
        assertTrue(sessions.refresh("Bearer " + admin.token()).isEmpty());

        long legacyId = nextUserId();
        String legacyToken = "legacy-refresh-" + "z".repeat(28);
        AuthSession legacy = new AuthSession(
                AuthSessionService.digest(legacyToken), legacyId, AuthChannel.FIELD,
                CLOCK.instant(), CLOCK.instant().plusSeconds(60));
        sessionRepository.save(legacy);
        assertTrue(sessions.resolve("Bearer " + legacyToken).isPresent());
        assertTrue(sessions.refresh("Bearer " + legacyToken).isEmpty());

        CLOCK.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve("Bearer " + legacyToken).isEmpty());
    }

    @Test
    @DisplayName("真实 MySQL：BCrypt 比对与升级散列在事务和连接之外执行")
    void loginHashRunsOutsideDatabaseTransaction() {
        installProbeStubs();
        String source = source();

        String normalName = unique("login-normal");
        createUser(normalName, PASSWORD, "员工", 12);
        Probe normal = newProbe();
        AuthDtos.LoginResult normalResult = auth.login(normalName, PASSWORD, source);
        assertNotNull(normalResult.token());
        assertTrue(sessions.resolve("Bearer " + normalResult.token()).isPresent());
        assertTrue(normal.lookupActive.get(), "账号读取应在只读事务内");
        assertTrue(normal.lookupReadOnly.get(), "账号读取事务应只读");
        assertFalse(normal.compareActive.get(), "BCrypt 比对不得持有数据库事务");
        assertFalse(normal.encodeActive.get(), "无需升级不应计算新散列");
        assertEquals(0, normal.encodeCalls.get());
        assertTrue(normal.lockActive.get(), "账号行锁应位于短写事务内");
        assertTrue(normal.revalidateActive.get(), "当前事实复核应在短写事务内");
        assertFalse(normal.revalidateReadOnly.get(), "签发短写事务必须可写");
        assertTrue(normal.issueActive.get(), "会话签发应在同一短写事务内");

        String legacyName = unique("login-legacy");
        long legacyId = createUser(legacyName, PASSWORD, "员工", 4);
        String legacyHash = jdbc.queryForObject(
                "select password_hash from app_user where user_id=?", String.class, legacyId);
        Probe legacy = newProbe();
        AuthDtos.LoginResult legacyResult = auth.login(legacyName, PASSWORD, source);
        assertNotNull(legacyResult.token());
        assertTrue(sessions.resolve("Bearer " + legacyResult.token()).isPresent());
        assertTrue(legacy.lookupActive.get());
        assertTrue(legacy.lookupReadOnly.get());
        assertFalse(legacy.compareActive.get());
        assertTrue(legacy.encodeCalls.get() > 0, "旧散列应触发升级散列计算");
        assertFalse(legacy.encodeActive.get(), "升级散列不得持有数据库事务");
        assertTrue(legacy.revalidateActive.get());
        assertFalse(legacy.revalidateReadOnly.get());
        assertTrue(legacy.upgradeActive.get());
        assertTrue(legacy.upgradeCalls.get() > 0);
        assertTrue(legacy.issueActive.get());
        String upgraded = jdbc.queryForObject(
                "select password_hash from app_user where user_id=?", String.class, legacyId);
        assertNotEquals(legacyHash, upgraded);
        assertTrue(new BCryptPasswordEncoder().matches(PASSWORD, upgraded));
    }

    @Test
    @DisplayName("真实 MySQL：短写事务按当前散列、启用状态与管理端职位复核")
    void loginRevalidatesCurrentHashActiveAndAdminPositionInWriteTransaction() {
        installProbeStubs();
        clearInvocations(loginAttemptGuard);
        String source = source();
        long sessionsBefore = sessionCount();
        long successBefore = successCount();

        String hashName = unique("revalidate-hash");
        long hashUser = createUser(hashName, PASSWORD, "员工", 12);
        String resetHash = new BCryptPasswordEncoder(12).encode("Reset-" + UUID.randomUUID());
        Probe hashProbe = newProbe();
        afterPasswordMatches.set(() -> jdbc.update(
                "update app_user set password_hash=? where user_id=?", resetHash, hashUser));
        BusinessException hashFailure = assertThrows(BusinessException.class,
                () -> auth.login(hashName, PASSWORD, source));
        afterPasswordMatches.set(null);
        assertEquals(401, hashFailure.status());
        assertEquals("UNAUTHENTICATED", hashFailure.code());
        assertEquals(resetHash, jdbc.queryForObject(
                "select password_hash from app_user where user_id=?", String.class, hashUser));
        assertFalse(hashProbe.compareActive.get());
        assertTrue(hashProbe.revalidateActive.get());
        assertEquals(0, hashProbe.issueCalls.get());
        assertEquals(0, hashProbe.upgradeCalls.get());

        String activeName = unique("revalidate-active");
        long activeUser = createUser(activeName, PASSWORD, "员工", 12);
        Probe activeProbe = newProbe();
        afterPasswordMatches.set(() -> jdbc.update(
                "update app_user set status='DISABLED' where user_id=?", activeUser));
        BusinessException activeFailure = assertThrows(BusinessException.class,
                () -> auth.login(activeName, PASSWORD, source));
        afterPasswordMatches.set(null);
        assertEquals(401, activeFailure.status());
        assertEquals("UNAUTHENTICATED", activeFailure.code());
        assertFalse(activeProbe.compareActive.get());
        assertTrue(activeProbe.revalidateActive.get());
        assertEquals(0, activeProbe.issueCalls.get());

        var adminRow = jdbc.queryForMap("select user_id, username, password_hash, position_name "
                + "from app_user where position_name='管理员' and legacy_admin=false and status='ENABLED'");
        long adminId = ((Number) adminRow.get("user_id")).longValue();
        int adminSessionsBefore = jdbc.queryForObject(
                "select count(*) from auth_session where user_id=?", Integer.class, adminId);
        String adminName = (String) adminRow.get("username");
        jdbc.update("update app_user set password_hash=? where user_id=?",
                new BCryptPasswordEncoder(12).encode(PASSWORD), adminId);
        try {
            Probe adminProbe = newProbe();
            afterPasswordMatches.set(() -> jdbc.update(
                    "update app_user set position_name='员工' where user_id=?", adminId));
            BusinessException adminFailure = assertThrows(BusinessException.class,
                    () -> auth.loginAdminConsole(adminName, PASSWORD, source));
            afterPasswordMatches.set(null);
            assertEquals(403, adminFailure.status());
            assertEquals("FORBIDDEN", adminFailure.code());
            assertEquals("DENIED", adminFailure.fields().get("adminAdmission"));
            assertFalse(adminProbe.compareActive.get());
            assertTrue(adminProbe.revalidateActive.get());
            assertEquals(0, adminProbe.issueCalls.get());
        } finally {
            afterPasswordMatches.set(null);
            jdbc.update("update app_user set password_hash=?, position_name=? where user_id=?",
                    adminRow.get("password_hash"), adminRow.get("position_name"), adminId);
        }

        assertEquals(sessionsBefore, sessionCount());
        assertEquals(successBefore, successCount());
        assertEquals(adminSessionsBefore, jdbc.queryForObject(
                "select count(*) from auth_session where user_id in (?,?,?)",
                Integer.class, hashUser, activeUser, adminId));
        verify(loginAttemptGuard, never()).recordSuccess(anyString());
    }

    @Test
    @DisplayName("真实 MySQL：失败登录无写事务，未知账号等价比对且频控先于凭据")
    void failedLoginComparesUnknownAndOpensNoWriteTransaction() {
        installProbeStubs();
        clearInvocations(loginAttemptGuard);
        String source = source();
        long sessionsBefore = sessionCount();
        long successBefore = successCount();

        String missingName = unique("missing");
        Probe missing = newProbe();
        BusinessException missingFailure = assertThrows(BusinessException.class,
                () -> auth.login(missingName, PASSWORD, source));
        assertEquals(401, missingFailure.status());
        assertEquals("UNAUTHENTICATED", missingFailure.code());
        assertEquals(1, missing.unknownCompareCalls.get(), "未知账号必须执行一次等价比对");
        assertFalse(missing.unknownCompareActive.get(), "等价比对不得持有数据库事务");
        assertEquals(0, missing.compareCalls.get());
        assertEquals(0, missing.writeFactsCalls.get());
        assertEquals(0, missing.issueCalls.get());
        assertTrue(missing.lookupActive.get());
        assertTrue(missing.lookupReadOnly.get());

        String wrongName = unique("wrong-password");
        createUser(wrongName, PASSWORD, "员工", 12);
        Probe wrong = newProbe();
        BusinessException wrongFailure = assertThrows(BusinessException.class,
                () -> auth.login(wrongName, "wrong-password", source));
        assertEquals(401, wrongFailure.status());
        assertEquals("UNAUTHENTICATED", wrongFailure.code());
        assertEquals(1, wrong.compareCalls.get());
        assertFalse(wrong.compareActive.get());
        assertEquals(0, wrong.unknownCompareCalls.get());
        assertEquals(0, wrong.writeFactsCalls.get());
        assertEquals(0, wrong.issueCalls.get());

        String disabledName = unique("disabled-login");
        long disabledId = createUser(disabledName, PASSWORD, "员工", 12);
        jdbc.update("update app_user set status='DISABLED' where user_id=?", disabledId);
        Probe disabled = newProbe();
        BusinessException disabledFailure = assertThrows(BusinessException.class,
                () -> auth.login(disabledName, PASSWORD, source));
        assertEquals(401, disabledFailure.status());
        assertEquals("UNAUTHENTICATED", disabledFailure.code());
        assertEquals(1, disabled.compareCalls.get());
        assertFalse(disabled.compareActive.get());
        assertEquals(0, disabled.writeFactsCalls.get());
        assertEquals(0, disabled.issueCalls.get());

        String lockedName = unique("locked-login");
        String lockedSource = source();
        for (int i = 0; i < 5; i++) {
            loginAttemptGuard.recordFailure(lockedName, lockedSource);
        }
        assertTrue(loginAttemptGuard.guardFor(lockedName, lockedSource).isPresent());
        clearInvocations(userRepository);
        Probe locked = newProbe();
        BusinessException limited = assertThrows(BusinessException.class,
                () -> auth.login(lockedName, PASSWORD, lockedSource));
        assertEquals(429, limited.status());
        assertEquals("RATE_LIMITED", limited.code());
        verify(userRepository, never()).findByUsername(lockedName);
        verify(userRepository, never()).passwordMatches(any(User.class), anyString());
        verify(userRepository, never()).passwordMatchesUnknown(anyString());
        assertEquals(0, locked.writeFactsCalls.get());
        assertEquals(0, locked.issueCalls.get());

        assertEquals(sessionsBefore, sessionCount());
        assertEquals(successBefore, successCount());
        verify(loginAttemptGuard, never()).recordSuccess(anyString());
    }

    @Test
    @DisplayName("真实 MySQL：并发改密后普通与升级登录都不覆盖新散列，升级与会话同事务回滚")
    void concurrentLoginRevalidatesCurrentFactsForNormalAndUpgradePaths() {
        installProbeStubs();
        clearInvocations(loginAttemptGuard);
        String source = source();
        long sessionsBefore = sessionCount();
        long successBefore = successCount();

        for (int cost : new int[]{12, 4}) {
            String name = unique(cost == 12 ? "reset-normal" : "reset-legacy");
            long id = createUser(name, PASSWORD, "员工", cost);
            String resetHash = new BCryptPasswordEncoder(12).encode("Reset-" + UUID.randomUUID());
            Probe probe = newProbe();
            afterPasswordMatches.set(() -> jdbc.update(
                    "update app_user set password_hash=? where user_id=?", resetHash, id));
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> auth.login(name, PASSWORD, source));
            afterPasswordMatches.set(null);
            assertEquals(401, failure.status(), "并发改密后旧口令登录必须失败");
            assertEquals(resetHash, jdbc.queryForObject(
                    "select password_hash from app_user where user_id=?", String.class, id),
                    "旧登录不得覆盖并发改密后的新散列");
            assertFalse(probe.compareActive.get());
            assertTrue(probe.revalidateActive.get());
            assertEquals(0, probe.issueCalls.get());
            assertEquals(0, probe.upgradeCalls.get());
            if (cost == 4) {
                assertTrue(probe.encodeCalls.get() > 0, "旧散列登录应先计算升级散列");
            }
        }

        String atomicName = unique("upgrade-rollback");
        long atomicId = createUser(atomicName, PASSWORD, "员工", 4);
        String legacyHash = jdbc.queryForObject(
                "select password_hash from app_user where user_id=?", String.class, atomicId);
        Probe atomic = newProbe();
        doAnswer(invocation -> {
            throw new IllegalStateException("forced session issue failure");
        }).when(authSessionOperations).issue(anyLong(), any());
        assertThrows(IllegalStateException.class,
                () -> auth.login(atomicName, PASSWORD, source));
        assertTrue(atomic.encodeCalls.get() > 0);
        assertTrue(atomic.revalidateActive.get());
        assertTrue(atomic.upgradeActive.get(), "条件散列更新应处于短写事务内");
        assertTrue(atomic.upgradeCalls.get() > 0);
        assertEquals(legacyHash, jdbc.queryForObject(
                "select password_hash from app_user where user_id=?", String.class, atomicId),
                "会话写入失败必须整体回滚条件散列更新");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=?", Integer.class, atomicId));

        assertEquals(sessionsBefore, sessionCount());
        assertEquals(successBefore, successCount());
        verify(loginAttemptGuard, never()).recordSuccess(anyString());
    }

    @Test
    @DisplayName("真实 MySQL：并发登录超过连接池时 BCrypt 阶段不占用池连接")
    void concurrentLoginsDoNotHoldPoolConnectionsDuringBcrypt() throws Exception {
        installProbeStubs();
        clearInvocations(loginAttemptGuard);
        String source = source();
        HikariDataSource hikari = dataSource.unwrap(HikariDataSource.class);
        int concurrent = hikari.getMaximumPoolSize() + 3;
        List<String> names = new ArrayList<>();
        for (int i = 0; i < concurrent; i++) {
            String name = unique("bcrypt-pool-" + i);
            createUser(name, PASSWORD, "员工", 12);
            names.add(name);
        }
        CountDownLatch allInBcrypt = new CountDownLatch(concurrent);
        doAnswer(invocation -> {
            allInBcrypt.countDown();
            if (!allInBcrypt.await(20, TimeUnit.SECONDS)) {
                throw new AssertionError(
                        "BCrypt 阶段未能同时进入，数据库连接疑似被登录事务占用");
            }
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).passwordMatches(any(User.class), anyString());
        ExecutorService pool = Executors.newFixedThreadPool(concurrent);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<AuthDtos.LoginResult>> futures = new ArrayList<>();
        try {
            for (String name : names) {
                futures.add(pool.submit(() -> {
                    start.await();
                    return auth.login(name, PASSWORD, source);
                }));
            }
            start.countDown();
            for (Future<AuthDtos.LoginResult> future : futures) {
                AuthDtos.LoginResult result = future.get(30, TimeUnit.SECONDS);
                assertNotNull(result.token());
                assertTrue(sessions.resolve("Bearer " + result.token()).isPresent());
            }
        } finally {
            pool.shutdownNow();
        }
    }

    private Probe newProbe() {
        Probe probe = new Probe();
        probeRef.set(probe);
        return probe;
    }

    private long createUser(String username, String password, String position, int bcryptCost) {
        long id = 9_810_000_000L + USER_SEQ.incrementAndGet();
        String hash = new BCryptPasswordEncoder(bcryptCost).encode(password);
        TestDatabaseFixtures.upsertUser(jdbc, id, username, username + "姓名", position);
        jdbc.update("update app_user set password_hash=?, status='ENABLED', "
                        + "department_id=null, team_id=null where user_id=?",
                hash, id);
        appUserIds.add(id);
        return id;
    }

    private static String unique(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    }

    private static String source() {
        return "test-source-" + UUID.randomUUID();
    }

    private long successCount() {
        return authMetrics.snapshot().getOrDefault(AuthMetrics.Event.SUCCESS.name(), 0L);
    }

    private long sessionCount() {
        Long count = jdbc.queryForObject("select count(*) from auth_session", Long.class);
        return count == null ? 0L : count;
    }

    private void installProbeStubs() {
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.lookupActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.lookupReadOnly.set(TransactionSynchronizationManager.isCurrentTransactionReadOnly());
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).findByUsername(anyString());
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.compareActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.compareCalls.incrementAndGet();
            boolean matched = (Boolean) realRepositoryAnswer.answer(invocation);
            Runnable mutation = afterPasswordMatches.get();
            if (mutation != null) {
                mutation.run();
            }
            return matched;
        }).when(userRepository).passwordMatches(any(User.class), anyString());
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.unknownCompareActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.unknownCompareCalls.incrementAndGet();
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).passwordMatchesUnknown(anyString());
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.encodeActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.encodeCalls.incrementAndGet();
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).encodePassword(anyString());
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.lockActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.writeFactsCalls.incrementAndGet();
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).lockById(anyLong());
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.revalidateActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.revalidateReadOnly.set(TransactionSynchronizationManager.isCurrentTransactionReadOnly());
            probe.writeFactsCalls.incrementAndGet();
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).findFreshLoginFacts(anyLong());
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.upgradeActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.upgradeCalls.incrementAndGet();
            probe.writeFactsCalls.incrementAndGet();
            return realRepositoryAnswer.answer(invocation);
        }).when(userRepository).replacePasswordHashIfCurrent(
                anyLong(), anyString(), anyString(), any(Instant.class));
        doAnswer(invocation -> {
            Probe probe = probeRef.get();
            probe.issueActive.set(TransactionSynchronizationManager.isActualTransactionActive());
            probe.issueCalls.incrementAndGet();
            return invocation.callRealMethod();
        }).when(authSessionOperations).issue(anyLong(), any());
    }

    private static final class Probe {
        final AtomicBoolean lookupActive = new AtomicBoolean();
        final AtomicBoolean lookupReadOnly = new AtomicBoolean();
        final AtomicBoolean compareActive = new AtomicBoolean();
        final AtomicInteger compareCalls = new AtomicInteger();
        final AtomicBoolean unknownCompareActive = new AtomicBoolean();
        final AtomicInteger unknownCompareCalls = new AtomicInteger();
        final AtomicBoolean encodeActive = new AtomicBoolean();
        final AtomicInteger encodeCalls = new AtomicInteger();
        final AtomicBoolean lockActive = new AtomicBoolean();
        final AtomicBoolean revalidateActive = new AtomicBoolean();
        final AtomicBoolean revalidateReadOnly = new AtomicBoolean();
        final AtomicBoolean upgradeActive = new AtomicBoolean();
        final AtomicInteger upgradeCalls = new AtomicInteger();
        final AtomicBoolean issueActive = new AtomicBoolean();
        final AtomicInteger issueCalls = new AtomicInteger();
        final AtomicInteger writeFactsCalls = new AtomicInteger();
    }
}
