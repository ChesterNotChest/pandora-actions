package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.junit.jupiter.api.io.TempDir;

import java.net.URISyntaxException;
import java.net.URL;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.SQLIntegrityConstraintViolationException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Locale;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * dev V22 数据库升级到 feat-task V23/V24 的真实 MySQL 回归。
 *
 * <p>先只复制当前迁移中 {@code <= V22} 的脚本（即 origin/dev 已发布集合）到临时目录，
 * 用文件系统 location 迁到 V22；写入旧数据后再用完整 classpath location 迁到 V24。
 * 这同时验证三件事：
 * <ul>
 *   <li>V23/V24 在已应用 V22 的库上按顺序成功，不被 Flyway 忽略；</li>
 *   <li>V22 已建立的 username 大小写约束与旧数据不被重置；</li>
 *   <li>V23 的 {@code ai_report_attempt} 与 V24 的历史 {@code task_home}
 *       / {@code task_home_slot} 表可实际读写。</li>
 * </ul>
 *
 * <p>只使用一次性 schema {@code pandora_test_case_migration}；环境门控与既有 MySQL
 * 测试一致。该 schema 名称固定，因此 Maven 测试不得并行执行；本测试不连接业务库，
 * 结束后在 finally 中删除 schema。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class FeatTaskMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();

    private static final long MIXED_USER_ID = 700000001L;
    private static final long LOWER_USER_ID = 700000002L;
    private static final long DUPLICATE_USER_ID = 700000003L;
    private static final long AI_REPORT_ID = 700000011L;
    private static final long TASK_ID = 700000021L;

    private static final Pattern MIGRATION_FILE = Pattern.compile("V(\\d+)__.+\\.sql");

    @Test
    @DisplayName("真实 MySQL：dev V22 升级到 V23/V24，保留旧数据与 username 大小写约束")
    void upgradeFromV22AppliesAttemptAndLegacyTaskHome(@TempDir Path devMigrations) throws Exception {
        Config config = Config.require();
        String mixedUsername = "FeatTask_MiXeD_" + UUID.randomUUID().toString().replace("-", "");
        try {
            recreateSchema(config);
            copyPublishedMigrations(devMigrations);
            migrate(config, "filesystem:" + filesystemLocation(devMigrations), "22");

            try (Connection connection = connect(config, SCHEMA)) {
                assertHistory(connection, "22", 1);
                assertFalse(tableExists(connection, "ai_report_attempt"));
                assertFalse(tableExists(connection, "task_home"));

                insertUser(connection, MIXED_USER_ID, mixedUsername);
                insertUser(connection, LOWER_USER_ID, mixedUsername.toLowerCase(Locale.ROOT));
                insertAiReport(connection, AI_REPORT_ID, MIXED_USER_ID);
                insertTask(connection, TASK_ID, MIXED_USER_ID);

                assertEquals("utf8mb4_bin", queryString(connection,
                        "select COLLATION_NAME from information_schema.COLUMNS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'app_user' "
                                + "and COLUMN_NAME = 'username'", SCHEMA));
                assertDuplicateUsernameRejected(connection, DUPLICATE_USER_ID, mixedUsername);
                assertEquals(2, queryInt(connection,
                        "select count(*) from app_user where user_id in (?, ?)",
                        MIXED_USER_ID, LOWER_USER_ID));
            }

            assertFreshClasspathMigrations();
            migrate(config, "classpath:db/migration", "24");
            try (Connection connection = connect(config, SCHEMA)) {
                assertHistory(connection, "22", 1);
                assertHistory(connection, "23", 1);
                assertHistory(connection, "24", 1);
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where version in ('20', '21')"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where success = 0"));
                assertTrue(tableExists(connection, "ai_report_attempt"));
                assertTrue(tableExists(connection, "task_home"));
                assertTrue(tableExists(connection, "task_home_slot"));

                // V22 的旧数据与列规则仍在：混合大小写原值不变，精确重复仍被唯一键拒绝。
                assertEquals(mixedUsername, queryString(connection,
                        "select username from app_user where user_id = ?", MIXED_USER_ID));
                assertEquals("utf8mb4_bin", queryString(connection,
                        "select COLLATION_NAME from information_schema.COLUMNS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'app_user' "
                                + "and COLUMN_NAME = 'username'", SCHEMA));
                assertDuplicateUsernameRejected(connection, DUPLICATE_USER_ID, mixedUsername);
                assertEquals(2, queryInt(connection,
                        "select count(*) from app_user where lower(username) = lower(?)",
                        mixedUsername));
                assertEquals(1, queryInt(connection,
                        "select count(*) from ai_report where report_id = ?", AI_REPORT_ID));
                assertEquals(1, queryInt(connection,
                        "select count(*) from task where id = ?", TASK_ID));

                // V23：尝试表可写入、可更新，唯一键按用户与业务日期生效。
                insertAttempt(connection, MIXED_USER_ID);
                assertEquals(1, queryInt(connection,
                        "select count(*) from ai_report_attempt where holder_id = ?", MIXED_USER_ID));
                SQLIntegrityConstraintViolationException duplicateAttempt = assertThrows(
                        SQLIntegrityConstraintViolationException.class,
                        () -> insertAttempt(connection, MIXED_USER_ID));
                assertTrue(duplicateAttempt.getMessage().contains("uk_ai_report_attempt_holder_date"));
                assertEquals(1, update(connection,
                        "update ai_report_attempt set outcome = 'SUCCEEDED', completed_at = now(6) "
                                + "where holder_id = ? and report_date = ?",
                        MIXED_USER_ID, java.sql.Date.valueOf(LocalDate.of(2026, 10, 20))));
                assertEquals("SUCCEEDED", queryString(connection,
                        "select outcome from ai_report_attempt where holder_id = ?", MIXED_USER_ID));

                // V24：历史 task_home 根与十个槽位可读，槽位可指向真实任务。
                assertEquals(1, queryInt(connection, "select count(*) from task_home"));
                assertEquals(10, queryInt(connection, "select count(*) from task_home_slot"));
                assertEquals(1, update(connection,
                        "update task_home set revision = revision + 1 where id = 1"));
                assertEquals(1, update(connection,
                        "update task_home_slot set task_id = ?, displayed = true, disabled = false "
                                + "where position = 0", TASK_ID));
                assertEquals(TASK_ID, queryLong(connection,
                        "select task_id from task_home_slot where position = 0"));
                assertEquals("Migration task", queryString(connection,
                        "select t.name from task_home_slot s join task t on t.id = s.task_id "
                                + "where s.position = 0"));
            }
        } finally {
            dropSchema(config);
        }
    }

    /**
     * 只复制 origin/dev 已发布的迁移集合：V1 到 V22。
     *
     * <p>优先从模块源码目录读取，避免增量构建在 {@code target/classes} 留下已删除的
     * V20/V21；IDE 或非常规工作目录下退回 classpath。V23/V24 不进入临时目录，
     * 因此第二段升级只能由完整 classpath 提供。
     */
    private static void copyPublishedMigrations(Path target) throws Exception {
        // 以源码目录为准，避免 target/classes 里上一次构建残留的已删除 V20/V21 混入。
        Path source = Path.of("src", "resources", "db", "migration");
        if (!Files.isDirectory(source)) {
            source = classpathMigrationDirectory();
        }
        assertTrue(source != null && Files.isDirectory(source), "找不到迁移目录: " + source);
        try (Stream<Path> files = Files.list(source)) {
            for (Path file : files.filter(Files::isRegularFile).toList()) {
                String name = file.getFileName().toString();
                Matcher matcher = MIGRATION_FILE.matcher(name);
                if (!matcher.matches()) {
                    continue;
                }
                int version = Integer.parseInt(matcher.group(1));
                if (version <= 22) {
                    Files.copy(file, target.resolve(name), StandardCopyOption.REPLACE_EXISTING);
                }
            }
        }
        assertTrue(Files.exists(target.resolve("V22__case_sensitive_usernames.sql")));
        assertFalse(Files.exists(target.resolve("V23__ai_report_attempt.sql")));
        assertFalse(Files.exists(target.resolve("V24__task_home.sql")));
    }

    private static Path classpathMigrationDirectory() {
        URL url = FeatTaskMigrationMysqlTest.class.getClassLoader().getResource("db/migration");
        if (url == null || !"file".equals(url.getProtocol())) {
            return null;
        }
        try {
            return Path.of(url.toURI());
        } catch (URISyntaxException ex) {
            return null;
        }
    }

    /**
     * 防止增量构建把已删除的 V20/V21 留在 {@code target/classes} 里：完整 classpath
     * 升级必须看到 V23/V24，且不能看到被重新编号前的旧文件。若此断言失败，用
     * {@code mvn clean test} 重建测试 classpath。
     */
    private static void assertFreshClasspathMigrations() {
        Path classpath = classpathMigrationDirectory();
        if (classpath == null) {
            return;
        }
        assertFalse(Files.exists(classpath.resolve("V20__ai_report_attempt.sql")),
                "classpath 仍含旧 V20，请先 clean 构建: " + classpath);
        assertFalse(Files.exists(classpath.resolve("V21__task_home.sql")),
                "classpath 仍含旧 V21，请先 clean 构建: " + classpath);
        assertTrue(Files.exists(classpath.resolve("V23__ai_report_attempt.sql")),
                "classpath 缺少 V23，请重新构建: " + classpath);
        assertTrue(Files.exists(classpath.resolve("V24__task_home.sql")),
                "classpath 缺少 V24，请重新构建: " + classpath);
    }

    private static String filesystemLocation(Path directory) {
        return directory.toAbsolutePath().normalize().toString().replace('\\', '/');
    }

    private static void migrate(Config config, String location, String target) {
        Flyway.configure()
                .dataSource(schemaUrl(config), config.user, config.password)
                .locations(location)
                .defaultSchema(SCHEMA)
                .schemas(SCHEMA)
                .createSchemas(false)
                .target(target)
                .load()
                .migrate();
    }

    private static void assertHistory(Connection connection, String version, int expected)
            throws SQLException {
        assertEquals(expected, queryInt(connection,
                "select count(*) from flyway_schema_history where version = ? and success = 1",
                version));
    }

    private static void assertDuplicateUsernameRejected(Connection connection, long id, String username)
            throws SQLException {
        SQLIntegrityConstraintViolationException duplicate = assertThrows(
                SQLIntegrityConstraintViolationException.class,
                () -> insertUser(connection, id, username));
        assertTrue(duplicate.getMessage().contains("uk_user_username"));
    }

    private static void insertUser(Connection connection, long id, String username)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into app_user(user_id, username, password_hash, real_name, position_name) "
                        + "values (?, ?, 'fixture', '迁移样本', '员工')")) {
            statement.setLong(1, id);
            statement.setString(2, username);
            statement.executeUpdate();
        }
    }

    private static void insertAiReport(Connection connection, long id, long holderId)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into ai_report(report_id, holder_id, report_date, report_content) "
                        + "values (?, ?, ?, '{}')")) {
            statement.setLong(1, id);
            statement.setLong(2, holderId);
            statement.setDate(3, java.sql.Date.valueOf(LocalDate.of(2026, 10, 20)));
            statement.executeUpdate();
        }
    }

    private static void insertTask(Connection connection, long id, long creatorId)
            throws SQLException {
        Timestamp start = Timestamp.valueOf(LocalDateTime.of(2026, 10, 20, 9, 0));
        Timestamp end = Timestamp.valueOf(LocalDateTime.of(2026, 10, 21, 18, 0));
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into task(id, name, detail, creator_id, start_time, end_time, status, created_time) "
                        + "values (?, 'Migration task', null, ?, ?, ?, 'IN_PROGRESS', ?)")) {
            statement.setLong(1, id);
            statement.setLong(2, creatorId);
            statement.setTimestamp(3, start);
            statement.setTimestamp(4, end);
            statement.setTimestamp(5, start);
            statement.executeUpdate();
        }
    }

    private static void insertAttempt(Connection connection, long holderId) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into ai_report_attempt("
                        + "holder_id, report_date, attempt_token, outcome, attempted_at) "
                        + "values (?, ?, ?, 'IN_PROGRESS', now(6))")) {
            statement.setLong(1, holderId);
            statement.setDate(2, java.sql.Date.valueOf(LocalDate.of(2026, 10, 20)));
            statement.setString(3, UUID.randomUUID().toString());
            statement.executeUpdate();
        }
    }

    private static boolean tableExists(Connection connection, String table) throws SQLException {
        return queryInt(connection,
                "select count(*) from information_schema.TABLES "
                        + "where TABLE_SCHEMA = ? and TABLE_NAME = ?", SCHEMA, table) == 1;
    }

    private static int update(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            return statement.executeUpdate();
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

    private static long queryLong(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getLong(1);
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
