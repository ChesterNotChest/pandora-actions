package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V64 真实 MySQL 前向迁移：旧库中已人工收回的授权行（disabled_at 非空）
 * 在删除该列之前被物理删除，升级后仍被有效谓词拒绝；
 * 旧有效授权保留为 revoke_at NULL 的长期有效关系。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class CustomerUserRevokeAtMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final String OPTIONS = "?characterEncoding=UTF-8&connectionTimeZone=UTC"
            + "&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";

    @Test
    @DisplayName("V62→V64：旧已收回授权升级后被物理删除，旧有效授权保留长期有效")
    void upgradeDestroysRevokedRowsAndKeepsValidOnes() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "62");
            try (Connection connection = connect(config)) {
                seedLegacyAuthorizationRows(connection);
                assertEquals(1, queryInt(connection,
                        "select count(*) from customer_user where disabled_at is null"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from customer_user where disabled_at is not null"));
            }

            migrateAll(config);
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history "
                                + "where version='64' and success=1"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history "
                                + "where version='63' and success=1"));

                // disabled_at 已退役；revoke_at 可空。
                List<String> columns = columns(connection, SCHEMA, "customer_user").stream()
                        .map(column -> column.split("\\|")[0]).toList();
                assertFalse(columns.contains("disabled_at"));
                assertTrue(columns.contains("revoke_at"));

                // 旧已收回行物理消失，旧有效行保留且 revoke_at 为 NULL。
                assertEquals(1, queryInt(connection, "select count(*) from customer_user"));
                assertEquals(830003001, queryInt(connection,
                        "select user_id from customer_user where customer_id=830001001"));
                assertNull(queryString(connection,
                        "select revoke_at from customer_user where customer_id=830001001"));

                // 有效谓词：同组合恰好一条有效（NULL 视为长期有效）。
                assertEquals(1, queryInt(connection,
                        "select count(*) from customer_user where customer_id=830001001 "
                                + "and user_id=830003001 "
                                + "and (revoke_at is null or utc_timestamp(3) < revoke_at)"));

                // 索引：新到期索引就位，旧 user_id+disabled_at 复合索引删除。
                assertEquals(List.of("revoke_at", "id"),
                        indexColumns(connection, "idx_customer_user_revoke"));
                assertEquals(List.of("user_id"),
                        indexColumns(connection, "idx_customer_user_user"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from information_schema.statistics "
                                + "where table_schema=? and table_name='customer_user' "
                                + "and index_name='idx_customer_user_user_status'", SCHEMA));
            }
        } finally {
            dropSchema(config);
        }
    }

    /** 在 V62 旧结构上写入一条有效授权和一条已人工撤销授权。 */
    private static void seedLegacyAuthorizationRows(Connection connection) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.execute("insert into app_user(user_id,username,password_hash,real_name,"
                    + "position_name,status,created_at,updated_at) values "
                    + "(830003000,'migration-grantor','x','迁移授权人','员工','ENABLED',"
                    + "current_timestamp(3),current_timestamp(3)),"
                    + "(830003001,'migration-keeper','x','迁移有效用户','员工','ENABLED',"
                    + "current_timestamp(3),current_timestamp(3)),"
                    + "(830003002,'migration-revoked','x','迁移收回用户','员工','ENABLED',"
                    + "current_timestamp(3),current_timestamp(3))");
            statement.execute("insert into customer(id,name,customer_type) values "
                    + "(830001001,'迁移客户','ENTERPRISE')");
            statement.execute("insert into customer_user(customer_id,user_id,can_view_contact,"
                    + "can_view_address,can_view_notes,can_view_membership,"
                    + "granted_by,disabled_at) values "
                    + "(830001001,830003001,true,false,false,false,830003000,null),"
                    + "(830001001,830003002,true,false,false,false,830003000,"
                    + "current_timestamp(3))");
        }
    }

    private static void migrateTo(Config config, String target) {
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

    private static void migrateAll(Config config) {
        Flyway.configure()
                .dataSource(schemaUrl(config), config.user, config.password)
                .locations("classpath:db/migration")
                .defaultSchema(SCHEMA)
                .schemas(SCHEMA)
                .createSchemas(false)
                .load()
                .migrate();
    }

    /** 正式离线预检脚本：空库也要先建立裁决状态，V49 才能前向执行。 */
    private static void runOrganizationPreflight(Config config) throws Exception {
        Path root = Path.of(System.getProperty("user.dir")).toAbsolutePath();
        if (root.getFileName().toString().equals("pandora_server")) {
            root = root.getParent();
        }
        Path decisions = Files.createTempFile("customer-decisions-", ".json");
        Files.writeString(decisions, "{}", StandardCharsets.UTF_8);
        try {
            ProcessBuilder builder = new ProcessBuilder(
                    System.getenv().getOrDefault("PYTHON", "python"),
                    root.resolve("pandora_server/scripts/legacy-affiliation-preflight.py").toString(),
                    "--decisions", decisions.toString());
            builder.environment().put("DB_HOST", config.host);
            builder.environment().put("DB_PORT", config.port);
            builder.environment().put("DB_USER", config.user);
            builder.environment().put("DB_PASSWORD", config.password);
            builder.environment().put("DB_NAME", SCHEMA);
            builder.redirectErrorStream(true);
            Process process = builder.start();
            String output = new String(process.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
            int code = process.waitFor();
            assertEquals(0, code, "组织离线预检失败：" + output);
        } finally {
            Files.deleteIfExists(decisions);
        }
    }

    private static void recreateSchema(Config config) throws SQLException {
        try (Connection connection = connect(config, null);
             Statement statement = connection.createStatement()) {
            statement.execute("drop database if exists `" + SCHEMA + "`");
            statement.execute("create database `" + SCHEMA + "` "
                    + "character set utf8mb4 collate utf8mb4_unicode_ci");
        }
    }

    private static void dropSchema(Config config) {
        try (Connection connection = connect(config, null);
             Statement statement = connection.createStatement()) {
            statement.execute("drop database if exists `" + SCHEMA + "`");
        } catch (SQLException ignored) {
            // 清理失败不覆盖原始断言。
        }
    }

    private static List<String> columns(Connection connection, String schema, String table)
            throws SQLException {
        List<String> columns = new ArrayList<>();
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_name,column_type,is_nullable from information_schema.columns "
                        + "where table_schema=? and table_name=? order by ordinal_position")) {
            statement.setString(1, schema);
            statement.setString(2, table);
            try (ResultSet result = statement.executeQuery()) {
                while (result.next()) {
                    columns.add(result.getString(1) + "|" + result.getString(2)
                            + "|" + result.getString(3));
                }
            }
        }
        return columns;
    }

    private static List<String> indexColumns(Connection connection, String index)
            throws SQLException {
        List<String> columns = new ArrayList<>();
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_name from information_schema.statistics "
                        + "where table_schema=? and table_name='customer_user' "
                        + "and index_name=? order by seq_in_index")) {
            statement.setString(1, SCHEMA);
            statement.setString(2, index);
            try (ResultSet result = statement.executeQuery()) {
                while (result.next()) {
                    columns.add(result.getString(1));
                }
            }
        }
        return columns;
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

    private static Connection connect(Config config) throws SQLException {
        return connect(config, SCHEMA);
    }

    private static Connection connect(Config config, String schema) throws SQLException {
        String database = schema == null ? "" : schema;
        return DriverManager.getConnection(
                "jdbc:mysql://" + config.host + ":" + config.port + "/" + database + OPTIONS,
                config.user, config.password);
    }

    private static String schemaUrl(Config config) {
        return "jdbc:mysql://" + config.host + ":" + config.port + "/" + SCHEMA + OPTIONS;
    }

    private record Config(String host, String port, String user, String password) {

        static Config require() {
            String host = required("DB_HOST");
            String port = required("DB_PORT");
            String testDatabase = required("TEST_DB_NAME");
            String user = required("DB_USER");
            String password = System.getenv().getOrDefault("DB_PASSWORD", "");
            if (!(testDatabase.startsWith("pandora_test")
                    || testDatabase.startsWith("pandora_feature_b"))) {
                throw new IllegalStateException(
                        "TEST_DB_NAME must be an isolated pandora_test/pandora_feature_b database");
            }
            assertNotEquals(testDatabase, SCHEMA, "迁移 schema 必须与测试 schema 分离");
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
