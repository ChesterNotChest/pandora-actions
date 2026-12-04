package com.pandora.server.tests.UserTest;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.UserModule.AdminSetupService;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.shared.BusinessException;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class SingleAdminMigrationMysqlTest {
    private static final String SETUP_CODE = "yuyebuhuiting_012";
    private static final String PASSWORD = "chosen-fixture-password";

    @Test
    void registrationReplacesLegacyAdministrators() throws Exception {
        withFixture(true, fixture -> {
            assertEquals(2, fixture.administrators());
            fixture.jdbc.update("""
                    INSERT INTO app_user(username, password_hash, real_name, position_name)
                    VALUES ('bootstrap', 'old-hash', '旧管理员', '管理员')
                    """);
            fixture.register("new-admin", SETUP_CODE);
            assertFalse(fixture.service.pending());
            assertEquals(1, fixture.administrators());
            assertEquals("new-admin", fixture.jdbc.queryForObject(
                    "SELECT username FROM app_user WHERE position_name='管理员'", String.class));
            assertEquals(3, fixture.jdbc.queryForObject(
                    "SELECT COUNT(*) FROM app_user WHERE position_name='员工' AND legacy_admin=FALSE", Integer.class));
            assertEquals(2, fixture.jdbc.queryForObject(
                    "SELECT COUNT(*) FROM auth_session WHERE revoked=TRUE", Integer.class));
            assertEquals(1, fixture.jdbc.queryForObject(
                    "SELECT COUNT(*) FROM business_audit_log WHERE actor_user_id=2", Integer.class));
            assertEquals("13800138000", fixture.jdbc.queryForObject(
                    "SELECT phone FROM app_user WHERE username='new-admin'", String.class));
            String hash = fixture.jdbc.queryForObject(
                    "SELECT password_hash FROM app_user WHERE username='new-admin'", String.class);
            assertNotEquals(PASSWORD, hash);
            assertTrue(UserRepository.PASSWORD_ENCODER.matches(PASSWORD, hash));
        });
    }

    @Test
    void failedRegistrationKeepsLegacyState() throws Exception {
        withFixture(true, fixture -> {
            var existing = assertThrows(BusinessException.class, () -> fixture.register("one", "wrong"));
            var missing = assertThrows(BusinessException.class, () -> fixture.register("new-admin", null));
            assertEquals(403, existing.status());
            assertEquals(existing.getMessage(), missing.getMessage());
            assertEquals(409, assertThrows(BusinessException.class,
                    () -> fixture.register("one", SETUP_CODE)).status());
            fixture.jdbc.execute("""
                    CREATE TRIGGER fail_setup_completion BEFORE UPDATE ON admin_setup FOR EACH ROW
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='fixture transaction failure'
                    """);
            assertThrows(DataAccessException.class, () -> fixture.register("new-admin", SETUP_CODE));
            assertEquals(2, fixture.administrators());
            assertEquals(0, fixture.userCount("new-admin"));
            assertEquals(2, fixture.jdbc.queryForObject(
                    "SELECT COUNT(*) FROM auth_session WHERE revoked=FALSE", Integer.class));
            assertEquals(1, fixture.jdbc.queryForObject(
                    "SELECT COUNT(*) FROM business_audit_log WHERE actor_user_id=2", Integer.class));
            assertTrue(fixture.service.pending());
        });
    }

    @Test
    void onlyOneConcurrentRegistrationSucceeds() throws Exception {
        withFixture(true, fixture -> {
            var workers = Executors.newFixedThreadPool(2);
            try {
                var outcomes = workers.invokeAll(java.util.List.of(
                        (Callable<Integer>) () -> fixture.attempt("alpha"),
                        (Callable<Integer>) () -> fixture.attempt("beta")));
                int alpha = outcomes.get(0).get();
                int beta = outcomes.get(1).get();
                assertEquals(java.util.Set.of(200, 409), java.util.Set.of(alpha, beta));
                assertEquals(0, fixture.userCount(alpha == 409 ? "alpha" : "beta"));
                assertEquals(409, fixture.attempt("replay"));
                assertEquals(0, fixture.userCount("replay"));
                assertEquals(1, fixture.administrators());
                assertFalse(fixture.service.pending());
            } finally {
                workers.shutdownNow();
            }
        });
    }

    @Test
    void rejectsSecondAdministrator() throws Exception {
        withFixture(true, fixture -> {
            fixture.register("new-admin", SETUP_CODE);
            assertThrows(DataAccessException.class, () -> fixture.jdbc.update(
                    "UPDATE app_user SET position_name='管理员' WHERE username='one'"));
            assertThrows(DataAccessException.class, () -> fixture.jdbc.update("""
                    INSERT INTO app_user(username,password_hash,real_name,position_name)
                    VALUES ('other','hash','其他管理员','管理员')
                    """));
            assertThrows(DataAccessException.class, () -> fixture.jdbc.update("""
                    UPDATE app_user SET position_name='管理员', legacy_admin=TRUE WHERE username='one'
                    """));
            assertThrows(DataAccessException.class, () -> fixture.jdbc.update("""
                    INSERT INTO app_user(username,password_hash,real_name,position_name,legacy_admin)
                    VALUES ('other','hash','其他管理员','管理员',TRUE)
                    """));
            assertEquals(1, fixture.administrators());
        });
    }

    @Test
    void registersOnEmptyDatabase() throws Exception {
        withFixture(false, fixture -> {
            assertTrue(fixture.service.pending());
            assertEquals(0, fixture.administrators());
            fixture.register("first-admin", SETUP_CODE);
            assertFalse(fixture.service.pending());
            assertEquals(1, fixture.administrators());
            assertTrue(UserRepository.PASSWORD_ENCODER.matches(PASSWORD, fixture.jdbc.queryForObject(
                    "SELECT password_hash FROM app_user WHERE username='first-admin'", String.class)));
        });
    }

    private static void withFixture(boolean seedLegacy, FixtureTest test) throws Exception {
        String name = "pandora_test_single_admin_" + UUID.randomUUID().toString().replace("-", "");
        String root = "jdbc:mysql://" + env("DB_HOST", "127.0.0.1") + ":" + env("DB_PORT", "3306") + "/";
        String options = "?characterEncoding=UTF-8&allowPublicKeyRetrieval=true";
        String user = env("DB_USER", "root");
        String password = env("DB_PASSWORD", "");
        JdbcTemplate admin = new JdbcTemplate(new DriverManagerDataSource(root + options, user, password));
        admin.execute("CREATE DATABASE " + name + " CHARACTER SET utf8mb4");
        try {
            var source = new DriverManagerDataSource(root + name + options, user, password);
            JdbcTemplate jdbc = new JdbcTemplate(source);
            jdbc.execute("""
                    CREATE TABLE app_user (user_id BIGINT AUTO_INCREMENT PRIMARY KEY, username VARCHAR(64) UNIQUE,
                      password_hash VARCHAR(100), real_name VARCHAR(64), email VARCHAR(128), phone VARCHAR(32),
                      position_name ENUM('管理员','创始人','部门老总','团队长','员工') NOT NULL,
                      status ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED')
                    """);
            jdbc.execute("CREATE TABLE auth_session (user_id BIGINT, revoked BOOLEAN)");
            jdbc.execute("CREATE TABLE business_audit_log (actor_user_id BIGINT)");
            if (seedLegacy) {
                jdbc.execute("""
                        INSERT INTO app_user (username,password_hash,real_name,position_name,status) VALUES
                        ('one','previous-one','旧管理员甲','管理员','ENABLED'),
                        ('two','previous-two','旧管理员乙','管理员','DISABLED')
                        """);
                jdbc.execute("INSERT INTO auth_session VALUES (1,FALSE),(2,FALSE)");
                jdbc.execute("INSERT INTO business_audit_log VALUES (2)");
            }
            Flyway.configure().dataSource(source).baselineVersion("61").baselineOnMigrate(true)
                    .target("62").load().migrate();

            var users = mock(UserRepository.class);
            when(users.existsByUsername(anyString())).thenAnswer(call -> {
                String username = call.getArgument(0);
                return jdbc.queryForObject("SELECT COUNT(*) FROM app_user WHERE username = ?",
                        Integer.class, username) > 0;
            });
            when(users.saveWithPassword(any(), anyString())).thenAnswer(call -> {
                com.pandora.server.schema.User account = call.getArgument(0);
                jdbc.update("""
                        INSERT INTO app_user(username,password_hash,real_name,position_name,email,phone)
                        VALUES (?,?,?,'管理员',?,?)
                        """, account.getUsername(), UserRepository.PASSWORD_ENCODER.encode(call.getArgument(1)),
                        account.getRealName(), account.getEmail(), account.getPhone());
                return account;
            });
            var service = new AdminSetupService(jdbc, users, new LoginAttemptGuard(
                    Clock.systemUTC(), 5, 20, 900, 900, 3600));
            test.run(new Fixture(jdbc, service, new TransactionTemplate(new DataSourceTransactionManager(source))));
        } finally {
            admin.execute("DROP DATABASE " + name);
        }
    }

    private record Fixture(JdbcTemplate jdbc, AdminSetupService service, TransactionTemplate transaction) {
        void register(String username, String setupCode) {
            transaction.executeWithoutResult(status -> service.register(new AdminSetupService.Registration(
                    username, "新管理员", PASSWORD, "setup@example.test", "13800138000", setupCode), "fixture"));
        }

        int attempt(String username) {
            try {
                register(username, SETUP_CODE);
                return 200;
            } catch (BusinessException denied) {
                return denied.status();
            }
        }

        int administrators() {
            return jdbc.queryForObject("SELECT COUNT(*) FROM app_user WHERE position_name='管理员'", Integer.class);
        }

        int userCount(String username) {
            return jdbc.queryForObject("SELECT COUNT(*) FROM app_user WHERE username=?", Integer.class, username);
        }
    }

    private static String env(String name, String fallback) {
        return System.getenv().getOrDefault(name, fallback);
    }

    @FunctionalInterface
    private interface FixtureTest {
        void run(Fixture fixture) throws Exception;
    }
}
