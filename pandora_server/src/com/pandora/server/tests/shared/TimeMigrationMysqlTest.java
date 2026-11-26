package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * V24 → V25 真实 MySQL 升级：只偏移已确认的旧东八区列，已是 UTC 的列和 DATE 列不变。
 *
 * <p>沿用其它迁移测试的独立 schema {@code pandora_test_case_migration}，
 * 兼容 CI 账号已有的最小权限；Maven 测试不得并行执行，结束时删除。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class TimeMigrationMysqlTest {

    @Test
    void upgradesOnlyLegacyLocalColumns() throws Exception {
        String host = required("DB_HOST");
        String port = required("DB_PORT");
        String user = required("DB_USER");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        String params = "?characterEncoding=UTF-8&connectionTimeZone=UTC"
                + "&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        String serverUrl = "jdbc:mysql://" + host + ":" + port + "/" + params;
        String schemaUrl = "jdbc:mysql://" + host + ":" + port + "/" + schema + params;

        try (Connection root = DriverManager.getConnection(serverUrl, user, password);
             Statement statement = root.createStatement()) {
            statement.execute("DROP DATABASE IF EXISTS `" + schema + "`");
            statement.execute("CREATE DATABASE `" + schema + "` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
        }
        try {
            Flyway.configure()
                    .dataSource(schemaUrl, user, password)
                    .locations("classpath:db/migration")
                    .target("24")
                    .load()
                    .migrate();

            seedV24(schemaUrl, user, password);
            assertLegacyPrecisionBefore(schemaUrl, user, password);

            Flyway.configure()
                    .dataSource(schemaUrl, user, password)
                    .locations("classpath:db/migration")
                    .target("25")
                    .load()
                    .migrate();

            assertLegacyColumnsShifted(schemaUrl, user, password);
            assertAlreadyUtcColumnsUnchanged(schemaUrl, user, password);
            assertDateColumnsUnchanged(schemaUrl, user, password);
            assertMillisecondTypes(schemaUrl, user, password);

            // 重复启动：Flyway 版本已到 V25，不应再次偏移。
            Flyway.configure()
                    .dataSource(schemaUrl, user, password)
                    .locations("classpath:db/migration")
                    .target("25")
                    .load()
                    .migrate();
            assertLegacyColumnsShifted(schemaUrl, user, password);
        } finally {
            try (Connection root = DriverManager.getConnection(serverUrl, user, password);
                 Statement statement = root.createStatement()) {
                statement.execute("DROP DATABASE IF EXISTS `" + schema + "`");
            }
        }
    }

    private static void seedV24(String url, String user, String password) throws Exception {
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            exec(connection, "insert into app_user(user_id, username, password_hash, real_name, position_name, "
                            + "created_at, updated_at) values (1, 'u1', 'x', '用户一', '员工', "
                            + "'2026-10-20 18:00:00', '2026-10-20 18:00:00')");
            exec(connection, "insert into department(dept_id, dept_name, status, created_at, updated_at) "
                    + "values (1, '部门一', 'ENABLED', '2026-10-20 18:00:00', '2026-10-20 18:00:00')");
            exec(connection, "insert into team(team_id, team_name, dept_id, status, created_at, updated_at) "
                    + "values (1, '团队一', 1, 'ENABLED', '2026-10-20 18:00:00', '2026-10-20 18:00:00')");
            exec(connection, "insert into user_department(user_id, dept_id, status, created_at, updated_at) "
                    + "values (1, 1, 'ENABLED', '2026-10-20 10:00:00.123456', '2026-10-20 10:00:00.123456')");
            exec(connection, "insert into task(id, name, detail, creator_id, start_time, end_time, completed_time, "
                    + "status, created_time) values (1, '任务', null, 1, '2026-10-20 09:00:00', "
                    + "'2026-10-20 18:00:00', '2026-10-20 18:00:00', 'CLOSED', '2026-10-20 08:00:00')");
            exec(connection, "insert into auth_session(token_digest, user_id, channel, issued_at, expires_at, revoked) "
                    + "values (repeat('a', 64), 1, 'FIELD', '2026-10-20 18:00:00', '2026-10-21 18:00:00', false)");
            exec(connection, "insert into goal(id, content, creator_id, edited_at, state, disabled) "
                    + "values (1, '目标', 1, '2026-10-20 00:00:00.123456', 'IN_PROGRESS', false)");
            exec(connection, "insert into ai_report(report_id, holder_id, report_date, report_content, status, "
                    + "created_at, updated_at) values (1, 1, '2026-10-20', '{}', 'ENABLED', "
                    + "'2026-10-20 10:00:00.123456', '2026-10-20 10:00:00.123456')");
            exec(connection, "insert into ai_report_attempt(holder_id, report_date, attempt_token, outcome, "
                    + "attempted_at, completed_at, disabled) values (1, '2026-10-20', "
                    + "'00000000-0000-0000-0000-000000000001', 'FAILED', '2026-10-20 10:00:00.123456', "
                    + "'2026-10-20 10:00:00.654321', false)");
            exec(connection, "insert into journal(content, creator_id, business_date, disabled) "
                    + "values ('日志', 1, '2026-10-20', false)");
        }
    }

    private static void assertLegacyPrecisionBefore(String url, String user, String password) throws Exception {
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            assertEquals(0, datetimePrecision(connection, "task", "start_time"));
            assertEquals(0, datetimePrecision(connection, "auth_session", "issued_at"));
            assertEquals(0, datetimePrecision(connection, "app_user", "created_at"));
            assertEquals(0, datetimePrecision(connection, "ai_report", "created_at"));
            assertEquals(6, datetimePrecision(connection, "goal", "edited_at"));
            assertEquals(6, datetimePrecision(connection, "ai_report_attempt", "attempted_at"));
        }
    }

    private static void assertLegacyColumnsShifted(String url, String user, String password) throws Exception {
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            assertValue(connection, "select date_format(start_time, '%Y-%m-%d %H:%i:%s.%f') from task where id=1",
                    "2026-10-20 01:00:00.000000");
            assertValue(connection, "select date_format(end_time, '%Y-%m-%d %H:%i:%s.%f') from task where id=1",
                    "2026-10-20 10:00:00.000000");
            assertValue(connection, "select date_format(created_time, '%Y-%m-%d %H:%i:%s.%f') from task where id=1",
                    "2026-10-20 00:00:00.000000");
            assertValue(connection, "select date_format(issued_at, '%Y-%m-%d %H:%i:%s.%f') from auth_session",
                    "2026-10-20 10:00:00.000000");
            assertValue(connection, "select date_format(expires_at, '%Y-%m-%d %H:%i:%s.%f') from auth_session",
                    "2026-10-21 10:00:00.000000");
            assertValue(connection, "select date_format(created_at, '%Y-%m-%d %H:%i:%s.%f') from app_user where user_id=1",
                    "2026-10-20 10:00:00.000000");
            assertValue(connection, "select date_format(updated_at, '%Y-%m-%d %H:%i:%s.%f') from app_user where user_id=1",
                    "2026-10-20 10:00:00.000000");
            assertValue(connection, "select date_format(created_at, '%Y-%m-%d %H:%i:%s.%f') from department where dept_id=1",
                    "2026-10-20 10:00:00.000000");
            assertValue(connection, "select date_format(created_at, '%Y-%m-%d %H:%i:%s.%f') from team where team_id=1",
                    "2026-10-20 10:00:00.000000");
        }
    }

    private static void assertAlreadyUtcColumnsUnchanged(String url, String user, String password) throws Exception {
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            assertValue(connection, "select date_format(edited_at, '%Y-%m-%d %H:%i:%s.%f') from goal where id=1",
                    "2026-10-20 00:00:00.123000");
            assertValue(connection, "select date_format(created_at, '%Y-%m-%d %H:%i:%s.%f') from ai_report where report_id=1",
                    "2026-10-20 10:00:00.000000");
            assertValue(connection, "select date_format(attempted_at, '%Y-%m-%d %H:%i:%s.%f') from ai_report_attempt",
                    "2026-10-20 10:00:00.123000");
            assertValue(connection, "select date_format(completed_at, '%Y-%m-%d %H:%i:%s.%f') from ai_report_attempt",
                    "2026-10-20 10:00:00.654000");
        }
    }

    private static void assertDateColumnsUnchanged(String url, String user, String password) throws Exception {
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            assertValue(connection, "select date_format(business_date, '%Y-%m-%d') from journal",
                    "2026-10-20");
            assertValue(connection, "select date_format(report_date, '%Y-%m-%d') from ai_report where report_id=1",
                    "2026-10-20");
            assertValue(connection, "select date_format(report_date, '%Y-%m-%d') from ai_report_attempt",
                    "2026-10-20");
            // 当前无生产数据：user_department 旧值按东八区统一减 8 小时，不再保留混合语义。
            assertValue(connection, "select date_format(created_at, '%Y-%m-%d %H:%i:%s.%f') from user_department",
                    "2026-10-20 02:00:00.000000");
        }
    }

    private static void assertMillisecondTypes(String url, String user, String password) throws Exception {
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            assertEquals(3, datetimePrecision(connection, "task", "start_time"));
            assertEquals(3, datetimePrecision(connection, "auth_session", "issued_at"));
            assertEquals(3, datetimePrecision(connection, "app_user", "created_at"));
            assertEquals(3, datetimePrecision(connection, "department", "created_at"));
            assertEquals(3, datetimePrecision(connection, "team", "created_at"));
            assertEquals(3, datetimePrecision(connection, "goal", "edited_at"));
            assertEquals(3, datetimePrecision(connection, "ai_report", "created_at"));
            assertEquals(3, datetimePrecision(connection, "ai_report_attempt", "attempted_at"));
            assertEquals(3, datetimePrecision(connection, "user_department", "created_at"));
        }
    }

    private static int datetimePrecision(Connection connection, String table, String column) throws Exception {
        try (PreparedStatement statement = connection.prepareStatement(
                "select datetime_precision from information_schema.columns "
                        + "where table_schema = database() and table_name = ? and column_name = ?")) {
            statement.setString(1, table);
            statement.setString(2, column);
            try (ResultSet result = statement.executeQuery()) {
                result.next();
                return result.getInt(1);
            }
        }
    }

    private static void assertValue(Connection connection, String sql, String expected) throws Exception {
        try (Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(sql)) {
            result.next();
            assertEquals(expected, result.getString(1), sql);
        }
    }

    private static void exec(Connection connection, String sql) throws Exception {
        try (Statement statement = connection.createStatement()) {
            statement.execute(sql);
        }
    }

    private static String required(String name) {
        String value = System.getenv(name);
        if (value == null || value.isBlank()) {
            throw new IllegalStateException("缺少环境变量 " + name);
        }
        return value;
    }
}
