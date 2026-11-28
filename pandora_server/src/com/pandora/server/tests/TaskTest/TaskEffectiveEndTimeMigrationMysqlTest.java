package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import com.pandora.server.services.shared.BusinessTime;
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
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V36 在真实 MySQL 上给存量任务物化「对外截止时刻」的回归。
 *
 * <p>排序与首页「未过期」过滤都读 {@code effective_end_time}，而该列存的是 UTC 瞬时。
 * 若回填把业务日末的墙钟直接落库，存量全天任务就会比运行时口径晚 8 小时。因此这里
 * 不能只断言手写常量，必须把列值与运行时 {@link BusinessTime#effectiveEnd} 放在一起比：
 * <ul>
 *   <li>普通任务的派生列等于 {@code end_time}；</li>
 *   <li>全天任务的派生列等于运行时算出的结束业务日末（UTC 瞬时），错 8 小时的值被拒绝；</li>
 *   <li>存量回填与新建写入对同一 {@code end_time} 得到同一排序键；</li>
 *   <li>混排与首页跨日过滤按新口径生效，存量全天不再排到次日凌晨普通任务之后。</li>
 * </ul>
 *
 * <p>升级路径按真实顺序走：先到已发布的 V34（无全天标记、无派生列），写入存量任务；
 * 再由 V35 补 {@code all_day} 并标记其中的全天任务；最后由 V36 补派生列并回填。
 *
 * <p>只使用一次性 schema {@code pandora_test_case_migration}；环境门控与既有 MySQL
 * 测试一致。该 schema 名称固定，因此 Maven 测试不得并行执行；本测试结束后在
 * finally 中删除 schema。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskEffectiveEndTimeMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();

    private static final ZoneOffset BUSINESS_ZONE = ZoneOffset.ofHours(8);
    private static final BusinessTime RUNTIME_TIME =
            new BusinessTime(Clock.systemUTC(), BUSINESS_ZONE);
    private static final DateTimeFormatter UTC_DATETIME =
            DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm:ss.SSS").withZone(ZoneOffset.UTC);

    private static final long NORMAL_TASK_ID = 710000001L;
    /** UTC 18:00 已是 +08:00 的次日 02:00，用来验证业务日换算而不是取 UTC 日期。 */
    private static final long CROSS_DAY_TASK_ID = 710000002L;
    private static final long ALL_DAY_TASK_ID = 710000003L;
    /** 次日凌晨的普通任务（UTC 17:30 = 业务 10-06 01:30），用来暴露 8 小时偏差。 */
    private static final long NIGHT_NORMAL_TASK_ID = 710000004L;
    /** 迁移完成后按运行时口径写入的全天任务，与存量样本共用同一 {@code end_time}。 */
    private static final long NEW_ALL_DAY_TASK_ID = 710000005L;

    private static final String DEFAULT_SENTINEL = "1970-01-01 00:00:00.000";
    /** dev 已发布的最后一个版本；V35 起是本分支的全天标记与派生列。 */
    private static final String PUBLISHED_LAST_VERSION = "34";

    private static final Pattern MIGRATION_FILE = Pattern.compile("V(\\d+)__.+\\.sql");

    @Test
    @DisplayName("真实 MySQL：V36 回填的排序键与运行时 effectiveEnd 一致")
    void backfillsEffectiveEndTime(@TempDir Path publishedMigrations) throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            copyPublishedMigrations(publishedMigrations);
            migrate(config, "filesystem:" + filesystemLocation(publishedMigrations),
                    PUBLISHED_LAST_VERSION);

            try (Connection connection = connect(config)) {
                assertHistory(connection, PUBLISHED_LAST_VERSION, 1);
                assertFalse(columnExists(connection, "task", "all_day"),
                        "V34 还没有全天标记，先确认基线");
                assertFalse(columnExists(connection, "task", "effective_end_time"),
                        "V34 还没有派生列，先确认基线");

                insertLegacyTask(connection, NORMAL_TASK_ID,
                        LocalDateTime.of(2026, 10, 5, 8, 0), LocalDateTime.of(2026, 10, 5, 10, 0));
                insertLegacyTask(connection, ALL_DAY_TASK_ID,
                        LocalDateTime.of(2026, 10, 5, 8, 0), LocalDateTime.of(2026, 10, 5, 9, 0));
                insertLegacyTask(connection, CROSS_DAY_TASK_ID,
                        LocalDateTime.of(2026, 10, 5, 17, 0), LocalDateTime.of(2026, 10, 5, 18, 0));
                insertLegacyTask(connection, NIGHT_NORMAL_TASK_ID,
                        LocalDateTime.of(2026, 10, 5, 17, 0), LocalDateTime.of(2026, 10, 5, 17, 30));
            }

            assertFreshClasspathMigrations();
            migrate(config, "classpath:db/migration", "35");

            try (Connection connection = connect(config)) {
                assertHistory(connection, "35", 1);
                assertEquals(2, update(connection,
                        "update task set all_day = true where id in (?, ?)",
                        ALL_DAY_TASK_ID, CROSS_DAY_TASK_ID),
                        "V35 只加标记，存量任务需要显式改为全天");
                assertFalse(columnExists(connection, "task", "effective_end_time"),
                        "V35 还没有派生列，回填由 V36 负责");
            }

            migrate(config, "classpath:db/migration", "36");

            try (Connection connection = connect(config)) {
                assertHistory(connection, "36", 1);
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

                // 存量行必须与运行时口径一致；手写常量只是为了让失败信息可读。
                assertMatchesRuntime(connection, NORMAL_TASK_ID,
                        "2026-10-05T10:00:00Z", false, "2026-10-05 10:00:00.000");
                assertMatchesRuntime(connection, ALL_DAY_TASK_ID,
                        "2026-10-05T09:00:00Z", true, "2026-10-05 15:59:59.999");
                assertMatchesRuntime(connection, CROSS_DAY_TASK_ID,
                        "2026-10-05T18:00:00Z", true, "2026-10-06 15:59:59.999");

                // 业务日末的墙钟值一旦落库，排序与首页过滤会整体回退 8 小时。
                assertEquals(0, queryInt(connection,
                        "select count(*) from task where effective_end_time = ?",
                        "2026-10-05 23:59:59.999"),
                        "回填应把业务日末换算回 UTC，不留晚 8 小时的偏移值");

                // 混排：存量全天（15:59:59.999）早于次日凌晨普通任务（17:30）；
                // 若仍晚 8 小时（23:59:59.999），它就会被排到该普通任务之后。
                assertEquals(List.of(NORMAL_TASK_ID, ALL_DAY_TASK_ID,
                                NIGHT_NORMAL_TASK_ID, CROSS_DAY_TASK_ID),
                        ids(connection, "select id from task "
                                + "order by effective_end_time asc, id asc"));

                // 首页「未过期」：from 取业务 10-06 00:00，即 UTC 10-05 16:00。
                assertEquals(List.of(NIGHT_NORMAL_TASK_ID, CROSS_DAY_TASK_ID),
                        ids(connection, "select id from task where effective_end_time >= ? "
                                        + "order by effective_end_time asc, id asc",
                                "2026-10-05 16:00:00.000"),
                        "业务日已过的存量全天任务不应被次日凌晨的首页读取选入");
            }

            // 新建路径：服务层按运行时口径写同一 end_time，存量行必须得到同一个排序键。
            try (Connection connection = connect(config)) {
                insertTaskWithEffective(connection, NEW_ALL_DAY_TASK_ID, true,
                        LocalDateTime.of(2026, 10, 5, 8, 0), LocalDateTime.of(2026, 10, 5, 9, 0),
                        RUNTIME_TIME.effectiveEnd(Instant.parse("2026-10-05T09:00:00Z"), true));
                assertEquals(1, queryInt(connection,
                        "select count(distinct effective_end_time) from task where id in (?, ?)",
                        ALL_DAY_TASK_ID, NEW_ALL_DAY_TASK_ID),
                        "存量回填与新建写入必须落到同一排序键");
            }
        } finally {
            dropSchema(config);
        }
    }

    /** 只复制 V1 到 V34（V35/V36 尚未发布），让后续升级只能由完整 classpath 提供。 */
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
        assertTrue(Files.exists(target.resolve("V34__audit_failure_details.sql")));
        assertFalse(Files.exists(target.resolve("V35__task_all_day.sql")));
        assertFalse(Files.exists(target.resolve("V36__task_effective_end_time.sql")));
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

    /** 增量构建可能把旧的 {@code target/classes} 留在原处，导致第二段升级看不到新脚本。 */
    private static void assertFreshClasspathMigrations() {
        Path classpath = classpathMigrationDirectory();
        if (classpath == null) {
            return;
        }
        assertTrue(Files.exists(classpath.resolve("V35__task_all_day.sql")),
                "classpath 缺少 V35，请重新构建: " + classpath);
        assertTrue(Files.exists(classpath.resolve("V36__task_effective_end_time.sql")),
                "classpath 缺少 V36，请重新构建: " + classpath);
    }

    /** V34 的表结构还没有 {@code all_day}：存量任务写入时不带该列。 */
    private static void insertLegacyTask(Connection connection, long id,
                                         LocalDateTime start, LocalDateTime end) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into task(id, name, detail, creator_id, start_time, end_time, status, "
                        + "created_time) "
                        + "values (?, ?, null, ?, ?, ?, 'IN_PROGRESS', ?)")) {
            statement.setLong(1, id);
            statement.setString(2, "迁移样本-" + id);
            statement.setLong(3, 710000000L);
            // 用 LocalDateTime 而不是 Timestamp：会话时区是 UTC 而 JVM 是 +08:00，
            // Timestamp 会被驱动换算，样本时刻就不是要断言的业务时刻了。
            statement.setObject(4, start);
            statement.setObject(5, end);
            statement.setObject(6, start);
            statement.executeUpdate();
        }
    }

    private static int update(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            return statement.executeUpdate();
        }
    }

    private static String effectiveEndOf(Connection connection, long taskId) throws SQLException {
        return queryString(connection,
                "select cast(effective_end_time as char(23)) from task where id = ?", taskId);
    }

    /**
     * 列值同时对齐运行时口径与手写常量：只写常量会在业务时区或换算规则改动时静默漂移。
     */
    private static void assertMatchesRuntime(Connection connection, long taskId, String endTime,
                                             boolean allDay, String expected) throws SQLException {
        String runtime = UTC_DATETIME.format(
                RUNTIME_TIME.effectiveEnd(Instant.parse(endTime), allDay));
        assertEquals(expected, runtime, "运行时口径变化时先更新本测试的期望值");
        assertEquals(expected, effectiveEndOf(connection, taskId), "回填值必须与运行时一致");
    }

    private static List<Long> ids(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                List<Long> ids = new ArrayList<>();
                while (result.next()) {
                    ids.add(result.getLong(1));
                }
                return ids;
            }
        }
    }

    /** 模拟服务层写入：派生列由运行时 {@link BusinessTime#effectiveEnd} 算出。 */
    private static void insertTaskWithEffective(Connection connection, long id, boolean allDay,
                                                LocalDateTime start, LocalDateTime end,
                                                Instant effectiveEnd) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "insert into task(id, name, detail, creator_id, start_time, end_time, status, "
                        + "all_day, effective_end_time, created_time) "
                        + "values (?, ?, null, ?, ?, ?, 'IN_PROGRESS', ?, ?, ?)")) {
            statement.setLong(1, id);
            statement.setString(2, "新建样本-" + id);
            statement.setLong(3, 710000000L);
            statement.setObject(4, start);
            statement.setObject(5, end);
            statement.setBoolean(6, allDay);
            statement.setObject(7, LocalDateTime.ofInstant(effectiveEnd, ZoneOffset.UTC));
            statement.setObject(8, start);
            statement.executeUpdate();
        }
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
