package com.pandora.server.tests;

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
import java.sql.Statement;
import java.time.LocalDateTime;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V33 在真实 MySQL 上给存量任务物化「对外截止时刻」的回归。
 *
 * <p>排序与首页「未过期」过滤都读 {@code effective_end_time}，若回填口径错，
 * 列表顺序会与对外呈现不一致，且跨分页后客户端无法纠正。因此这里先迁到 V32
 * （全天标记已存在、派生列尚未存在），写入存量样本，再迁到 V33，核对三件事：
 * <ul>
 *   <li>普通任务的派生列等于 {@code end_time}；</li>
 *   <li>全天任务的派生列等于结束业务日 {@code 23:59:59.999}
 *       （按 +08:00 把 UTC 存储时刻换算到业务日，跨日样本不能落到前一天）；</li>
 *   <li>列非空且没有一行停留在默认哨兵值，排序不会读到 1970 年。</li>
 * </ul>
 *
 * <p>只使用一次性 schema {@code pandora_test_case_migration}；环境门控与既有 MySQL
 * 测试一致。该 schema 名称固定，因此 Maven 测试不得并行执行；本测试结束后在
 * finally 中删除 schema。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class TaskEffectiveEndTimeMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();

    /** 晚 8 小时即次日 01:00（+08:00），用来验证业务日换算而不是简单取 UTC 日期。 */
    private static final long CROSS_DAY_TASK_ID = 710000002L;
    private static final long ALL_DAY_TASK_ID = 710000003L;
    private static final long NORMAL_TASK_ID = 710000001L;

    private static final String DEFAULT_SENTINEL = "1970-01-01 00:00:00.000";
    private static final String PUBLISHED_LAST_VERSION = "32";

    private static final Pattern MIGRATION_FILE = Pattern.compile("V(\\d+)__.+\\.sql");

    @Test
    @DisplayName("真实 MySQL：V33 回填对外截止时刻，全天任务取结束业务日末尾")
    void backfillsEffectiveEndTime(@TempDir Path publishedMigrations) throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            copyPublishedMigrations(publishedMigrations);
            migrate(config, "filesystem:" + filesystemLocation(publishedMigrations), "32");

            try (Connection connection = connect(config)) {
                assertHistory(connection, PUBLISHED_LAST_VERSION, 1);
                assertFalse(columnExists(connection, "task", "effective_end_time"),
                        "V32 还没有派生列，先确认基线");

                insertTask(connection, NORMAL_TASK_ID, false,
                        LocalDateTime.of(2026, 10, 5, 8, 0), LocalDateTime.of(2026, 10, 5, 10, 0));
                insertTask(connection, ALL_DAY_TASK_ID, true,
                        LocalDateTime.of(2026, 10, 5, 8, 0), LocalDateTime.of(2026, 10, 5, 9, 0));
                insertTask(connection, CROSS_DAY_TASK_ID, true,
                        LocalDateTime.of(2026, 10, 5, 17, 0), LocalDateTime.of(2026, 10, 5, 18, 0));
            }

            assertFreshClasspathMigrations();
            migrate(config, "classpath:db/migration", "33");

            try (Connection connection = connect(config)) {
                assertHistory(connection, "33", 1);
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where success = 0"));

                // 列契约：非空派生列，默认值只是加列时的占位，不能留在存量行上。
                assertEquals("NO", queryString(connection,
                        "select IS_NULLABLE from information_schema.COLUMNS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'task' "
                                + "and COLUMN_NAME = 'effective_end_time'", SCHEMA));
                assertEquals("datetime(3)", queryString(connection,
                        "select COLUMN_TYPE from information_schema.COLUMNS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'task' "
                                + "and COLUMN_NAME = 'effective_end_time'", SCHEMA).toLowerCase());
                assertEquals(DEFAULT_SENTINEL, queryString(connection,
                        "select cast(COLUMN_DEFAULT as char) from information_schema.COLUMNS "
                                + "where TABLE_SCHEMA = ? and TABLE_NAME = 'task' "
                                + "and COLUMN_NAME = 'effective_end_time'", SCHEMA));
                assertEquals(0, queryInt(connection,
                        "select count(*) from task where effective_end_time = ?", DEFAULT_SENTINEL),
                        "回填后不应有任务停在默认哨兵值");

                // 普通任务：派生列等于原始截止时刻，不受 +08:00 换算影响。
                assertEquals("2026-10-05 10:00:00.000", effectiveEndOf(connection, NORMAL_TASK_ID));

                // 全天任务：原始 08:00–09:00 的时分隐藏，对外截止为结束业务日末尾。
                assertEquals("2026-10-05 23:59:59.999", effectiveEndOf(connection, ALL_DAY_TASK_ID));

                // 全天任务跨日：UTC 18:00 已是 +08:00 的 10-06 02:00，业务日取 10-06。
                assertEquals("2026-10-06 23:59:59.999", effectiveEndOf(connection, CROSS_DAY_TASK_ID));
            }
        } finally {
            dropSchema(config);
        }
    }

    /** 只复制 V1 到 V32（V33 尚未发布），让第二段升级只能由完整 classpath 提供。 */
    private static void copyPublishedMigrations(Path target) throws Exception {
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
                if (Integer.parseInt(matcher.group(1)) <= Integer.parseInt(PUBLISHED_LAST_VERSION)) {
                    Files.copy(file, target.resolve(name), StandardCopyOption.REPLACE_EXISTING);
                }
            }
        }
        assertTrue(Files.exists(target.resolve("V32__task_all_day.sql")));
        assertFalse(Files.exists(target.resolve("V33__task_effective_end_time.sql")));
    }

    private static Path classpathMigrationDirectory() {
        URL url = TaskEffectiveEndTimeMigrationMysqlTest.class.getClassLoader().getResource("db/migration");
        if (url == null || !"file".equals(url.getProtocol())) {
            return null;
        }
        try {
            return Path.of(url.toURI());
        } catch (URISyntaxException ex) {
            return null;
        }
    }

    /** 增量构建可能把旧的 {@code target/classes} 留在原处，导致第二段升级看不到 V33。 */
    private static void assertFreshClasspathMigrations() {
        Path classpath = classpathMigrationDirectory();
        if (classpath == null) {
            return;
        }
        assertTrue(Files.exists(classpath.resolve("V32__task_all_day.sql")),
                "classpath 缺少 V32，请重新构建: " + classpath);
        assertTrue(Files.exists(classpath.resolve("V33__task_effective_end_time.sql")),
                "classpath 缺少 V33，请重新构建: " + classpath);
    }

    private static void insertTask(Connection connection, long id, boolean allDay,
                                   LocalDateTime start, LocalDateTime end) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into task(id, name, detail, creator_id, start_time, end_time, status, "
                        + "all_day, created_time) "
                        + "values (?, ?, null, ?, ?, ?, 'IN_PROGRESS', ?, ?)")) {
            statement.setLong(1, id);
            statement.setString(2, "迁移样本-" + id);
            statement.setLong(3, 710000000L);
            // 用 LocalDateTime 而不是 Timestamp：会话时区是 UTC 而 JVM 是 +08:00，
            // Timestamp 会被驱动换算，样本时刻就不是要断言的业务时刻了。
            statement.setObject(4, start);
            statement.setObject(5, end);
            statement.setBoolean(6, allDay);
            statement.setObject(7, start);
            statement.executeUpdate();
        }
    }

    private static String effectiveEndOf(Connection connection, long taskId) throws SQLException {
        return queryString(connection,
                "select cast(effective_end_time as char(23)) from task where id = ?", taskId);
    }

    private static boolean columnExists(Connection connection, String table, String column)
            throws SQLException {
        return queryInt(connection,
                "select count(*) from information_schema.COLUMNS "
                        + "where TABLE_SCHEMA = ? and TABLE_NAME = ? and COLUMN_NAME = ?",
                SCHEMA, table, column) == 1;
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

    private static void recreateSchema(Config config) throws SQLException {
        try (Connection connection = connectServer(config);
             Statement statement = connection.createStatement()) {
            statement.execute("DROP DATABASE IF EXISTS `" + SCHEMA + "`");
            statement.execute("CREATE DATABASE `" + SCHEMA + "` "
                    + "CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
        }
    }

    private static void dropSchema(Config config) {
        try (Connection connection = connectServer(config);
             Statement statement = connection.createStatement()) {
            statement.execute("DROP DATABASE IF EXISTS `" + SCHEMA + "`");
        } catch (SQLException ignored) {
            // 清理失败不覆盖原始断言；schema 只存在于本测试数据库。
        }
    }

    private static Connection connect(Config config) throws SQLException {
        return DriverManager.getConnection(schemaUrl(config), config.user, config.password);
    }

    /** 建库/删库时目标 schema 还不存在，只能连到实例而不指定 database。 */
    private static Connection connectServer(Config config) throws SQLException {
        return DriverManager.getConnection(
                "jdbc:mysql://" + config.host + ":" + config.port + "/"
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
