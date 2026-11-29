package com.pandora.server.tests.CustomerTest;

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
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V56 真实 MySQL 升级：在已到 V54（含任务交接迁移）的库上追加五表、
 * 索引、唯一键与 RESTRICT 外键，只追加 cust/memb 矩阵，既有 75 格一条不改。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class CustomerFoundationMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final String OPTIONS = "?characterEncoding=UTF-8&connectionTimeZone=UTC"
            + "&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";

    @Test
    @DisplayName("V54→V56–V58：客户结构完整，既有权限矩阵不被覆盖")
    void addsCustomerFoundationWithoutRewritingExistingMatrix() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            // 用正式离线顺序把新库推到当前 dev 的 V54，再验证客户迁移增量。
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "54");
            List<String> matrixBefore;
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='54' and success=1"),
                        "升级起点必须是已应用交接迁移 V54 的库");
                assertEquals(0, tableCount(connection, "customer"));
                assertEquals(0, tableCount(connection, "membership"));
                assertEquals(0, tableCount(connection, "customer_membership"));
                assertEquals(0, tableCount(connection, "customer_user"));
                assertEquals(0, tableCount(connection, "customer_task"));
                assertEquals(75, queryInt(connection,
                        "select count(*) from role_permission where disabled=false"));
                matrixBefore = matrixRows(connection);
                assertEquals(75, matrixBefore.size());
            }

            migrateTo(config, "56");

            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='56' and success=1"));
                assertEquals(1, tableCount(connection, "customer"));
                assertEquals(1, tableCount(connection, "membership"));
                assertEquals(1, tableCount(connection, "customer_membership"));
                assertEquals(1, tableCount(connection, "customer_user"));
                assertEquals(1, tableCount(connection, "customer_task"));

                assertEquals(List.of(
                                "id|bigint|NO", "name|varchar(128)|NO", "customer_type|varchar(16)|NO",
                                "contact_name|varchar(64)|YES", "contact_phone|varchar(32)|YES",
                                "address|varchar(512)|YES", "notes|text|YES",
                                "created_at|datetime(3)|NO", "updated_at|datetime(3)|NO"),
                        columns(connection, SCHEMA, "customer"));
                assertEquals(List.of(
                                "id|bigint|NO", "name|varchar(64)|NO", "benefits_content|text|NO",
                                "created_at|datetime(3)|NO", "updated_at|datetime(3)|NO"),
                        columns(connection, SCHEMA, "membership"));
                assertEquals(List.of(
                                "id|bigint|NO", "customer_id|bigint|NO", "membership_id|bigint|NO",
                                "contract_no|varchar(64)|NO", "signed_on|date|NO", "starts_on|date|NO",
                                "ends_on|date|NO", "created_at|datetime(3)|NO", "updated_at|datetime(3)|NO"),
                        columns(connection, SCHEMA, "customer_membership"));
                assertEquals(List.of(
                                "id|bigint|NO", "customer_id|bigint|NO", "user_id|bigint|NO",
                                "can_view_contact|tinyint(1)|NO", "can_view_address|tinyint(1)|NO",
                                "can_view_notes|tinyint(1)|NO",
                                "can_view_membership|tinyint(1)|NO",
                                "can_view_contract|tinyint(1)|NO",
                                "granted_by|bigint|NO", "created_at|datetime(3)|NO",
                                "updated_at|datetime(3)|NO", "disabled_at|datetime(3)|YES"),
                        columns(connection, SCHEMA, "customer_user"));
                assertEquals(List.of(
                                "id|bigint|NO", "customer_id|bigint|NO", "task_id|bigint|NO",
                                "bound_by|bigint|NO", "bound_at|datetime(3)|NO",
                                "disabled_at|datetime(3)|YES"),
                        columns(connection, SCHEMA, "customer_task"));

                // 五个 BOOLEAN 缺省 false。
                assertEquals(5, queryInt(connection,
                        "select count(*) from information_schema.columns "
                                + "where table_schema=? and table_name='customer_user' "
                                + "and column_name like 'can_view_%' and column_default='0' "
                                + "and is_nullable='NO'", SCHEMA));

                assertEquals(List.of("customer_id", "starts_on", "id"),
                        indexColumns(connection, "customer_membership",
                                "idx_customer_membership_customer_period"));
                assertEquals(List.of("customer_id", "user_id"),
                        uniqueIndexColumns(connection, "customer_user", "uk_customer_user_pair"));
                assertEquals(List.of("user_id", "disabled_at", "customer_id"),
                        indexColumns(connection, "customer_user", "idx_customer_user_user_status"));
                assertEquals(List.of("customer_id", "task_id"),
                        uniqueIndexColumns(connection, "customer_task", "uk_customer_task_pair"));
                assertEquals(List.of("task_id", "disabled_at", "customer_id"),
                        indexColumns(connection, "customer_task", "idx_customer_task_task_status"));

                assertForeignKey(connection, "customer_membership", "fk_customer_membership_customer",
                        "customer", "id");
                assertForeignKey(connection, "customer_membership", "fk_customer_membership_membership",
                        "membership", "id");
                assertForeignKey(connection, "customer_user", "fk_customer_user_customer",
                        "customer", "id");
                assertForeignKey(connection, "customer_user", "fk_customer_user_user",
                        "app_user", "user_id");
                assertForeignKey(connection, "customer_user", "fk_customer_user_granted_by",
                        "app_user", "user_id");
                assertForeignKey(connection, "customer_task", "fk_customer_task_customer",
                        "customer", "id");
                assertForeignKey(connection, "customer_task", "fk_customer_task_task",
                        "task", "id");
                assertForeignKey(connection, "customer_task", "fk_customer_task_bound_by",
                        "app_user", "user_id");

                assertTrue(checkConstraintExists(connection, "customer", "ck_customer_type"));
                assertTrue(checkConstraintExists(connection, "customer_membership",
                        "ck_customer_membership_period"));

                // 既有矩阵行逐条保留，新增 8 格；未出现覆盖式重写。
                List<String> matrixAfter = matrixRows(connection);
                assertEquals(75, matrixAfter.stream()
                        .filter(row -> !row.contains("|cust|") && !row.contains("|memb|")).count());
                assertEquals(8, matrixAfter.stream()
                        .filter(row -> row.contains("|cust|") || row.contains("|memb|")).count());
                assertTrue(matrixAfter.containsAll(matrixBefore), "既有 75 格必须原样保留");
                assertEquals("mng:view:cust", queryString(connection,
                        "select permission_entity_name from role_permission where role_name='FOUNDER' "
                                + "and operation_name='view' and resource_name='cust' and disabled=false"));
                assertEquals("slf:view:cust", queryString(connection,
                        "select permission_entity_name from role_permission where role_name='ADMIN' "
                                + "and operation_name='view' and resource_name='cust' and disabled=false"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from role_permission where resource_name in ('cust','memb') "
                                + "and operation_name='edit' and role_name<>'FOUNDER' and disabled=false"));
            }
            migrateTo(config, "58");
            try (Connection connection = connect(config)) {
                assertLatestCustomerMigrations(connection);
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("全新建库按正式离线顺序应用到 V58，包含交接和客户迁移")
    void freshSchemaAppliesAllMigrations() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "58");
            try (Connection connection = connect(config)) {
                assertLatestCustomerMigrations(connection);
                for (String table : List.of("customer", "membership", "customer_membership",
                        "customer_user", "customer_task", "task_handover_request")) {
                    assertEquals(1, tableCount(connection, table));
                }
            }
        } finally {
            dropSchema(config);
        }
    }

    private static void assertLatestCustomerMigrations(Connection connection) throws SQLException {
        assertEquals(3, queryInt(connection,
                "select count(*) from flyway_schema_history "
                        + "where version in ('56','57','58') and success=1"));
        assertEquals(List.of("user_id"),
                indexColumns(connection, "customer_user", "idx_customer_user_user"));
        assertTrue(queryString(connection,
                "select check_clause from information_schema.check_constraints "
                        + "where constraint_schema=? and constraint_name='ck_business_audit_target_type'",
                SCHEMA).contains("CUSTOMER_USER"));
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

    private static int tableCount(Connection connection, String table) throws SQLException {
        return queryInt(connection,
                "select count(*) from information_schema.tables "
                        + "where table_schema=? and table_name=?", SCHEMA, table);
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

    private static List<String> indexColumns(Connection connection, String table, String index)
            throws SQLException {
        List<String> columns = new ArrayList<>();
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_name from information_schema.statistics "
                        + "where table_schema=? and table_name=? and index_name=? "
                        + "order by seq_in_index")) {
            statement.setString(1, SCHEMA);
            statement.setString(2, table);
            statement.setString(3, index);
            try (ResultSet result = statement.executeQuery()) {
                while (result.next()) {
                    columns.add(result.getString(1));
                }
            }
        }
        return columns;
    }

    private static List<String> uniqueIndexColumns(Connection connection, String table, String index)
            throws SQLException {
        assertEquals(0, queryInt(connection,
                "select non_unique from information_schema.statistics "
                        + "where table_schema=? and table_name=? and index_name=? limit 1",
                SCHEMA, table, index), index + " 必须是唯一索引");
        return indexColumns(connection, table, index);
    }

    private static void assertForeignKey(Connection connection, String table, String constraint,
                                         String referencedTable, String referencedColumn)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "select kcu.REFERENCED_TABLE_NAME,kcu.REFERENCED_COLUMN_NAME,"
                        + "rc.DELETE_RULE,rc.UPDATE_RULE "
                        + "from information_schema.KEY_COLUMN_USAGE kcu "
                        + "join information_schema.REFERENTIAL_CONSTRAINTS rc "
                        + " on rc.CONSTRAINT_SCHEMA=kcu.CONSTRAINT_SCHEMA "
                        + " and rc.CONSTRAINT_NAME=kcu.CONSTRAINT_NAME "
                        + " and rc.TABLE_NAME=kcu.TABLE_NAME "
                        + "where kcu.CONSTRAINT_SCHEMA=? and kcu.TABLE_NAME=? "
                        + "and kcu.CONSTRAINT_NAME=?")) {
            statement.setString(1, SCHEMA);
            statement.setString(2, table);
            statement.setString(3, constraint);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next(), "缺少外键 " + constraint);
                assertEquals(referencedTable, result.getString("REFERENCED_TABLE_NAME"), constraint);
                assertEquals(referencedColumn, result.getString("REFERENCED_COLUMN_NAME"), constraint);
                assertEquals("RESTRICT", result.getString("DELETE_RULE"), constraint + " 删除行为");
                assertEquals("RESTRICT", result.getString("UPDATE_RULE"), constraint + " 更新行为");
            }
        }
    }

    private static boolean checkConstraintExists(Connection connection, String table, String name)
            throws SQLException {
        return queryInt(connection,
                "select count(*) from information_schema.TABLE_CONSTRAINTS "
                        + "where CONSTRAINT_SCHEMA=? and TABLE_NAME=? and CONSTRAINT_NAME=? "
                        + "and CONSTRAINT_TYPE='CHECK'", SCHEMA, table, name) == 1;
    }

    private static List<String> matrixRows(Connection connection) throws SQLException {
        List<String> rows = new ArrayList<>();
        try (Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select role_name,permission_entity_name,operation_name,resource_name,disabled "
                             + "from role_permission order by role_name,operation_name,resource_name")) {
            while (result.next()) {
                rows.add(result.getString(1) + "|" + result.getString(2) + "|"
                        + result.getString(3) + "|" + result.getString(4) + "|"
                        + result.getString(5));
            }
        }
        return rows;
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
            if (!testDatabase.startsWith("pandora_test")) {
                throw new IllegalStateException("TEST_DB_NAME must be an isolated pandora_test database");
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
