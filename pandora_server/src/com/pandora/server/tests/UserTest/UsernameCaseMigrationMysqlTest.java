package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.SQLIntegrityConstraintViolationException;
import java.sql.Statement;
import java.util.Locale;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V19 -> V22 的真实 MySQL 升级路径。
 *
 * <p>先用 Flyway 只迁到 V19，写入混合大小写登录名，再迁到 V22；确认原值不被
 * 改写、只有 username 列变为 utf8mb4_bin、唯一索引区分大小写。使用同一
 * 一次性容器内的独立 schema {@code pandora_test_case_migration}，结束即删除。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class UsernameCaseMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final long MIXED_ID = 700000001L;
    private static final long LOWER_ID = 700000002L;
    private static final long DUPLICATE_ID = 700000003L;

    @Test
    @DisplayName("真实 MySQL：V19->V22 保留混合大小写登录名，仅 username 列变为 utf8mb4_bin")
    void upgradeFromV19PreservesExistingUsernames() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrate(config, "19");

            String mixed = "MiXeD_User_" + UUID.randomUUID().toString().replace("-", "");
            String lower = mixed.toLowerCase(Locale.ROOT);
            try (Connection connection = connect(config, SCHEMA)) {
                insertUser(connection, MIXED_ID, mixed);
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version = '19' and success = 1"));
            }

            migrate(config, "22");

            try (Connection connection = connect(config, SCHEMA)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version = '22' and success = 1"));
                assertEquals("utf8mb4_bin", queryString(connection,
                        "select COLLATION_NAME from information_schema.COLUMNS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'app_user' "
                                + "and COLUMN_NAME = 'username'", SCHEMA));
                assertEquals("utf8mb4_unicode_ci", queryString(connection,
                        "select TABLE_COLLATION from information_schema.TABLES "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'app_user'", SCHEMA));
                assertEquals(0, queryInt(connection,
                        "select NON_UNIQUE from information_schema.STATISTICS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'app_user' "
                                + "and INDEX_NAME = 'uk_user_username' and SEQ_IN_INDEX = 1", SCHEMA));
                assertEquals(mixed, queryString(connection,
                        "select username from app_user where user_id = ?", MIXED_ID));

                insertUser(connection, LOWER_ID, lower);
                assertEquals(2, queryInt(connection,
                        "select count(*) from app_user where lower(username) = lower(?)", mixed));

                SQLIntegrityConstraintViolationException duplicate = assertThrows(
                        SQLIntegrityConstraintViolationException.class,
                        () -> insertUser(connection, DUPLICATE_ID, mixed));
                assertTrue(duplicate.getMessage().contains("uk_user_username"));
                assertEquals(2, queryInt(connection,
                        "select count(*) from app_user where lower(username) = lower(?)", mixed));
            }
        } finally {
            dropSchema(config);
        }
    }

    private static void recreateSchema(Config config) throws SQLException {
        try (Connection connection = connect(config, null);
             Statement statement = connection.createStatement()) {
            statement.execute("DROP DATABASE IF EXISTS `" + SCHEMA + "`");
            statement.execute("CREATE DATABASE `" + SCHEMA + "` "
                    + "CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
        }
    }

    private static void dropSchema(Config config) {
        try (Connection connection = connect(config, null);
             Statement statement = connection.createStatement()) {
            statement.execute("DROP DATABASE IF EXISTS `" + SCHEMA + "`");
        } catch (SQLException ignored) {
            // 清理失败不覆盖原始断言；临时 schema 只在本容器内。
        }
    }

    private static void migrate(Config config, String target) {
        Flyway.configure()
                .dataSource(schemaUrl(config), config.user, config.password)
                .locations("classpath:db/migration")
                .defaultSchema(SCHEMA)
                .schemas(SCHEMA)
                .createSchemas(false)
                .target(target)
                .load()
                .migrate();
    }

    private static void insertUser(Connection connection, long id, String username)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into app_user(user_id, username, password_hash, real_name, position_name) "
                        + "values (?, ?, 'placeholder', '迁移保留', '员工')")) {
            statement.setLong(1, id);
            statement.setString(2, username);
            statement.executeUpdate();
        }
    }

    private static int queryInt(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getInt(1);
            }
        }
    }

    private static String queryString(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getString(1);
            }
        }
    }

    private static void bind(PreparedStatement statement, Object[] args) throws SQLException {
        for (int i = 0; i < args.length; i++) {
            statement.setObject(i + 1, args[i]);
        }
    }

    private static Connection connect(Config config, String schema) throws SQLException {
        String database = schema == null ? "" : schema;
        return DriverManager.getConnection(
                "jdbc:mysql://" + config.host + ":" + config.port + "/" + database
                        + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                        + "&sslMode=DISABLED&allowPublicKeyRetrieval=true",
                config.user, config.password);
    }

    private static String schemaUrl(Config config) {
        return "jdbc:mysql://" + config.host + ":" + config.port + "/" + SCHEMA
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
    }

    private record Config(String host, String port, String user, String password) {

        static Config require() {
            String host = required("DB_HOST");
            String port = required("DB_PORT");
            String testDatabase = required("TEST_DB_NAME");
            String user = required("DB_USER");
            String password = System.getenv().getOrDefault("DB_PASSWORD", "");

            if (!testDatabase.startsWith("pandora_test")) {
                throw new IllegalStateException("TEST_DB_NAME must be an isolated pandora_test database");
            }
            int portNumber = Integer.parseInt(port);
            if (portNumber < 1 || portNumber > 65535) {
                throw new IllegalStateException("DB_PORT is not a valid TCP port: " + port);
            }
            return new Config(host, port, user, password);
        }

        private static String required(String name) {
            String value = System.getenv(name);
            if (value == null || value.isBlank()) {
                throw new IllegalStateException(name + " must be set explicitly for the isolated MySQL test");
            }
            return value;
        }
    }
}
