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
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * V61 真实 MySQL 前向迁移：在已到 V60 的库上丢弃旧合同关系、清退旧审计目标、
 * 删除 can_view_contract、归一化非法客户电话，同时保留员工劳动合同。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class CustomerFoundationMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final String OPTIONS = "?characterEncoding=UTF-8&connectionTimeZone=UTC"
            + "&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";

    @Test
    @DisplayName("V54→V61：客户结构前向重建，旧合同/审计/授权列清退")
    void migratesContractSchemaToCurrentRelations() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "54");
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='54' and success=1"));
                assertEquals(0, tableCount(connection, "customer"));
                assertEquals(0, tableCount(connection, "customer_membership"));
                assertEquals(75, queryInt(connection,
                        "select count(*) from role_permission where disabled=false"));
            }

            migrateTo(config, "60");
            try (Connection connection = connect(config)) {
                assertLegacyContractSchema(connection);
                seedLegacyCustomerData(connection);
            }

            migrateTo(config, "61");
            try (Connection connection = connect(config)) {
                assertEquals(List.of("id", "customer_id", "membership_id", "updated_at"),
                        columns(connection, SCHEMA, "customer_membership").stream()
                                .map(column -> column.split("\\|")[0]).toList());
                assertEquals(0, queryInt(connection, "select count(*) from customer_membership"));
                assertEquals(List.of("customer_id", "membership_id"),
                        uniqueIndexColumns(connection, "customer_membership",
                                "uk_customer_membership_pair"));
                assertEquals(List.of("customer_id", "updated_at", "id"),
                        indexColumns(connection, "customer_membership",
                                "idx_customer_membership_customer_updated"));
                assertForeignKey(connection, "customer_membership",
                        "fk_customer_membership_customer", "customer", "id");
                assertForeignKey(connection, "customer_membership",
                        "fk_customer_membership_membership", "membership", "id");
                assertFalse(checkConstraintExists(connection, "customer_membership",
                        "ck_customer_membership_period"));

                List<String> customerUserColumns = columns(connection, SCHEMA, "customer_user");
                assertFalse(customerUserColumns.stream().anyMatch(
                        column -> column.startsWith("can_view_contract|")));
                assertEquals(4, queryInt(connection,
                        "select count(*) from information_schema.columns "
                                + "where table_schema=? and table_name='customer_user' "
                                + "and column_name like 'can_view_%' and column_default='0' "
                                + "and is_nullable='NO'", SCHEMA));

                assertEquals("13800000000", queryString(connection,
                        "select contact_phone from customer where id=830001001"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001002"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001003"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001004"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001005"));

                assertEquals(0, queryInt(connection,
                        "select count(*) from business_audit_log where target_type='CUSTOMER_MEMBERSHIP' "
                                + "or action_code in ('CUSTOMER_MEMBERSHIP_CREATE',"
                                + "'CUSTOMER_MEMBERSHIP_UPDATE')"));
                String auditCheck = queryString(connection,
                        "select check_clause from information_schema.check_constraints "
                                + "where constraint_schema=? and constraint_name="
                                + "'ck_business_audit_target_type'", SCHEMA);
                assertFalse(auditCheck.contains("CUSTOMER_MEMBERSHIP"), auditCheck);
                assertTrue(auditCheck.contains("CUSTOMER_USER"), auditCheck);
                assertTrue(auditCheck.contains("EMPLOYEE_CONTRACT"), auditCheck);

                // 劳动合同表及其合同字段必须原样保留，不得随客户会员合同删除。
                assertTrue(columns(connection, SCHEMA, "employee_contract").stream()
                        .anyMatch(column -> column.startsWith("contract_no|")));
                assertEquals(1, tableCount(connection, "employee_contract"));

                assertEquals(93, queryInt(connection,
                        "select count(*) from role_permission where disabled=false"));
                assertEquals(8, queryInt(connection,
                        "select count(*) from role_permission where disabled=false "
                                + "and resource_name in ('cust','memb')"));
                assertEquals(10, queryInt(connection,
                        "select count(*) from role_permission where disabled=false "
                                + "and resource_name='ectr'"));
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("客户电话迁移按trim归一化")
    void customerPhoneMigrationTrimsAndClears() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "60");
            try (Connection connection = connect(config)) {
                seedLegacyCustomerData(connection);
            }
            migrateTo(config, "61");
            try (Connection connection = connect(config)) {
                assertEquals("13800000000", queryString(connection,
                        "select contact_phone from customer where id=830001001"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001002"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001003"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001004"));
                assertNull(queryString(connection,
                        "select contact_phone from customer where id=830001005"));
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("全新建库按正式离线顺序应用到 V61")
    void freshSchemaAppliesAllMigrations() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "61");
            try (Connection connection = connect(config)) {
                assertLatestCustomerMigrations(connection);
                for (String table : List.of("customer", "membership", "customer_membership",
                        "customer_user", "customer_task", "task_handover_request",
                        "employee_contract")) {
                    assertEquals(1, tableCount(connection, table));
                }
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("V64→V65：会员表退役且客户、授权、任务、对接与历史审计保留")
    void retireMembershipTablesKeepsCustomerRelations() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "64");
            try (Connection connection = connect(config)) {
                seedV64MembershipState(connection);
            }

            migrateTo(config, "65");
            try (Connection connection = connect(config)) {
                assertEquals(0, tableCount(connection, "membership"));
                assertEquals(0, tableCount(connection, "customer_membership"));
                assertEquals(1, tableCount(connection, "customer"));
                assertEquals(1, tableCount(connection, "customer_user"));
                assertEquals(1, tableCount(connection, "customer_task"));
                assertEquals(1, tableCount(connection, "liaison"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from customer where id=830001101"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from customer_user where customer_id=830001101"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from customer_task where customer_id=830001101"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from liaison where customer_id=830001101"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from business_audit_log where action_code="
                                + "'CUSTOMER_MEMBERSHIP_ADD' and target_id=830001101"));

                assertEquals(List.of("membership_expires_on|date|YES",
                                "benefits_returned_amount|decimal(18,2)|YES",
                                "activity_participation_count|int|NO",
                                "no_win_count|int|NO"),
                        columns(connection, SCHEMA, "customer").stream()
                                .filter(column -> column.startsWith("membership_expires_on|")
                                        || column.startsWith("benefits_returned_amount|")
                                        || column.startsWith("activity_participation_count|")
                                        || column.startsWith("no_win_count|"))
                                .toList());
                assertNull(queryString(connection,
                        "select column_default from information_schema.columns "
                                + "where table_schema=? and table_name='customer' "
                                + "and column_name='membership_expires_on'", SCHEMA));
                assertEquals("0", queryString(connection,
                        "select column_default from information_schema.columns "
                                + "where table_schema=? and table_name='customer' "
                                + "and column_name='activity_participation_count'", SCHEMA));
                assertEquals("0", queryString(connection,
                        "select column_default from information_schema.columns "
                                + "where table_schema=? and table_name='customer' "
                                + "and column_name='no_win_count'", SCHEMA));
                assertEquals(0, queryInt(connection,
                        "select count(*) from information_schema.columns where table_schema=? "
                                + "and table_name='customer' and column_name='source_order_at'",
                        SCHEMA));

                assertEquals(List.of("can_view_activity_participation_count|tinyint(1)|NO|0",
                                "can_view_no_win_count|tinyint(1)|NO|0"),
                        columnFacts(connection, "customer_user",
                                "can_view_activity_participation_count",
                                "can_view_no_win_count"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from role_permission where resource_name='memb'"));
                assertEquals(6, queryInt(connection,
                        "select count(*) from role_permission where resource_name='cust' "
                                + "and disabled=false"));
                assertEquals(91, queryInt(connection,
                        "select count(*) from role_permission where disabled=false"));
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    void V67_1BackfillsLiaisonStatusApprovedAndEnforcesCheck() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67");
            try (Connection connection = connect(config);
                 Statement rows = connection.createStatement()) {
                rows.executeUpdate("insert into app_user(user_id,username,password_hash,real_name,position_name)"
                        + " values (901,'liaison-migration','x','迁移测试','员工')");
                rows.executeUpdate("insert into customer(id,name,customer_type) values (901,'迁移客户','ORDINARY')");
                rows.executeUpdate("insert into liaison(id,customer_id,author_user_id,liaison_at,content)"
                        + " values (901,901,901,'2026-01-01 08:00:00.123','历史正文')");
            }
            migrateTo(config, "67.1");
            try (Connection connection = connect(config);
                 Statement rows = connection.createStatement();
                 ResultSet result = rows.executeQuery("select status,reviewer_user_id,reviewed_at,"
                         + "review_comment,content,author_user_id from liaison where id=901")) {
                assertTrue(result.next());
                assertEquals("APPROVED", result.getString("status"));
                assertNull(result.getObject("reviewer_user_id"));
                assertNull(result.getObject("reviewed_at"));
                assertNull(result.getObject("review_comment"));
                assertEquals("历史正文", result.getString("content"));
                assertEquals(901L, result.getLong("author_user_id"));
            }
            try (Connection connection = connect(config);
                 Statement rows = connection.createStatement()) {
                SQLException wrongStatus = assertThrows(SQLException.class,
                        () -> rows.executeUpdate("update liaison set status='INVALID' where id=901"));
                assertEquals(3819, wrongStatus.getErrorCode());
                assertTrue(wrongStatus.getMessage().contains("ck_liaison_status"));
                try (ResultSet column = rows.executeQuery("select IS_NULLABLE,COLUMN_DEFAULT"
                        + " from information_schema.columns where table_schema=database()"
                        + " and table_name='liaison' and column_name='status'")) {
                    assertTrue(column.next());
                    assertEquals("NO", column.getString("IS_NULLABLE"));
                    assertEquals("APPROVED", column.getString("COLUMN_DEFAULT"));
                }
                rows.executeUpdate("insert into liaison(id,customer_id,author_user_id,liaison_at,content)"
                        + " values (902,901,901,'2026-01-01 08:00:01.123','默认状态')");
                try (ResultSet inserted = rows.executeQuery("select status from liaison where id=902")) {
                    assertTrue(inserted.next());
                    assertEquals("APPROVED", inserted.getString("status"));
                }
            }
        } finally {
            dropSchema(config);
        }
    }

    private static void seedV64MembershipState(Connection connection) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.execute("insert into app_user(user_id,username,password_hash,real_name,"
                    + "position_name,status,created_at,updated_at) values "
                    + "(830003101,'v65-user','x','V65用户','员工','ENABLED',"
                    + "current_timestamp(3),current_timestamp(3))");
            statement.execute("insert into customer(id,name,customer_type) values "
                    + "(830001101,'V65客户','ENTERPRISE')");
            statement.execute("insert into membership(id,name,benefits_content) values "
                    + "(830002101,'V65会员','V65权益')");
            statement.execute("insert into customer_membership(customer_id,membership_id) values "
                    + "(830001101,830002101)");
            statement.execute("insert into customer_user(customer_id,user_id,can_view_contact,"
                    + "can_view_address,can_view_notes,can_view_membership,granted_by) values "
                    + "(830001101,830003101,true,true,true,true,830003101)");
            statement.execute("insert into department(dept_id,dept_name,leader_id,status,"
                    + "created_at,updated_at) values "
                    + "(830000921,'V65测试部',null,'ENABLED',current_timestamp(3),current_timestamp(3))");
            statement.execute("insert into task(id,name,detail,creator_id,department_id,"
                    + "responsible_user_id,start_time,end_time,effective_end_time,status,all_day,"
                    + "created_time) values (830000911,'V65任务',null,830003101,830000921,"
                    + "830003101,'2026-06-01 00:00:00.000','2026-06-02 00:00:00.000',"
                    + "'2026-06-02 00:00:00.000','IN_PROGRESS',false,'2026-06-01 00:00:00.000')");
            statement.execute("insert into customer_task(customer_id,task_id,bound_by,bound_at) "
                    + "values (830001101,830000911,830003101,current_timestamp(3))");
            statement.execute("insert into liaison(customer_id,author_user_id,liaison_at,content) "
                    + "values (830001101,830003101,current_timestamp(3),'V65对接记录')");
            statement.execute("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                    + "actor_position,action_code,target_type,target_id,before_json,after_json,"
                    + "before_truncated,after_truncated,success) values "
                    + "(current_timestamp(3),830003101,'V65用户','员工',"
                    + "'CUSTOMER_MEMBERSHIP_ADD','CUSTOMER',830001101,'{}','{}',false,false,true)");
        }
    }

    private static void assertLegacyContractSchema(Connection connection) throws SQLException {
        assertEquals(List.of("id", "customer_id", "membership_id", "contract_no", "signed_on",
                        "starts_on", "ends_on", "created_at", "updated_at"),
                columns(connection, SCHEMA, "customer_membership").stream()
                        .map(column -> column.split("\\|")[0]).toList());
        assertTrue(columns(connection, SCHEMA, "customer_user").stream()
                .anyMatch(column -> column.startsWith("can_view_contract|")));
    }

    /** 在 V60 的旧结构上写入将被 V61 丢弃/清退的假数据。 */
    private static void seedLegacyCustomerData(Connection connection) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.execute("insert into app_user(user_id,username,password_hash,real_name,"
                    + "position_name,status,created_at,updated_at) values "
                    + "(830003001,'migration-user','x','迁移用户','员工','ENABLED',"
                    + "current_timestamp(3),current_timestamp(3))");
            statement.execute("insert into customer(id,name,customer_type,contact_phone) values "
                    + "(830001001,'迁移客户一','ENTERPRISE',' 13800000000 '),"
                    + "(830001002,'迁移客户二','ENTERPRISE','111'),"
                    + "(830001003,'迁移客户三','ENTERPRISE','  '),"
                    + "(830001004,'迁移客户四','ENTERPRISE','138000000001'),"
                    + "(830001005,'迁移客户五','ORDINARY',null)");
            statement.execute("insert into membership(id,name,benefits_content) values "
                    + "(830002001,'迁移会员','迁移权益')");
            statement.execute("insert into customer_membership(customer_id,membership_id,contract_no,"
                    + "signed_on,starts_on,ends_on) values "
                    + "(830001001,830002001,'HT-OLD','2025-01-01','2025-01-01','2025-12-31')");
            statement.execute("insert into customer_user(customer_id,user_id,can_view_contact,"
                    + "can_view_address,can_view_notes,can_view_membership,can_view_contract,"
                    + "granted_by) values (830001001,830003001,true,true,true,true,true,830003001)");
            statement.execute("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                    + "actor_position,action_code,target_type,target_id,before_json,after_json,"
                    + "before_truncated,after_truncated,success) values "
                    + "(current_timestamp(3),830003001,'迁移用户','员工',"
                    + "'CUSTOMER_MEMBERSHIP_CREATE','CUSTOMER_MEMBERSHIP',830001001,'{}',null,"
                    + "false,false,true),"
                    + "(current_timestamp(3),830003001,'迁移用户','员工',"
                    + "'CUSTOMER_MEMBERSHIP_UPDATE','CUSTOMER_MEMBERSHIP',830001001,'{}',null,"
                    + "false,false,true)");
        }
    }

    private static void assertLatestCustomerMigrations(Connection connection) throws SQLException {
        assertEquals(6, queryInt(connection,
                "select count(*) from flyway_schema_history "
                        + "where version in ('56','57','58','59','60','61') and success=1"));
        assertEquals(List.of("user_id"),
                indexColumns(connection, "customer_user", "idx_customer_user_user"));
        String auditCheck = queryString(connection,
                "select check_clause from information_schema.check_constraints "
                        + "where constraint_schema=? and constraint_name="
                        + "'ck_business_audit_target_type'", SCHEMA);
        assertTrue(auditCheck.contains("CUSTOMER_USER"), auditCheck);
        assertTrue(auditCheck.contains("EMPLOYEE_CONTRACT"), auditCheck);
        assertFalse(auditCheck.contains("CUSTOMER_MEMBERSHIP"), auditCheck);
        assertEquals(List.of("id", "customer_id", "membership_id", "updated_at"),
                columns(connection, SCHEMA, "customer_membership").stream()
                        .map(column -> column.split("\\|")[0]).toList());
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

    private static List<String> columnFacts(Connection connection, String table, String... names)
            throws SQLException {
        List<String> facts = new ArrayList<>();
        String placeholders = String.join(",", java.util.Collections.nCopies(names.length, "?"));
        Object[] args = new Object[names.length + 1];
        args[0] = SCHEMA;
        System.arraycopy(names, 0, args, 1, names.length);
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_name,column_type,is_nullable,column_default "
                        + "from information_schema.columns where table_schema=? and table_name='"
                        + table + "' and column_name in (" + placeholders + ") "
                        + "order by ordinal_position")) {
            bind(statement, args);
            try (ResultSet result = statement.executeQuery()) {
                while (result.next()) {
                    facts.add(result.getString(1) + "|" + result.getString(2)
                            + "|" + result.getString(3) + "|" + result.getString(4));
                }
            }
        }
        return facts;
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
