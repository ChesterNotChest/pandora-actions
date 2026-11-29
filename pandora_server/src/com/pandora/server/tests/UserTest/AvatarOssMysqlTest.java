package com.pandora.server.tests.UserTest;

import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Position;
import com.pandora.server.services.AvatarCleanupService;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserModule.AvatarCompensationPort;
import com.pandora.server.services.UserModule.AvatarObjectCleanup;
import com.pandora.server.services.UserModule.AvatarObjectKeys;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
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
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.orm.jpa.JpaTransactionManager;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

import jakarta.persistence.EntityManagerFactory;
import javax.sql.DataSource;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.SQLException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.beans.factory.ObjectProvider;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/** 真实 MySQL 事务下的头像替换，OSS 使用显式测试替身。 */
@SpringBootTest(properties = "pandora.oss.key-prefix=dev")
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AvatarOssMysqlTest.OssTestConfiguration.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AvatarOssMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class OssTestConfiguration {
        @Bean
        @Primary
        OssStorage avatarTestOssStorage() throws Exception {
            return new TestOssStorage(Files.createTempDirectory("avatar-oss-"));
        }

        @Bean
        OssStorageProperties avatarTestOssProperties() {
            OssStorageProperties properties = new OssStorageProperties();
            properties.setBucket("test-bucket");
            properties.setRegion("cn-hangzhou");
            properties.setKeyPrefix("dev");
            properties.setCredentialsMode(OssStorageProperties.CREDENTIALS_MODE_ECS_RAM_ROLE);
            properties.validate();
            return properties;
        }

        @Bean
        @Primary
        TrackingCompensation avatarTrackingCompensation(AvatarCleanupService cleanup) {
            return new TrackingCompensation(cleanup);
        }

        @Bean
        @Primary
        FaultDataSource avatarCommitDataSource() {
            String host = System.getenv().getOrDefault("DB_HOST", "localhost");
            String port = System.getenv().getOrDefault("DB_PORT", "3306");
            String database = System.getenv("DB_NAME");
            DriverManagerDataSource delegate = new DriverManagerDataSource();
            delegate.setDriverClassName("com.mysql.cj.jdbc.Driver");
            delegate.setUrl("jdbc:mysql://" + host + ":" + port + "/" + database
                    + "?characterEncoding=UTF-8&connectionTimeZone=UTC"
                    + "&forceConnectionTimeZoneToSession=true"
                    + "&sslMode=DISABLED&allowPublicKeyRetrieval=true");
            delegate.setUsername(System.getenv().getOrDefault("DB_USER", "root"));
            delegate.setPassword(System.getenv().getOrDefault("DB_PASSWORD", ""));
            return new FaultDataSource(delegate);
        }

        @Bean(name = "transactionManager")
        @Primary
        JpaTransactionManager avatarCommitTransactionManager(
                EntityManagerFactory entityManagerFactory,
                FaultDataSource dataSource) {
            JpaTransactionManager manager = new JpaTransactionManager(entityManagerFactory);
            manager.setDataSource(dataSource);
            manager.setRollbackOnCommitFailure(true);
            return manager;
        }

    }

    /** 仅观测 AvatarService 是否进入独立补偿入口，仍委托真实清理事务。 */
    static final class TrackingCompensation implements AvatarCompensationPort {
        private final AvatarCompensationPort delegate;
        final AtomicInteger calls = new AtomicInteger();
        volatile String lastKey;

        TrackingCompensation(AvatarCompensationPort delegate) {
            this.delegate = delegate;
        }

        @Override
        public void compensateNewObject(long userId, String objectKey) {
            calls.incrementAndGet();
            lastKey = objectKey;
            delegate.compensateNewObject(userId, objectKey);
        }
    }

    /** 真实 JDBC 委托；只在显式置位时让业务事务的 commit 委托前失败。 */
    static final class FaultDataSource implements DataSource {
        enum FaultMode { NONE, FAIL_BEFORE_ROLLBACK, FAIL_AFTER_COMMIT }
        private final DataSource delegate;
        volatile FaultMode mode = FaultMode.NONE;
        final ThreadLocal<Boolean> configureLockWaitTimeoutForCurrentThread = new ThreadLocal<>();
        final AtomicInteger lockWaitTimeoutsObserved = new AtomicInteger();
        final AtomicInteger lockWaitTimeoutsRestored = new AtomicInteger();
        final AtomicBoolean failCommit = new AtomicBoolean();
        final AtomicInteger commitAttempts = new AtomicInteger();
        final AtomicInteger commitFailures = new AtomicInteger();
        final AtomicInteger rollbacks = new AtomicInteger();

        FaultDataSource(DataSource delegate) {
            this.delegate = delegate;
        }

        @Override
        public Connection getConnection() throws SQLException {
            return proxy(delegate.getConnection());
        }

        @Override
        public Connection getConnection(String username, String password) throws SQLException {
            return proxy(delegate.getConnection(username, password));
        }

        private Connection proxy(Connection connection) {
            boolean configureTimeout = Boolean.TRUE.equals(
                    configureLockWaitTimeoutForCurrentThread.get());
            int originalLockWaitTimeout = -1;
            if (configureTimeout) {
                originalLockWaitTimeout = queryLockWaitTimeout(connection);
                try (java.sql.Statement statement = connection.createStatement()) {
                    statement.execute("SET SESSION innodb_lock_wait_timeout=1");
                } catch (SQLException ex) {
                    throw new IllegalStateException(ex);
                }
            }
            int restoreValue = originalLockWaitTimeout;
            AtomicBoolean restored = new AtomicBoolean();
            return (Connection) Proxy.newProxyInstance(
                    Connection.class.getClassLoader(),
                    new Class<?>[]{Connection.class},
                    (proxy, method, args) -> {
                        if (configureTimeout && "close".equals(method.getName())
                                && restored.compareAndSet(false, true)) {
                            try (java.sql.Statement statement = connection.createStatement()) {
                                statement.execute("SET SESSION innodb_lock_wait_timeout="
                                        + restoreValue);
                                lockWaitTimeoutsRestored.incrementAndGet();
                            }
                        }
                        if ("commit".equals(method.getName())) {
                            commitAttempts.incrementAndGet();
                            if (failCommit.getAndSet(false)
                                    || mode == FaultMode.FAIL_BEFORE_ROLLBACK) {
                                if (mode == FaultMode.FAIL_BEFORE_ROLLBACK) {
                                    connection.rollback();
                                    mode = FaultMode.NONE;
                                }
                                commitFailures.incrementAndGet();
                                throw new SQLException("forced commit failure before delegate");
                            }
                            if (mode == FaultMode.FAIL_AFTER_COMMIT) {
                                mode = FaultMode.NONE;
                                method.invoke(connection, args);
                                commitFailures.incrementAndGet();
                                throw new SQLException("forced commit failure after delegate");
                            }
                        } else if ("rollback".equals(method.getName())) {
                            rollbacks.incrementAndGet();
                        }
                        try {
                            Object result = invoke(connection, method, args);
                            if ("createStatement".equals(method.getName())
                                    && result instanceof java.sql.Statement statement) {
                                return observeStatement(statement, java.sql.Statement.class);
                            }
                            if ("prepareStatement".equals(method.getName())
                                    && result instanceof java.sql.PreparedStatement statement) {
                                return observeStatement(statement, java.sql.PreparedStatement.class);
                            }
                            if ("prepareCall".equals(method.getName())
                                    && result instanceof java.sql.CallableStatement statement) {
                                return observeStatement(statement, java.sql.CallableStatement.class);
                            }
                            return result;
                        } catch (InvocationTargetException ex) {
                            throw ex.getCause();
                        }
                    });
        }

        private Object observeStatement(java.sql.Statement statement, Class<?> type) {
            return Proxy.newProxyInstance(
                    type.getClassLoader(),
                    new Class<?>[]{type},
                    (proxy, method, args) -> {
                        try {
                            return invoke(statement, method, args);
                        } catch (InvocationTargetException ex) {
                            throw ex.getCause();
                        }
                    });
        }

        private Object invoke(Object target, java.lang.reflect.Method method, Object[] args)
                throws Throwable {
            try {
                return method.invoke(target, args);
            } catch (InvocationTargetException ex) {
                Throwable cause = ex.getCause();
                if (cause instanceof SQLException sql && sql.getErrorCode() == 1205) {
                    lockWaitTimeoutsObserved.incrementAndGet();
                }
                throw ex;
            }
        }

        private static int queryLockWaitTimeout(Connection connection) {
            try (java.sql.Statement statement = connection.createStatement();
                 java.sql.ResultSet rows = statement.executeQuery(
                         "SELECT @@SESSION.innodb_lock_wait_timeout")) {
                rows.next();
                return rows.getInt(1);
            } catch (SQLException ex) {
                throw new IllegalStateException(ex);
            }
        }

        @Override public java.io.PrintWriter getLogWriter() throws SQLException { return delegate.getLogWriter(); }
        @Override public void setLogWriter(java.io.PrintWriter out) throws SQLException { delegate.setLogWriter(out); }
        @Override public void setLoginTimeout(int seconds) throws SQLException { delegate.setLoginTimeout(seconds); }
        @Override public int getLoginTimeout() throws SQLException { return delegate.getLoginTimeout(); }
        @Override public java.util.logging.Logger getParentLogger() throws java.sql.SQLFeatureNotSupportedException { return delegate.getParentLogger(); }
        @Override public <T> T unwrap(Class<T> iface) throws SQLException { return delegate.unwrap(iface); }
        @Override public boolean isWrapperFor(Class<?> iface) throws SQLException { return delegate.isWrapperFor(iface); }
    }

    @Autowired
    private AvatarService avatars;
    @Autowired
    private UserRepository users;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private PermissionService permissions;
    @Autowired
    private UserLifecycleLockPort lifecycleLock;
    @Autowired
    private OssStorage storage;
    @Autowired
    private PlatformTransactionManager transactionManager;
    @Autowired
    private FaultDataSource faultDataSource;
    @Autowired
    private AvatarObjectCleanup objectCleanup;
    @Autowired
    private OssStorageProperties ossProperties;
    @Autowired
    private TrackingCompensation trackingCompensation;

    private long userId;
    private UserFact actor;
    private final List<String> createdKeys = new ArrayList<>();

    @BeforeEach
    void setUp() {
        ((TestOssStorage) storage).reset();
        userId = Math.abs(UUID.randomUUID().getMostSignificantBits() % 900_000_000L) + 1_000_000_000L;
        TestDatabaseFixtures.upsertUser(jdbc, userId, "avatar-oss-" + userId, "头像用户", "员工");
        actor = new UserFact(userId, Position.STAFF.role());
    }

    @AfterEach
    void tearDown() {
        jdbc.execute("drop trigger if exists avatar_save_fail");
        jdbc.update("delete from app_user where user_id=?", userId);
    }

    @Test
    @DisplayName("无真实事务时在任何 PUT 前明确失败")
    void noTransactionRejectsBeforePut() {
        TestOssStorage testStorage = (TestOssStorage) storage;
        AvatarService raw = new AvatarService(users, permissions, lifecycleLock, testStorage, "");
        int before = testStorage.putCount;

        BusinessException failure = assertThrows(BusinessException.class,
                () -> raw.uploadOwn(actor, pngFile(64, 64)));

        assertEquals("INTERNAL_ERROR", failure.code());
        assertEquals(before, testStorage.putCount, "无事务不得发生 PUT");
    }

    @Test
    @DisplayName("归一化内容提交后立即可读")
    void normalizedContentCommitsAndIsReadableImmediately() {
        TestOssStorage testStorage = (TestOssStorage) storage;
        UserDtos.AvatarUpload uploaded = avatars.uploadOwn(actor, pngFile(800, 600));

        String key = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        assertNotNull(key);
        assertTrue(testStorage.read(userId, key).orElseThrow().length > 0);
        assertTrue(uploaded.avatarUrl().startsWith("/api/users/" + userId + "/avatar?v="));

        AvatarService.AvatarContent content = avatars.read(actor, userId);
        assertArrayEquals(testStorage.read(userId, key).orElseThrow(), content.bytes());
        assertNotNull(content.etag());
    }

    @Test
    @DisplayName("真实保存/flush失败与事务回滚只补偿本次新对象")
    void rollbackAfterSaveFlushOrCommitCompensatesOnlyNewObject() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        byte[] oldBytes = ((TestOssStorage) storage).read(userId, oldKey).orElseThrow();

        String constraint = "ck_avatar_rollback_" + userId;
        jdbc.execute("alter table app_user add constraint " + constraint
                + " check (username <> 'avatar-oss-" + userId + "'"
                + " or avatar_object_key is null"
                + " or avatar_object_key = '" + oldKey + "')");
        try {
            assertThrows(RuntimeException.class,
                    () -> avatars.uploadOwn(actor, pngFile(80, 80)));
        } finally {
            jdbc.execute("alter table app_user drop constraint " + constraint);
        }
        assertEquals(oldKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        assertArrayEquals(oldBytes, ((TestOssStorage) storage).read(userId, oldKey).orElseThrow());
        assertEquals(1, ((TestOssStorage) storage).keys(userId).size(),
                "flush/提交失败后新对象应被补偿删除");

        int before = ((TestOssStorage) storage).putCount;
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            avatars.uploadOwn(actor, pngFile(96, 96));
            status.setRollbackOnly();
        });
        assertEquals(oldKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        assertArrayEquals(oldBytes, ((TestOssStorage) storage).read(userId, oldKey).orElseThrow());
        assertEquals(before + 1, ((TestOssStorage) storage).putCount);
        assertEquals(1, ((TestOssStorage) storage).keys(userId).size(),
                "回滚后新对象应被补偿删除");
    }

    @Test
    @DisplayName("afterCommit 删旧失败仍返回已提交的新头像")
    void afterCommitDeleteFailureStillReturnsCommittedAvatar() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        TestOssStorage testStorage = (TestOssStorage) storage;
        testStorage.failDelete = true;
        try {
            UserDtos.AvatarUpload uploaded = avatars.uploadOwn(actor, pngFile(80, 80));
            String newKey = jdbc.queryForObject(
                    "select avatar_object_key from app_user where user_id=?",
                    String.class, userId);
            assertNotEquals(oldKey, newKey);
            assertNotNull(testStorage.read(userId, newKey).orElse(null));
            assertNotNull(testStorage.read(userId, oldKey).orElse(null));
            assertEquals("/api/users/" + userId + "/avatar?v="
                    + AvatarObjectKeys.version(newKey), uploaded.avatarUrl());
        } finally {
            testStorage.failDelete = false;
        }
    }

    @Test
    @DisplayName("PUT 明确拒绝或响应丢失都不提交引用，未知对象保留")
    void putFailureAndLostResponseDoNotCommitReference() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        TestOssStorage testStorage = (TestOssStorage) storage;

        testStorage.failPut = true;
        try {
            assertThrows(RuntimeException.class, () -> avatars.uploadOwn(actor, pngFile(80, 80)));
        } finally {
            testStorage.failPut = false;
        }
        assertEquals(oldKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        assertEquals(1, testStorage.keys(userId).size(), "明确拒绝不得写入新对象");

        testStorage.losePutResponse = true;
        int before = testStorage.putCount;
        assertThrows(RuntimeException.class, () -> avatars.uploadOwn(actor, pngFile(96, 96)));
        assertEquals(oldKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        assertEquals(before + 1, testStorage.putCount);
        assertEquals(2, testStorage.keys(userId).size(),
                "响应丢失的未知对象必须保留供后续清理");
    }

    @Test
    @DisplayName("Key 冲突不覆盖或删除既有对象")
    void collisionNeverDeletesExistingObject() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        byte[] oldBytes = ((TestOssStorage) storage).read(userId, oldKey).orElseThrow();
        TestOssStorage testStorage = (TestOssStorage) storage;
        int deletes = testStorage.deleteCount;

        testStorage.collideNext = true;
        assertThrows(RuntimeException.class, () -> avatars.uploadOwn(actor, pngFile(80, 80)));

        assertEquals(oldKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        assertArrayEquals(oldBytes, testStorage.read(userId, oldKey).orElseThrow());
        assertEquals(deletes, testStorage.deleteCount, "冲突不得触发 DELETE");
    }

    @Test
    @DisplayName("非法引用不驱动外部对象删除")
    void invalidReferencesNeverDriveExternalDeletion() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        TestOssStorage testStorage = (TestOssStorage) storage;
        int deletes = testStorage.deleteCount;
        jdbc.update("update app_user set avatar_object_key='dev/foreign/avatar.png' where user_id=?",
                userId);

        BusinessException readFailure = assertThrows(BusinessException.class,
                () -> avatars.read(actor, userId));
        assertEquals("NOT_FOUND", readFailure.code());
        avatars.uploadOwn(actor, pngFile(80, 80));

        assertEquals(deletes, testStorage.deleteCount,
                "非法旧引用不得成为外部 DELETE 的依据");
    }

    @Test
    @DisplayName("双连接并发替换按用户锁串行，最终引用不被误删")
    void concurrentReplacementsUseUserLock() throws Exception {
        TestOssStorage testStorage = (TestOssStorage) storage;
        CountDownLatch release = new CountDownLatch(1);
        CountDownLatch firstPut = new CountDownLatch(1);
        testStorage.blockPut = release;
        testStorage.putStarted = firstPut;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<UserDtos.AvatarUpload> first = pool.submit(() -> avatars.uploadOwn(actor, pngFile(64, 64)));
            assertTrue(firstPut.await(10, TimeUnit.SECONDS));
            Future<UserDtos.AvatarUpload> second = pool.submit(() -> avatars.uploadOwn(actor, pngFile(96, 96)));
            Thread.sleep(300);
            assertEquals(1, testStorage.putCount, "后写应等待用户行锁，不得先 PUT");
            release.countDown();
            assertNotNull(first.get(20, TimeUnit.SECONDS));
            assertNotNull(second.get(20, TimeUnit.SECONDS));
        } finally {
            release.countDown();
            testStorage.blockPut = null;
            pool.shutdownNow();
        }

        String finalKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        assertNotNull(testStorage.read(userId, finalKey).orElse(null));
        assertEquals(1, testStorage.keys(userId).size(), "最终只应保留当前引用对象");
    }

    @Test
    @DisplayName("实际 commit 故障在真实 rollback 后补偿新对象")
    void actualCommitFailureRollsBackAndCompensatesNewObject() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        byte[] oldBytes = ((TestOssStorage) storage).read(userId, oldKey).orElseThrow();
        int putCount = ((TestOssStorage) storage).putCount;

        faultDataSource.commitAttempts.set(0);
        faultDataSource.commitFailures.set(0);
        faultDataSource.rollbacks.set(0);
        faultDataSource.failCommit.set(true);
        try {
            TransactionTemplate template = new TransactionTemplate(transactionManager);
            assertThrows(RuntimeException.class, () -> template.executeWithoutResult(status ->
                    avatars.uploadOwn(actor, pngFile(80, 80))));
        } finally {
            faultDataSource.failCommit.set(false);
        }

        assertTrue(faultDataSource.commitFailures.get() > 0, "必须命中 commit 故障代理");
        assertTrue(faultDataSource.rollbacks.get() > 0, "commit 故障必须触发真实 rollback");
        assertEquals(oldKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        assertArrayEquals(oldBytes, ((TestOssStorage) storage).read(userId, oldKey).orElseThrow());
        assertEquals(putCount + 1, ((TestOssStorage) storage).putCount);
        assertEquals(1, ((TestOssStorage) storage).keys(userId).size(),
                "实际 commit 失败后新对象应被回滚补偿删除");
    }

    @Test
    @DisplayName("扫描回收无引用对象，删除失败下一轮重试")
    void sweepRecoversOrphansWithoutCallbackState() throws Exception {
        avatars.uploadOwn(actor, pngFile(64, 64));
        String current = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        TestOssStorage testStorage = (TestOssStorage) storage;
        String orphan = AvatarObjectKeys.newKey("dev", userId);
        testStorage.put(orphan, AvatarTestImages.png(32, 32), 1, "image/png");
        testStorage.setTimestamp(orphan, Instant.now().minusSeconds(120));

        AvatarCleanupService service = cleanupService(60_000, 10, 10);
        testStorage.failDelete = true;
        assertEquals(0, service.runOnce(), "删除失败不得宣称回收");
        assertNotNull(testStorage.read(userId, orphan).orElse(null));

        testStorage.failDelete = false;
        assertEquals(1, service.runOnce());
        assertNull(testStorage.read(userId, orphan).orElse(null));
        assertNotNull(testStorage.read(userId, current).orElse(null));
    }

    @Test
    @DisplayName("宽限前、等于与后边界严格；年轻对象保留")
    void cleanupWaitsForWriterAndSkipsYoungOrUncertainObjects() throws Exception {
        Instant now = Instant.now();
        TestOssStorage testStorage = (TestOssStorage) storage;
        String young = AvatarObjectKeys.newKey("dev", userId);
        String equal = AvatarObjectKeys.newKey("dev", userId);
        String old = AvatarObjectKeys.newKey("dev", userId);
        for (String key : List.of(young, equal, old)) {
            testStorage.put(key, AvatarTestImages.png(32, 32), 1, "image/png");
        }
        testStorage.setTimestamp(young, now);
        testStorage.setTimestamp(equal, now.minusMillis(60_000));
        testStorage.setTimestamp(old, now.minusMillis(60_001));

        AvatarCleanupService service = cleanupServiceAt(now, 60_000, 10, 10);
        assertEquals(1, service.runOnce(), "只删除严格超过宽限期的对象");
        assertNotNull(testStorage.read(userId, young).orElse(null));
        assertNotNull(testStorage.read(userId, equal).orElse(null));
        assertNull(testStorage.read(userId, old).orElse(null));

        avatars.uploadOwn(actor, pngFile(64, 64));
        String orphan = AvatarObjectKeys.newKey("dev", userId);
        testStorage.put(orphan, AvatarTestImages.png(32, 32), 1, "image/png");
        testStorage.setTimestamp(orphan, Instant.now().minusSeconds(120));
        CountDownLatch releaseUpload = new CountDownLatch(1);
        CountDownLatch uploadPutEntered = new CountDownLatch(1);
        testStorage.blockPut = releaseUpload;
        testStorage.putStarted = uploadPutEntered;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<UserDtos.AvatarUpload> upload = pool.submit(
                    () -> avatars.uploadOwn(actor, pngFile(96, 96)));
            assertTrue(uploadPutEntered.await(10, TimeUnit.SECONDS));
            Future<Integer> cleanup = pool.submit(service::runOnce);
            Thread.sleep(300);
            assertFalse(cleanup.isDone(), "上传持锁期间清理必须等待");
            releaseUpload.countDown();
            assertNotNull(upload.get(20, TimeUnit.SECONDS));
            assertTrue(cleanup.get(20, TimeUnit.SECONDS) >= 0);
        } finally {
            releaseUpload.countDown();
            testStorage.blockPut = null;
            pool.shutdownNow();
        }
        String current = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        assertNotNull(testStorage.read(userId, current).orElse(null));
        assertNull(testStorage.read(userId, orphan).orElse(null));

    }

    @Test
    @DisplayName("分页限额推进，list 失败零猜删")
    void cleanupPreservesMalformedForeignAndUnresolvedObjects() throws Exception {
        TestOssStorage testStorage = (TestOssStorage) storage;
        String malformed = "dev/avatars/" + userId + "/not-a-uuid.png";
        String foreign = "other/avatars/" + userId + "/" + UUID.randomUUID() + ".png";
        String unresolved = "dev/avatars/999999999/" + UUID.randomUUID() + ".png";
        String valid = AvatarObjectKeys.newKey("dev", userId);
        for (String key : List.of(malformed, foreign, unresolved, valid)) {
            testStorage.put(key, AvatarTestImages.png(32, 32), 1, "image/png");
            testStorage.setTimestamp(key, Instant.now().minusSeconds(120));
        }

        AvatarCleanupService service = cleanupService(60_000, 2, 1);
        int first = service.runOnce();
        assertTrue(first <= 2);
        assertTrue(testStorage.rawExists(malformed));
        assertTrue(testStorage.rawExists(foreign));
        assertTrue(testStorage.rawExists(unresolved));

        testStorage.failListOnce = true;
        String untouched = AvatarObjectKeys.newKey("dev", userId);
        testStorage.put(untouched, AvatarTestImages.png(32, 32), 1, "image/png");
        testStorage.setTimestamp(untouched, Instant.now().minusSeconds(120));
        assertEquals(0, service.runOnce(), "list 失败不得猜测删除");
        assertTrue(testStorage.rawExists(untouched));
    }

    private AvatarCleanupService cleanupService(long graceMs, int batch, int pages) {
        return cleanupServiceAt(Instant.now(), graceMs, batch, pages);
    }

    private AvatarCleanupService cleanupServiceAt(
            Instant now, long graceMs, int batch, int pages) {
        return new AvatarCleanupService(
                provider(storage),
                provider(ossProperties),
                objectCleanup,
                transactionManager,
                Clock.fixed(now, java.time.ZoneOffset.UTC),
                graceMs, batch, pages);
    }

    private static <T> ObjectProvider<T> provider(T value) {
        return new ObjectProvider<>() {
            @Override public T getObject() { return value; }
            @Override public T getObject(Object... args) { return value; }
            @Override public T getIfAvailable() { return value; }
            @Override public T getIfUnique() { return value; }
        };
    }

    @Test
    @DisplayName("UNKNOWN 故障注入：提交成功保留新引用，回滚孤儿由清理回收")
    void unknownCommitDefersDeletionUntilCurrentRead() throws Exception {
        avatars.uploadOwn(actor, pngFile(64, 64));
        TestOssStorage testStorage = (TestOssStorage) storage;
        Set<String> beforeCommit = new HashSet<>(testStorage.keys(userId));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);

        faultDataSource.mode = FaultDataSource.FaultMode.FAIL_AFTER_COMMIT;
        try {
            TransactionTemplate template = new TransactionTemplate(transactionManager);
            assertThrows(RuntimeException.class, () -> template.executeWithoutResult(status -> {
                avatars.uploadOwn(actor, pngFile(80, 80));
                wrapAvatarCompletionAsUnknown();
            }));
        } finally {
            faultDataSource.mode = FaultDataSource.FaultMode.NONE;
        }
        String committedKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        Set<String> afterCommit = new HashSet<>(testStorage.keys(userId));
        Set<String> committedNew = new HashSet<>(afterCommit);
        committedNew.removeAll(beforeCommit);
        assertEquals(1, committedNew.size(), "精确取得本次提交的新 Key");
        assertEquals(committedKey, committedNew.iterator().next());
        assertTrue(testStorage.rawExists(committedKey));
        assertTrue(testStorage.rawExists(oldKey), "UNKNOWN 下不得删旧对象");

        Set<String> beforeRollback = new HashSet<>(testStorage.keys(userId));
        faultDataSource.mode = FaultDataSource.FaultMode.FAIL_BEFORE_ROLLBACK;
        try {
            TransactionTemplate template = new TransactionTemplate(transactionManager);
            assertThrows(RuntimeException.class, () -> template.executeWithoutResult(status -> {
                avatars.uploadOwn(actor, pngFile(96, 96));
                wrapAvatarCompletionAsUnknown();
            }));
        } finally {
            faultDataSource.mode = FaultDataSource.FaultMode.NONE;
        }
        assertEquals(committedKey, jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId));
        Set<String> afterRollback = new HashSet<>(testStorage.keys(userId));
        Set<String> rollbackOrphans = new HashSet<>(afterRollback);
        rollbackOrphans.removeAll(beforeRollback);
        assertEquals(1, rollbackOrphans.size(), "精确取得本次回滚的新孤儿");
        String orphan = rollbackOrphans.iterator().next();
        assertNotEquals(committedKey, orphan);
        assertNotEquals(oldKey, orphan);

        testStorage.setTimestamp(orphan, Instant.now().minusSeconds(120));
        assertEquals(1, cleanupServiceAt(Instant.now(), 60_000, 10, 10).runOnce());
        assertFalse(testStorage.rawExists(orphan));
        assertTrue(testStorage.rawExists(committedKey), "当前引用不得被清理");
    }

    /** 仅把 AvatarService 的回调结果置为 UNKNOWN；Spring/JPA 同步器完整保留。 */
    @SuppressWarnings("unchecked")
    private static void wrapAvatarCompletionAsUnknown() {
        try {
            java.lang.reflect.Field field = TransactionSynchronizationManager.class
                    .getDeclaredField("synchronizations");
            field.setAccessible(true);
            ThreadLocal<java.util.Set<TransactionSynchronization>> local =
                    (ThreadLocal<java.util.Set<TransactionSynchronization>>) field.get(null);
            java.util.Set<TransactionSynchronization> all = local.get();
            assertNotNull(all);
            List<TransactionSynchronization> avatarSyncs = all.stream()
                    .filter(s -> s.getClass().getName().contains("AvatarService$"))
                    .toList();
            assertEquals(1, avatarSyncs.size(), "必须只包装 AvatarService 的一个同步器");
            TransactionSynchronization original = avatarSyncs.get(0);
            all.remove(original);
            all.add(new TransactionSynchronization() {
                @Override public void afterCommit() { original.afterCommit(); }
                @Override public void afterCompletion(int status) {
                    original.afterCompletion(TransactionSynchronization.STATUS_UNKNOWN);
                }
            });
        } catch (ReflectiveOperationException ex) {
            throw new IllegalStateException("无法包装 Avatar 同步器", ex);
        }
    }

    @Test
    @DisplayName("原生 FAIL_AFTER_COMMIT 走独立补偿但不得删除已提交当前 Key")
    void naturalFailAfterCommitKeepsCommittedKey() {
        avatars.uploadOwn(actor, pngFile(64, 64));
        TestOssStorage testStorage = (TestOssStorage) storage;
        Set<String> before = new HashSet<>(testStorage.keys(userId));
        String oldKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        int compensationCalls = trackingCompensation.calls.get();
        faultDataSource.mode = FaultDataSource.FaultMode.FAIL_AFTER_COMMIT;
        try {
            TransactionTemplate template = new TransactionTemplate(transactionManager);
            assertThrows(RuntimeException.class, () -> template.executeWithoutResult(status ->
                    avatars.uploadOwn(actor, pngFile(80, 80))));
        } finally {
            faultDataSource.mode = FaultDataSource.FaultMode.NONE;
        }
        String newKey = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        Set<String> after = new HashSet<>(testStorage.keys(userId));
        Set<String> newKeys = new HashSet<>(after);
        newKeys.removeAll(before);
        assertEquals(1, newKeys.size());
        assertEquals(newKey, newKeys.iterator().next());
        assertTrue(testStorage.rawExists(newKey), "补偿不得删除已提交当前 Key");
        assertTrue(testStorage.rawExists(oldKey));
        assertTrue(trackingCompensation.calls.get() > compensationCalls,
                "原生回调应进入独立补偿入口");
        assertEquals(newKey, trackingCompensation.lastKey);

        testStorage.setTimestamp(oldKey, Instant.now().minusSeconds(120));
        cleanupServiceAt(Instant.now(), 60_000, 10, 10).runOnce();
        assertFalse(testStorage.rawExists(oldKey));
        assertTrue(testStorage.rawExists(newKey));
    }

    @Test
    @DisplayName("真实锁超时跳过对象，释放锁后下一轮可删")
    void cleanupLockTimeoutPreservesObject() throws Exception {
        avatars.uploadOwn(actor, pngFile(64, 64));
        TestOssStorage testStorage = (TestOssStorage) storage;
        String orphan = AvatarObjectKeys.newKey("dev", userId);
        testStorage.put(orphan, AvatarTestImages.png(32, 32), 1, "image/png");
        testStorage.setTimestamp(orphan, Instant.now().minusSeconds(120));
        CountDownLatch releaseUpload = new CountDownLatch(1);
        CountDownLatch uploadPutEntered = new CountDownLatch(1);
        testStorage.blockPut = releaseUpload;
        testStorage.putStarted = uploadPutEntered;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<UserDtos.AvatarUpload> upload = pool.submit(
                    () -> avatars.uploadOwn(actor, pngFile(96, 96)));
            assertTrue(uploadPutEntered.await(10, TimeUnit.SECONDS));
            AvatarCleanupService service = cleanupServiceAt(Instant.now(), 60_000, 10, 10);
            Future<Integer> cleanup = pool.submit(() -> {
                faultDataSource.configureLockWaitTimeoutForCurrentThread.set(true);
                try {
                    return service.runOnce();
                } finally {
                    faultDataSource.configureLockWaitTimeoutForCurrentThread.remove();
                }
            });
            assertTrue(cleanup.get(20, TimeUnit.SECONDS) >= 0);
            assertTrue(faultDataSource.lockWaitTimeoutsObserved.get() >= 1,
                    "cleanup transaction must observe MySQL error 1205");
            assertTrue(faultDataSource.lockWaitTimeoutsRestored.get() >= 1,
                    "cleanup session timeout must be restored before connection close");
            assertTrue(testStorage.rawExists(orphan), "锁超时不得删除对象");
            releaseUpload.countDown();
            assertNotNull(upload.get(20, TimeUnit.SECONDS));
        } finally {
            releaseUpload.countDown();
            testStorage.blockPut = null;
            pool.shutdownNow();
        }
        String current = jdbc.queryForObject(
                "select avatar_object_key from app_user where user_id=?",
                String.class, userId);
        assertTrue(cleanupServiceAt(Instant.now(), 60_000, 10, 10).runOnce() >= 0);
        assertFalse(testStorage.rawExists(orphan));
        assertTrue(testStorage.rawExists(current));
    }

    @Test
    @DisplayName("候选持锁后查库故障跳过，恢复后下一轮删除")
    void cleanupQueryFailurePreservesObject() throws Exception {
        TestOssStorage testStorage = (TestOssStorage) storage;
        String orphan = AvatarObjectKeys.newKey("dev", userId);
        testStorage.put(orphan, AvatarTestImages.png(32, 32), 1, "image/png");
        testStorage.setTimestamp(orphan, Instant.now().minusSeconds(120));

        UserRepository failingUsers = mock(UserRepository.class);
        when(failingUsers.findById(anyLong())).thenThrow(new IllegalStateException("forced query failure"));
        AvatarObjectCleanup failingCleanup = new AvatarObjectCleanup(
                failingUsers, provider(storage), lifecycleLock, "dev");
        AvatarCleanupService failingService = new AvatarCleanupService(
                provider(storage), provider(ossProperties), failingCleanup,
                transactionManager, Clock.fixed(Instant.now(), java.time.ZoneOffset.UTC),
                60_000, 10, 10);
        assertEquals(0, failingService.runOnce());
        assertTrue(testStorage.rawExists(orphan), "查库失败不得删除对象");

        assertTrue(cleanupServiceAt(Instant.now(), 60_000, 10, 10).runOnce() >= 0);
        assertFalse(testStorage.rawExists(orphan));
    }

    private MockMultipartFile pngFile(int width, int height) {
        return new MockMultipartFile("file", "avatar.png", "image/png",
                AvatarTestImages.png(width, height));
    }
}
