package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataAccessException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * V70 客户类型 ORDINARY → PERSONAL 的真实 MySQL 单向迁移与旧值拒绝。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerPersonalTypeMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final String OPTIONS = "?characterEncoding=UTF-8&connectionTimeZone=UTC"
            + "&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";

    @Autowired MockMvc mvc;
    @Autowired CustomerService customers;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    @Test
    @DisplayName("V70：旧 ORDINARY 单向迁移为 PERSONAL，业务/授权/目录键/updated_at 不变且约束拒旧值")
    void migratesOrdinaryToPersonalAndEnforcesConstraint() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67.1");
            try (Connection connection = connect(config)) {
                execute(connection,
                        "insert into app_user(user_id,username,password_hash,real_name,position_name)"
                                + " values (901,'personal-type-migration','x','迁移测试','员工')");
                execute(connection,
                        "insert into customer(id,name,customer_type,contact_name,contact_phone,"
                                + "address,notes,membership_expires_on,benefits_returned_amount,"
                                + "activity_participation_count,no_win_count,created_at,updated_at)"
                                + " values (901,'旧值客户','ORDINARY','联系人甲','13900000001',"
                                + "'地址甲','备注甲','2028-01-01','12.34',2,1,"
                                + "'2024-01-02 03:04:05.678','2024-05-06 07:08:09.123'),"
                                + "(902,'企业客户','ENTERPRISE','联系人乙','13900000002',"
                                + "'地址乙','备注乙','2028-02-01','56.78',3,2,"
                                + "'2024-01-03 04:05:06.789','2024-05-06 07:08:10.456')");
                execute(connection,
                        "insert into customer_user(customer_id,user_id,granted_by,can_view_contact,"
                                + "can_view_address,can_view_notes,can_view_membership,"
                                + "can_view_activity_participation_count,can_view_no_win_count)"
                                + " values (901,901,901,true,true,true,true,true,true),"
                                + "(902,901,901,false,true,false,true,false,true)");
            }

            migrateTo(config, "68");
            migrateTo(config, "69");
            Timestamp originalUpdatedOld = Timestamp.valueOf("2024-05-06 07:08:09.123");
            Timestamp originalUpdatedEnterprise = Timestamp.valueOf("2024-05-06 07:08:10.456");
            try (Connection connection = connect(config)) {
                assertEquals(originalUpdatedOld,
                        queryTimestamp(connection, "select updated_at from customer where id=901"));
                assertEquals(originalUpdatedEnterprise,
                        queryTimestamp(connection, "select updated_at from customer where id=902"));
            }
            List<String> businessBefore = businessSnapshot(config);
            List<String> grantsBefore = grantSnapshot(config);
            List<String> directoryBefore = directorySnapshot(config);

            var result = migrateToResult(config, "70");
            assertEquals(1, result.migrationsExecuted);

            try (Connection connection = connect(config)) {
                assertEquals("PERSONAL",
                        queryString(connection, "select customer_type from customer where id=901"));
                assertEquals("ENTERPRISE",
                        queryString(connection, "select customer_type from customer where id=902"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from customer where customer_type='ORDINARY'"));
                assertEquals(originalUpdatedOld,
                        queryTimestamp(connection, "select updated_at from customer where id=901"));
                assertEquals(originalUpdatedEnterprise,
                        queryTimestamp(connection, "select updated_at from customer where id=902"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='70' and success=1"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='70' and success=0"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from information_schema.table_constraints "
                                + "where table_schema=? and table_name='customer' "
                                + "and constraint_name='ck_customer_type' and constraint_type='CHECK'",
                        SCHEMA));
                assertEquals("ENTERPRISE / PERSONAL", queryString(connection,
                        "select column_comment from information_schema.columns "
                                + "where table_schema=? and table_name='customer' "
                                + "and column_name='customer_type'", SCHEMA));
                assertEquals(0, queryInt(connection,
                        "select count(*) from information_schema.tables where table_schema=? "
                                + "and (table_name like '%backup%' or table_name like '%rollback%')",
                        SCHEMA));

                assertChecksReject(connection,
                        "update customer set customer_type='ORDINARY', updated_at=updated_at where id=901",
                        3819);
                assertEquals("PERSONAL",
                        queryString(connection, "select customer_type from customer where id=901"));
                execute(connection,
                        "update customer set customer_type='ENTERPRISE', updated_at=updated_at where id=901");
                execute(connection,
                        "update customer set customer_type='PERSONAL', updated_at=updated_at where id=901");
            }
            assertEquals(businessBefore, businessSnapshot(config));
            assertEquals(grantsBefore, grantSnapshot(config));
            assertEquals(directoryBefore, directorySnapshot(config));

            var second = migrateToResult(config, "70");
            assertEquals(0, second.migrationsExecuted);
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='70' and success=1"));
                assertEquals("PERSONAL",
                        queryString(connection, "select customer_type from customer where id=901"));
                assertEquals(originalUpdatedOld,
                        queryTimestamp(connection, "select updated_at from customer where id=901"));
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("旧值写入拒绝：普通创建/编辑定位 customerType，直接 SQL 被 CHECK 拒绝且不落库")
    void rejectsLegacyOrdinaryAtDatabaseAndApi() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = users.authorization(founder);
        String name = "legacy-api-" + System.nanoTime();
        long before = jdbc.queryForObject("select count(*) from customer", Long.class);
        Map<String, Object> existing = customers.create(founder, new CustomerDtos.CreateRequest(
                name, "PERSONAL", "联系人", "13800000000", "地址", "原备注"));
        long id = ((Number) existing.get("id")).longValue();

        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"旧值创建客户","customerType":"ORDINARY"}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.customerType").exists());
        assertEquals(before + 1,
                jdbc.queryForObject("select count(*) from customer", Long.class));

        mvc.perform(patch("/api/customers/" + id).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"customerType\":\"ORDINARY\",\"notes\":\"不得写入\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.customerType").exists());
        assertEquals(CustomerType.PERSONAL, customers.get(founder, id).get("customerType"));
        assertEquals("原备注", customers.get(founder, id).get("notes"));

        assertThrows(DataAccessException.class, () -> jdbc.update(
                "update customer set customer_type='ORDINARY', updated_at=updated_at where id=?", id));
        assertEquals("PERSONAL",
                jdbc.queryForObject("select customer_type from customer where id=?", String.class, id));
        assertEquals(CustomerType.PERSONAL, customers.get(founder, id).get("customerType"));
        assertEquals("原备注", customers.get(founder, id).get("notes"));
    }

    private static void assertChecksReject(Connection connection, String sql, int errorCode) {
        SQLException failure = assertThrows(SQLException.class, () -> execute(connection, sql));
        assertEquals(errorCode, failure.getErrorCode(), failure.getMessage());
    }

    private static List<String> businessSnapshot(Config config) throws SQLException {
        List<String> rows = new ArrayList<>();
        try (Connection connection = connect(config);
             Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select id,name,contact_name,contact_phone,address,notes,"
                             + "membership_expires_on,benefits_returned_amount,"
                             + "activity_participation_count,no_win_count,source_order_at,"
                             + "created_at,updated_at from customer order by id")) {
            while (result.next()) {
                StringBuilder row = new StringBuilder();
                for (int i = 1; i <= 13; i++) {
                    row.append(i > 1 ? "|" : "").append(result.getObject(i));
                }
                rows.add(row.toString());
            }
        }
        return rows;
    }

    private static List<String> grantSnapshot(Config config) throws SQLException {
        List<String> rows = new ArrayList<>();
        try (Connection connection = connect(config);
             Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select id,customer_id,user_id,can_view_contact,can_view_address,"
                             + "can_view_notes,can_view_membership,"
                             + "can_view_activity_participation_count,can_view_no_win_count,"
                             + "granted_by,revoke_at from customer_user order by id")) {
            while (result.next()) {
                StringBuilder row = new StringBuilder();
                for (int i = 1; i <= 11; i++) {
                    row.append(i > 1 ? "|" : "").append(result.getObject(i));
                }
                rows.add(row.toString());
            }
        }
        return rows;
    }

    private static List<String> directorySnapshot(Config config) throws SQLException {
        List<String> rows = new ArrayList<>();
        try (Connection connection = connect(config);
             Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select id,directory_group,hex(directory_key),hex(directory_name_bytes),"
                             + "updated_at from customer order by id")) {
            while (result.next()) {
                rows.add(result.getLong(1) + "|" + result.getInt(2) + "|" + result.getString(3)
                        + "|" + result.getString(4) + "|" + result.getTimestamp(5));
            }
        }
        return rows;
    }

    private static Flyway flyway(Config config, String target) {
        var configuration = Flyway.configure()
                .dataSource(schemaUrl(config), config.user, config.password)
                .locations("classpath:db/migration")
                .defaultSchema(SCHEMA)
                .schemas(SCHEMA)
                .createSchemas(false);
        if (target != null) {
            configuration.target(target);
        }
        return configuration.load();
    }

    private static void migrateTo(Config config, String target) {
        flyway(config, target).migrate();
    }

    private static org.flywaydb.core.api.output.MigrateResult migrateToResult(
            Config config, String target) {
        return flyway(config, target).migrate();
    }

    private static void runOrganizationPreflight(Config config) throws Exception {
        Path root = Path.of(System.getProperty("user.dir")).toAbsolutePath();
        if (root.getFileName().toString().equals("pandora_server")) {
            root = root.getParent();
        }
        Path decisions = Files.createTempFile("customer-personal-type-decisions-", ".json");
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

    private static void execute(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.executeUpdate(sql);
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

    private static Timestamp queryTimestamp(Connection connection, String sql, Object... args)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getTimestamp(1);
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
            assertFalse(testDatabase.equals(SCHEMA),
                    "迁移 schema 必须与测试 schema 分离");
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
