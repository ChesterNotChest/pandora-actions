package com.pandora.server.tests.UserTest;

import com.pandora.server.SingleAdminPasswordResetCli;
import com.pandora.server.repositories.UserRepository.UserRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class SingleAdminMigrationMysqlTest {
    @Test
    void keepsLatestSuccessfulBusinessActor() throws Exception {
        withFixture(connection -> {
            seedUsers(connection);
            execute(connection, """
                    INSERT INTO business_audit_log VALUES
                    (1, '2026-01-01', TRUE, 'TASK_CREATE'),
                    (2, '2026-01-02', TRUE, 'TASK_CREATE'),
                    (3, '2026-01-02', TRUE, 'TASK_CREATE'),
                    (1, '2026-01-04', FALSE, 'TASK_CREATE'),
                    (1, '2026-01-05', TRUE, 'OWN_PASSWORD_CHANGE'),
                    (1, '2026-01-06', TRUE, 'USER_PASSWORD_RESET')
                    """);
            migrate(connection);
            assertEquals("2", scalar(connection, "SELECT user_id FROM app_user WHERE singleton_admin = 1"));
            assertEquals("old-2", scalar(connection, "SELECT password_hash FROM app_user WHERE user_id = 2"));
            assertEquals("2", scalar(connection, "SELECT COUNT(*) FROM app_user WHERE position_name = '员工'"));
            assertEquals("6", scalar(connection, "SELECT COUNT(*) FROM business_audit_log"));
            assertEquals("0", scalar(connection, "SELECT COUNT(*) FROM admin_bootstrap_password_reset"));
        });
    }

    @Test
    void keepsLowestIdAndConsumesResetOnce() throws Exception {
        withFixture(connection -> {
            seedUsers(connection);
            execute(connection, "INSERT INTO auth_session VALUES (1, FALSE), (2, FALSE)");
            migrate(connection);
            assertEquals("1", scalar(connection,
                    "SELECT user_id FROM admin_bootstrap_password_reset WHERE consumed_at IS NULL"));
            var reset = SingleAdminPasswordResetCli.class.getDeclaredMethod("reset", Connection.class, String.class);
            reset.setAccessible(true);
            String hash = UserRepository.PASSWORD_ENCODER.encode("temporary-fixture-secret");
            try (Connection operation = DriverManager.getConnection(connection.getMetaData().getURL(),
                    env("DB_USER", "root"), env("DB_PASSWORD", ""))) {
                assertEquals("one", reset.invoke(null, operation, hash));
                assertNull(reset.invoke(null, operation, UserRepository.PASSWORD_ENCODER.encode("ignored-retry-secret")));
            }
            assertEquals(hash, scalar(connection, "SELECT password_hash FROM app_user WHERE user_id = 1"));
            assertEquals("1", scalar(connection, "SELECT revoked + 0 FROM auth_session WHERE user_id = 1"));
            assertEquals("0", scalar(connection, "SELECT revoked + 0 FROM auth_session WHERE user_id = 2"));
            assertEquals("0", scalar(connection,
                    "SELECT COUNT(*) FROM admin_bootstrap_password_reset WHERE consumed_at IS NULL"));
        });
    }

    @Test
    @org.junit.jupiter.api.DisplayName("第二名管理员写入被拒")
    void rejectsSecondAdministrator() throws Exception {
        withFixture(connection -> {
            seedUsers(connection);
            migrate(connection);
            assertThrows(SQLException.class, () -> execute(connection,
                    "INSERT INTO app_user(user_id, username, password_hash, position_name) VALUES(4, 'four', 'old-4', '管理员')"));
            assertThrows(SQLException.class, () -> execute(connection,
                    "UPDATE app_user SET position_name = '管理员' WHERE user_id = 3"));
            assertEquals("1", scalar(connection, "SELECT COUNT(*) FROM app_user WHERE singleton_admin = 1"));
        });
    }

    private static void seedUsers(Connection connection) throws SQLException {
        execute(connection, """
                INSERT INTO app_user VALUES
                (1, 'one', 'old-1', '管理员'), (2, 'two', 'old-2', '管理员'),
                (3, 'three', 'old-3', '管理员')
                """);
    }

    private static void migrate(Connection connection) throws Exception {
        try (var resource = SingleAdminMigrationMysqlTest.class.getResourceAsStream(
                "/db/migration/V62__single_admin_account.sql")) {
            assertNotNull(resource);
            for (String sql : new String(resource.readAllBytes(), java.nio.charset.StandardCharsets.UTF_8).split(";")) {
                if (!sql.isBlank()) execute(connection, sql);
            }
        }
    }

    private static void withFixture(FixtureTest test) throws Exception {
        String name = "pandora_test_single_admin_" + UUID.randomUUID().toString().replace("-", "");
        String root = "jdbc:mysql://" + env("DB_HOST", "127.0.0.1") + ":" + env("DB_PORT", "3306") + "/";
        String options = "?characterEncoding=UTF-8&allowPublicKeyRetrieval=true";
        String user = env("DB_USER", "root");
        String password = env("DB_PASSWORD", "");
        try (var admin = DriverManager.getConnection(root + options, user, password)) {
            execute(admin, "CREATE DATABASE " + name + " CHARACTER SET utf8mb4");
            try (var isolated = DriverManager.getConnection(root + name + options, user, password)) {
                execute(isolated, """
                        CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, username VARCHAR(64),
                          password_hash VARCHAR(100),
                          position_name ENUM('管理员','创始人','部门老总','团队长','员工') NOT NULL)
                        """);
                execute(isolated, """
                        CREATE TABLE business_audit_log (actor_user_id BIGINT, occurred_at DATETIME(3),
                          success BOOLEAN, action_code VARCHAR(64))
                        """);
                execute(isolated, "CREATE TABLE auth_session (user_id BIGINT, revoked BOOLEAN)");
                test.run(isolated);
            } finally {
                execute(admin, "DROP DATABASE " + name);
            }
        }
    }

    private static void execute(Connection connection, String sql) throws SQLException {
        try (var statement = connection.createStatement()) {
            statement.execute(sql);
        }
    }

    private static String scalar(Connection connection, String sql) throws SQLException {
        try (var statement = connection.createStatement(); var result = statement.executeQuery(sql)) {
            assertTrue(result.next());
            return result.getString(1);
        }
    }

    private static String env(String name, String fallback) {
        return System.getenv().getOrDefault(name, fallback);
    }

    @FunctionalInterface
    private interface FixtureTest {
        void run(Connection connection) throws Exception;
    }
}
