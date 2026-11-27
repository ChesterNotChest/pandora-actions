package com.pandora.server.tests.TaskUserTest;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.FlywayException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V25 → V26 真实 MySQL 升级：先核查孤立关系，再为 {@code task_user} 的
 * {@code task_id}、{@code user_id} 补齐两端物理外键。
 *
 * <p>覆盖三类结果：
 * <ul>
 *   <li>合法旧关系（含失效行）在迁移后原样保留，两端外键为 RESTRICT；</li>
 *   <li>任务端或用户端存在孤立关系时，迁移以明确约束名失败，不删除、不改写存量行；</li>
 *   <li>迁移完成后，非法引用与硬删除被数据库拒绝，不自动级联。</li>
 * </ul>
 *
 * <p>沿用既有迁移测试的一次性 schema {@code pandora_test_case_migration}；
 * 只连接本机隔离 MySQL，Maven 测试不得并行执行，结束时删除 schema。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskUserForeignKeyMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final String TASK_FK = "fk_task_user_task";
    private static final String USER_FK = "fk_task_user_user";
    private static final String TASK_ORPHAN_CHECK = "ck_task_user_orphan_task";
    private static final String USER_ORPHAN_CHECK = "ck_task_user_orphan_user";
    private static final String FOREIGN_KEY_MIGRATION = "26";

    private static final long USER_ID = 810000001L;
    private static final long OTHER_USER_ID = 810000002L;
    private static final long TASK_ID = 810000011L;
    private static final long OTHER_TASK_ID = 810000012L;

    @Test
    @DisplayName("真实 MySQL：V25→V26 保留合法旧关系、补齐两端 RESTRICT 外键并阻止非法写入/硬删")
    void preservesValidRowsAndAddsRestrictForeignKeys() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrate(config, "25");

            try (Connection connection = connect(config)) {
                assertEquals(0, foreignKeyCount(connection), "V25 的 task_user 尚无物理外键");
                insertUser(connection, USER_ID, "fk_user_a");
                insertUser(connection, OTHER_USER_ID, "fk_user_b");
                insertTask(connection, TASK_ID, USER_ID, "FK task A");
                insertTask(connection, OTHER_TASK_ID, USER_ID, "FK task B");
                insertRelation(connection, TASK_ID, USER_ID, 1, false);
                insertRelation(connection, OTHER_TASK_ID, USER_ID, null, true);
            }

            migrate(config, "26");

            try (Connection connection = connect(config)) {
                assertHistory(connection, FOREIGN_KEY_MIGRATION, 1);
                assertEquals(2, foreignKeyCount(connection));
                assertForeignKey(connection, TASK_FK, "task", "id", "RESTRICT", "RESTRICT");
                assertForeignKey(connection, USER_FK, "app_user", "user_id", "RESTRICT", "RESTRICT");

                // 旧行不因加约束被清理：有效行与失效行都保留原值。
                assertEquals(2, queryInt(connection, "select count(*) from task_user"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from task_user "
                                + "where task_id = ? and user_id = ? and display_order = 1 and disabled = 0",
                        TASK_ID, USER_ID));
                assertEquals(1, queryInt(connection,
                        "select count(*) from task_user "
                                + "where task_id = ? and user_id = ? and display_order is null and disabled = 1",
                        OTHER_TASK_ID, USER_ID));

                // 两端均存在的合法关系仍可写入。
                insertRelation(connection, OTHER_TASK_ID, OTHER_USER_ID, null, false);

                // 任一端参考不存在的记录都被外键拒绝。
                assertForeignKeyViolation(connection, TASK_FK,
                        "insert into task_user(task_id, user_id) values (900000001, ?)", OTHER_USER_ID);
                assertForeignKeyViolation(connection, USER_FK,
                        "insert into task_user(task_id, user_id) values (?, 900000001)", TASK_ID);

                // 硬删被引用的任务或用户被 RESTRICT 拒绝，不级联删除关系。
                assertForeignKeyViolation(connection, TASK_FK,
                        "delete from task where id = ?", TASK_ID);
                assertForeignKeyViolation(connection, USER_FK,
                        "delete from app_user where user_id = ?", USER_ID);

                assertEquals(1, queryInt(connection, "select count(*) from task where id = ?", TASK_ID));
                assertEquals(1, queryInt(connection, "select count(*) from app_user where user_id = ?", USER_ID));
                assertEquals(3, queryInt(connection, "select count(*) from task_user"));
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("真实 MySQL：任务端孤立关系使 V26 明确失败，保留数据且不落外键")
    void orphanTaskReferenceBlocksMigrationWithoutDeletingData() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrate(config, "25");
            try (Connection connection = connect(config)) {
                insertUser(connection, USER_ID, "fk_orphan_task_user");
                insertRelation(connection, 910000001L, USER_ID, null, false);
            }

            FlywayException failure = assertThrows(FlywayException.class, () -> migrate(config, "26"));
            assertTrue(failureMessages(failure).contains(TASK_ORPHAN_CHECK),
                    "迁移须以任务端孤立检查约束名明确失败：" + failureMessages(failure));

            try (Connection connection = connect(config)) {
                assertHistory(connection, FOREIGN_KEY_MIGRATION, 0);
                assertEquals(0, foreignKeyCount(connection));
                assertEquals(1, queryInt(connection,
                        "select count(*) from task_user where task_id = ? and user_id = ?",
                        910000001L, USER_ID), "孤立关系必须原样保留，禁止自动清理");
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("真实 MySQL：用户端孤立关系使 V26 明确失败，保留数据且不落外键")
    void orphanUserReferenceBlocksMigrationWithoutDeletingData() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrate(config, "25");
            try (Connection connection = connect(config)) {
                insertUser(connection, USER_ID, "fk_orphan_user_creator");
                insertTask(connection, TASK_ID, USER_ID, "FK orphan user task");
                insertRelation(connection, TASK_ID, 920000001L, null, false);
            }

            FlywayException failure = assertThrows(FlywayException.class, () -> migrate(config, "26"));
            assertTrue(failureMessages(failure).contains(USER_ORPHAN_CHECK),
                    "迁移须以用户端孤立检查约束名明确失败：" + failureMessages(failure));

            try (Connection connection = connect(config)) {
                assertHistory(connection, FOREIGN_KEY_MIGRATION, 0);
                assertEquals(0, foreignKeyCount(connection));
                assertEquals(1, queryInt(connection,
                        "select count(*) from task_user where task_id = ? and user_id = ?",
                        TASK_ID, 920000001L), "孤立关系必须原样保留，禁止自动清理");
            }
        } finally {
            dropSchema(config);
        }
    }

    private static void migrate(Config config, String target) {
        var flyway = Flyway.configure()
                .dataSource(schemaUrl(config), config.user, config.password)
                .locations("classpath:db/migration")
                .defaultSchema(SCHEMA)
                .schemas(SCHEMA)
                .createSchemas(false);
        if (target != null) {
            flyway.target(target);
        }
        flyway.load().migrate();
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
            // 清理失败不覆盖原始断言；schema 只存在于本测试数据库。
        }
    }

    private static void insertUser(Connection connection, long userId, String username)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into app_user(user_id, username, password_hash, real_name, position_name) "
                        + "values (?, ?, 'fixture', '外键样本', '员工')")) {
            statement.setLong(1, userId);
            statement.setString(2, username);
            statement.executeUpdate();
        }
    }

    private static void insertTask(Connection connection, long taskId, long creatorId, String name)
            throws SQLException {
        Timestamp start = Timestamp.valueOf(LocalDateTime.of(2026, 12, 1, 9, 0));
        Timestamp end = Timestamp.valueOf(LocalDateTime.of(2026, 12, 5, 18, 0));
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into task(id, name, detail, creator_id, start_time, end_time, status, created_time) "
                        + "values (?, ?, null, ?, ?, ?, 'IN_PROGRESS', ?)")) {
            statement.setLong(1, taskId);
            statement.setString(2, name);
            statement.setLong(3, creatorId);
            statement.setTimestamp(4, start);
            statement.setTimestamp(5, end);
            statement.setTimestamp(6, start);
            statement.executeUpdate();
        }
    }

    private static void insertRelation(Connection connection, long taskId, long userId,
                                       Integer displayOrder, boolean disabled) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into task_user(task_id, user_id, display_order, disabled) values (?, ?, ?, ?)")) {
            statement.setLong(1, taskId);
            statement.setLong(2, userId);
            if (displayOrder == null) {
                statement.setNull(3, java.sql.Types.INTEGER);
            } else {
                statement.setInt(3, displayOrder);
            }
            statement.setBoolean(4, disabled);
            statement.executeUpdate();
        }
    }

    private static void assertForeignKeyViolation(Connection connection, String constraint,
                                                  String sql, Object... args) {
        SQLException failure = assertThrows(SQLException.class, () -> update(connection, sql, args));
        assertTrue(failure.getMessage().contains(constraint),
                "拒绝信息须指向 " + constraint + "：" + failure.getMessage());
    }

    private static int foreignKeyCount(Connection connection) throws SQLException {
        return queryInt(connection,
                "select count(*) from information_schema.REFERENTIAL_CONSTRAINTS "
                        + "where CONSTRAINT_SCHEMA = ? and TABLE_NAME = 'task_user'", SCHEMA);
    }

    private static void assertForeignKey(Connection connection, String constraint,
                                         String referencedTable, String referencedColumn,
                                         String deleteRule, String updateRule) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "select kcu.REFERENCED_TABLE_NAME, kcu.REFERENCED_COLUMN_NAME, "
                        + "rc.DELETE_RULE, rc.UPDATE_RULE "
                        + "from information_schema.KEY_COLUMN_USAGE kcu "
                        + "join information_schema.REFERENTIAL_CONSTRAINTS rc "
                        + "  on rc.CONSTRAINT_SCHEMA = kcu.CONSTRAINT_SCHEMA "
                        + " and rc.CONSTRAINT_NAME = kcu.CONSTRAINT_NAME "
                        + " and rc.TABLE_NAME = kcu.TABLE_NAME "
                        + "where kcu.CONSTRAINT_SCHEMA = ? and kcu.CONSTRAINT_NAME = ? "
                        + "and kcu.TABLE_NAME = 'task_user'")) {
            statement.setString(1, SCHEMA);
            statement.setString(2, constraint);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next(), "缺少外键 " + constraint);
                assertEquals(referencedTable, result.getString("REFERENCED_TABLE_NAME"),
                        constraint + " 引用表");
                assertEquals(referencedColumn, result.getString("REFERENCED_COLUMN_NAME"),
                        constraint + " 引用列");
                assertEquals(deleteRule, result.getString("DELETE_RULE"), constraint + " 删除行为");
                assertEquals(updateRule, result.getString("UPDATE_RULE"), constraint + " 更新行为");
            }
        }
    }

    private static void assertHistory(Connection connection, String version, int expected)
            throws SQLException {
        assertEquals(expected, queryInt(connection,
                "select count(*) from flyway_schema_history where version = ? and success = 1",
                version));
    }

    private static int update(Connection connection, String sql, Object... args) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            return statement.executeUpdate();
        }
    }

    private static int queryInt(Connection connection, String sql, Object... args) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getInt(1);
            }
        }
    }

    private static void bind(PreparedStatement statement, Object[] args) throws SQLException {
        for (int i = 0; i < args.length; i++) {
            statement.setObject(i + 1, args[i]);
        }
    }

    private static String failureMessages(Throwable failure) {
        List<String> messages = new ArrayList<>();
        for (Throwable cause = failure; cause != null; cause = cause.getCause()) {
            if (cause.getMessage() != null) {
                messages.add(cause.getMessage());
            }
        }
        return String.join("\n", messages);
    }

    private static Connection connect(Config config) throws SQLException {
        return connect(config, SCHEMA);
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
