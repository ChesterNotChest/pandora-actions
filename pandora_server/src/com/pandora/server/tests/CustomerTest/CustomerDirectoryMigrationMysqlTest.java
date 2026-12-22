package com.pandora.server.tests.CustomerTest;

import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys;
import com.pandora.server.services.CustomerModule.CustomerDirectoryReadiness;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.FlywayException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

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
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * V68 真实 MySQL 前向迁移：历史客户键回填、校验、最终约束索引、幂等与失败续迁，
 * 以及只读启动检查在目标结构缺失时阻止开放。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class CustomerDirectoryMigrationMysqlTest {

    private static final String SCHEMA = TestDatabaseFixtures.migrationDatabaseName();
    private static final String OPTIONS = "?characterEncoding=UTF-8&connectionTimeZone=UTC"
            + "&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";

    @Test
    @DisplayName("V67.1→V68：历史客户键回填、业务数据不变、最终约束与索引生效")
    void migratesExistingDirectoryKeys() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67.1");
            Map<Long, String> names = new LinkedHashMap<>();
            names.put(901L, "阿明");
            names.put(902L, "张三");
            names.put(903L, "重庆");
            names.put(904L, "3号店");
            names.put(905L, "!符号");
            names.put(906L, "庄".repeat(128));
            names.put(907L, "\uD801\uDC00".repeat(128));
            names.put(908L, "alice");
            Map<Long, Timestamp> updatedAt = new LinkedHashMap<>();
            try (Connection connection = connect(config)) {
                execute(connection,
                        "insert into app_user(user_id,username,password_hash,real_name,position_name)"
                                + " values (901,'directory-migration','x','迁移测试','员工')");
                for (Map.Entry<Long, String> entry : names.entrySet()) {
                    try (PreparedStatement insert = connection.prepareStatement(
                            "insert into customer(id,name,customer_type,contact_name,contact_phone,"
                                    + "address,notes,membership_expires_on,benefits_returned_amount,"
                                    + "activity_participation_count,no_win_count,created_at,updated_at)"
                                    + " values (?,?,'ENTERPRISE',?,?,?,?,?,?,?,?,?,?)")) {
                        insert.setLong(1, entry.getKey());
                        insert.setString(2, entry.getValue());
                        insert.setString(3, "联系人" + entry.getKey());
                        insert.setString(4, "1390000000" + (entry.getKey() % 10));
                        insert.setString(5, "历史地址" + entry.getKey());
                        insert.setString(6, "历史备注" + entry.getKey());
                        insert.setObject(7, java.time.LocalDate.of(2028, 1, 1));
                        insert.setString(8, "12.34");
                        insert.setInt(9, 2);
                        insert.setInt(10, 1);
                        insert.setTimestamp(11, Timestamp.valueOf("2024-01-02 03:04:05.678"));
                        insert.setTimestamp(12, Timestamp.valueOf("2024-01-02 03:04:05.678"));
                        insert.executeUpdate();
                    }
                }
                execute(connection,
                        "insert into customer_user(customer_id,user_id,granted_by,can_view_contact)"
                                + " values (901,901,901,true)");
                for (long id : names.keySet()) {
                    updatedAt.put(id, queryTimestamp(connection,
                            "select updated_at from customer where id=?", id));
                }
            }
            List<String> businessBefore = businessSnapshot(config);
            List<String> grantsBefore = grantSnapshot(config);

            var result = migrateToResult(config, "68");
            assertEquals(1, result.migrationsExecuted);
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=1"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=0"));
                assertEquals("FINALIZED", queryString(connection,
                        "select phase from customer_directory_migration_state where id=1"));

                for (Map.Entry<Long, String> entry : names.entrySet()) {
                    CustomerDirectoryKeys.Key expected = CustomerDirectoryKeys.of(entry.getValue());
                    Map<String, Object> row = connectionRow(connection, entry.getKey());
                    assertEquals(expected.group(), ((Number) row.get("grp")).intValue());
                    assertEquals(HexFormat.of().withUpperCase().formatHex(expected.key()), row.get("key_hex"));
                    assertEquals(HexFormat.of().withUpperCase().formatHex(expected.nameBytes()), row.get("name_hex"));
                    assertEquals(updatedAt.get(entry.getKey()), row.get("updated_at"));
                }
                assertEquals(0, queryInt(connection,
                        "select count(*) from customer where directory_key is null or directory_key='' "
                                + "or octet_length(directory_key) not between 1 and 768 "
                                + "or directory_group is null or directory_group<0 "
                                + "or directory_group>26 or directory_name_bytes is null "
                                + "or directory_name_bytes<>cast(name as binary)"));

                assertEquals("tinyint unsigned|NO",
                        columnFact(connection, "directory_group"));
                assertEquals("varbinary(768)|NO", columnFact(connection, "directory_key"));
                assertEquals("varbinary(512)", columnType(connection, "directory_name_bytes"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from information_schema.columns where table_schema=? "
                                + "and table_name='customer' and column_name='directory_name_bytes' "
                                + "and extra like '%STORED GENERATED%'", SCHEMA));
                assertEquals(3, queryInt(connection,
                        "select count(*) from information_schema.table_constraints "
                                + "where table_schema=? and table_name='customer' "
                                + "and constraint_name in ('ck_customer_directory_group',"
                                + "'ck_customer_directory_key','ck_customer_directory_name_bytes')",
                        SCHEMA));
                List<String> indexColumns = new ArrayList<>();
                List<Object> subParts = new ArrayList<>();
                try (Statement statement = connection.createStatement();
                     ResultSet rows = statement.executeQuery(
                             "select column_name,sub_part,non_unique from information_schema.statistics "
                                     + "where table_schema=database() and table_name='customer' "
                                     + "and index_name='idx_customer_directory' order by seq_in_index")) {
                    while (rows.next()) {
                        indexColumns.add(rows.getString(1));
                        subParts.add(rows.getObject(2));
                        assertEquals(1, rows.getInt(3));
                    }
                }
                assertEquals(List.of("directory_group", "directory_key",
                        "directory_name_bytes", "id"), indexColumns);
                assertTrue(subParts.stream().allMatch(java.util.Objects::isNull));

                assertChecksReject(connection,
                        "update customer set directory_group=27 where id=901", 3819);
                assertChecksReject(connection,
                        "update customer set directory_key='' where id=901", 3819);
                SQLException notNull = assertThrows(SQLException.class,
                        () -> execute(connection, "update customer set directory_key=null where id=901"));
                assertEquals(1048, notNull.getErrorCode());
            }
            assertEquals(businessBefore, businessSnapshot(config));
            assertEquals(grantsBefore, grantSnapshot(config));
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("V68 二次启动零执行且不重写键与时间戳")
    void doesNotRewriteOnSecondMigrate() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67.1");
            try (Connection connection = connect(config)) {
                execute(connection,
                        "insert into customer(id,name,customer_type,updated_at) values "
                                + "(901,'张三','ENTERPRISE','2024-05-06 07:08:09.123'),"
                                + "(902,'阿明','ORDINARY','2024-05-06 07:08:09.456')");
            }
            migrateTo(config, "68");
            List<String> directoryBefore = directorySnapshot(config);
            List<String> historyBefore = historySnapshot(config);

            var second = migrateToResult(config, null);
            assertEquals(0, second.migrationsExecuted);
            assertEquals(directoryBefore, directorySnapshot(config));
            assertEquals(historyBefore, historySnapshot(config));
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=1"));
                assertEquals("FINALIZED", queryString(connection,
                        "select phase from customer_directory_migration_state where id=1"));
            }
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("V68 校验失败阻止成功记录，修复后按已完成阶段向前续迁")
    void resumesFailedBackfillForwardOnly() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67.1");
            Timestamp original901 = Timestamp.valueOf("2024-03-04 05:06:07.890");
            Timestamp original902 = Timestamp.valueOf("2024-03-04 05:06:08.123");
            try (Connection connection = connect(config)) {
                execute(connection,
                        "insert into customer(id,name,customer_type,updated_at) values "
                                + "(901,'阿明','ENTERPRISE','2024-03-04 05:06:07.890'),"
                                + "(902,'张三','ORDINARY','2024-03-04 05:06:08.123')");
                // 模拟上次迁移已建列并留下不完整数据：901 已填但键错误，902 仍缺失。
                execute(connection,
                        "create table customer_directory_migration_state ("
                                + "id int not null primary key, phase varchar(32) not null, "
                                + "recorded_at datetime(3) not null default current_timestamp(3), "
                                + "note varchar(500) null) engine=InnoDB");
                execute(connection,
                        "insert into customer_directory_migration_state(id,phase) values(1,'PREPARED')");
                execute(connection,
                        "alter table customer add column directory_group tinyint unsigned null after name");
                execute(connection,
                        "alter table customer add column directory_key varbinary(768) null after directory_group");
                execute(connection,
                        "alter table customer add column directory_name_bytes varbinary(512) "
                                + "generated always as (cast(name as binary)) stored after directory_key");
                execute(connection,
                        "update customer set directory_group=0, directory_key='WRONG', "
                                + "updated_at=updated_at where id=901");
            }

            FlywayException failure = assertThrows(FlywayException.class,
                    () -> migrateTo(config, "68"));
            assertTrue(failureMessages(failure).contains("客户目录排序键全量重算不一致"),
                    "迁移须报告全量重算不一致：" + failureMessages(failure));
            CustomerDirectoryReadiness incomplete = readiness(config);
            assertThrows(IllegalStateException.class, incomplete::afterPropertiesSet);

            try (Connection connection = connect(config)) {
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=1"));
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=0"));
                assertEquals("VALIDATE", queryString(connection,
                        "select phase from customer_directory_migration_state where id=1"));
                Map<String, Object> wrong = connectionRow(connection, 901);
                assertEquals("57524F4E47", wrong.get("key_hex"));
                assertEquals(original901, wrong.get("updated_at"));
                // 缺失行已向前补齐且保留原 updated_at。
                CustomerDirectoryKeys.Key expected902 = CustomerDirectoryKeys.of("张三");
                Map<String, Object> filled = connectionRow(connection, 902);
                assertEquals(expected902.group(), ((Number) filled.get("grp")).intValue());
                assertEquals(HexFormat.of().withUpperCase().formatHex(expected902.key()), filled.get("key_hex"));
                assertEquals(original902, filled.get("updated_at"));

                // 修复失败记录（仅目录列，不改变业务时间），再清理失败历史并向前完成。
                CustomerDirectoryKeys.Key expected901 = CustomerDirectoryKeys.of("阿明");
                try (PreparedStatement fix = connection.prepareStatement(
                        "update customer set directory_group=?, directory_key=?, "
                                + "updated_at=updated_at where id=901")) {
                    fix.setInt(1, expected901.group());
                    fix.setBytes(2, expected901.key());
                    fix.executeUpdate();
                }
            }
            flyway(config, "68").repair();
            var resumed = migrateToResult(config, "68");
            assertEquals(1, resumed.migrationsExecuted);
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=1"));
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=0"));
                assertEquals("FINALIZED", queryString(connection,
                        "select phase from customer_directory_migration_state where id=1"));
                assertEquals(original901, connectionRow(connection, 901).get("updated_at"));
                assertEquals(original902, connectionRow(connection, 902).get("updated_at"));
            }
            readiness(config).afterPropertiesSet();
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("非法名称在基线之前阻断，修正后可向前续迁成功")
    void resumesAfterInvalidNameFix() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67.1");
            Timestamp original = Timestamp.valueOf("2024-07-08 09:10:11.123");
            try (Connection connection = connect(config)) {
                execute(connection,
                        "insert into customer(id,name,customer_type,updated_at) values "
                                + "(901,'   ','ENTERPRISE','2024-07-08 09:10:11.123')");
            }

            FlywayException failure = assertThrows(FlywayException.class,
                    () -> migrateTo(config, "68"));
            assertTrue(failureMessages(failure).contains("存在无法生成目录排序键"),
                    "迁移须在记录基线前校验名称：" + failureMessages(failure));
            try (Connection connection = connect(config)) {
                assertEquals(0, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=1"));
                assertEquals("PREPARED", queryString(connection,
                        "select phase from customer_directory_migration_state where id=1"));
                assertNull(queryString(connection,
                        "select note from customer_directory_migration_state where id=1"));
                assertEquals("   ", queryString(connection,
                        "select name from customer where id=901"));
            }

            try (Connection connection = connect(config)) {
                execute(connection,
                        "update customer set name='修正客户', updated_at=updated_at where id=901");
            }
            flyway(config, "68").repair();
            var resumed = migrateToResult(config, "68");
            assertEquals(1, resumed.migrationsExecuted);
            CustomerDirectoryKeys.Key expected = CustomerDirectoryKeys.of("修正客户");
            try (Connection connection = connect(config)) {
                assertEquals(1, queryInt(connection,
                        "select count(*) from flyway_schema_history where version='68' and success=1"));
                assertEquals("FINALIZED", queryString(connection,
                        "select phase from customer_directory_migration_state where id=1"));
                assertFalse(queryString(connection,
                        "select note from customer_directory_migration_state where id=1").isBlank());
                Map<String, Object> row = connectionRow(connection, 901);
                assertEquals(expected.group(), ((Number) row.get("grp")).intValue());
                assertEquals(HexFormat.of().withUpperCase().formatHex(expected.key()),
                        row.get("key_hex"));
                assertEquals(original, row.get("updated_at"));
            }
            readiness(config).afterPropertiesSet();
        } finally {
            dropSchema(config);
        }
    }

    @Test
    @DisplayName("只读启动检查在约束或索引缺失时阻止开放，修复后恢复就绪")
    void rejectsIncompleteDirectorySchemaAtStartup() throws Exception {
        Config config = Config.require();
        try {
            recreateSchema(config);
            migrateTo(config, "48");
            runOrganizationPreflight(config);
            migrateTo(config, "67.1");
            try (Connection connection = connect(config)) {
                execute(connection,
                        "insert into customer(id,name,customer_type) values (901,'张三','ENTERPRISE')");
            }
            migrateTo(config, "68");
            readiness(config).afterPropertiesSet();

            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer drop check ck_customer_directory_key");
            }
            IllegalStateException constraintFailure = assertThrows(IllegalStateException.class,
                    () -> readiness(config).afterPropertiesSet());
            assertTrue(constraintFailure.getMessage().contains("CHECK 未启用"));
            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer add constraint ck_customer_directory_key "
                                + "check (octet_length(directory_key) between 1 and 768)");
            }
            readiness(config).afterPropertiesSet();

            try (Connection connection = connect(config)) {
                execute(connection, "alter table customer drop index idx_customer_directory");
            }
            IllegalStateException indexMissing = assertThrows(IllegalStateException.class,
                    () -> readiness(config).afterPropertiesSet());
            assertTrue(indexMissing.getMessage().contains("索引列序不完整"));
            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer add index idx_customer_directory "
                                + "(directory_group, directory_key(32), directory_name_bytes, id)");
            }
            IllegalStateException prefixFailure = assertThrows(IllegalStateException.class,
                    () -> readiness(config).afterPropertiesSet());
            assertTrue(prefixFailure.getMessage().contains("索引含前缀"));
            try (Connection connection = connect(config)) {
                execute(connection, "alter table customer drop index idx_customer_directory");
                execute(connection,
                        "alter table customer add index idx_customer_directory "
                                + "(directory_group, directory_key, directory_name_bytes, id)");
            }
            readiness(config).afterPropertiesSet();

            try (Connection connection = connect(config)) {
                execute(connection, "alter table customer modify directory_key varbinary(768) null");
            }
            IllegalStateException nullableFailure = assertThrows(IllegalStateException.class,
                    () -> readiness(config).afterPropertiesSet());
            assertTrue(nullableFailure.getMessage().contains("非空约束未就绪"));
            try (Connection connection = connect(config)) {
                execute(connection, "alter table customer modify directory_key varbinary(768) not null");
            }
            readiness(config).afterPropertiesSet();

            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer alter check ck_customer_directory_key not enforced");
            }
            IllegalStateException checkFailure = assertThrows(IllegalStateException.class,
                    () -> readiness(config).afterPropertiesSet());
            assertTrue(checkFailure.getMessage().contains("CHECK 未启用"));
            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer alter check ck_customer_directory_key enforced");
            }
            readiness(config).afterPropertiesSet();

            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer modify directory_group int not null");
            }
            IllegalStateException typeFailure = assertThrows(IllegalStateException.class,
                    () -> readiness(config).afterPropertiesSet());
            assertTrue(typeFailure.getMessage().contains("列类型"));
            try (Connection connection = connect(config)) {
                execute(connection,
                        "alter table customer modify directory_group tinyint unsigned not null");
            }
            readiness(config).afterPropertiesSet();
        } finally {
            dropSchema(config);
        }
    }

    private static CustomerDirectoryReadiness readiness(Config config) {
        var dataSource = new DriverManagerDataSource(schemaUrl(config), config.user, config.password);
        return new CustomerDirectoryReadiness(new JdbcTemplate(dataSource));
    }

    private static void assertChecksReject(Connection connection, String sql, int errorCode) {
        SQLException failure = assertThrows(SQLException.class, () -> execute(connection, sql));
        assertEquals(errorCode, failure.getErrorCode(), failure.getMessage());
    }

    private static String columnFact(Connection connection, String column) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_type,is_nullable from information_schema.columns "
                        + "where table_schema=? and table_name='customer' and column_name=?")) {
            statement.setString(1, SCHEMA);
            statement.setString(2, column);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next(), "缺少列 " + column);
                return result.getString(1) + "|" + result.getString(2);
            }
        }
    }

    private static String columnType(Connection connection, String column) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_type from information_schema.columns "
                        + "where table_schema=? and table_name='customer' and column_name=?")) {
            statement.setString(1, SCHEMA);
            statement.setString(2, column);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next(), "缺少列 " + column);
                return result.getString(1);
            }
        }
    }

    private static Map<String, Object> connectionRow(Connection connection, long id) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "select directory_group, hex(directory_key), hex(directory_name_bytes), updated_at "
                        + "from customer where id=?")) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next(), "缺少客户 " + id);
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("grp", result.getInt(1));
                row.put("key_hex", result.getString(2));
                row.put("name_hex", result.getString(3));
                row.put("updated_at", result.getTimestamp(4));
                return row;
            }
        }
    }

    private static List<String> businessSnapshot(Config config) throws SQLException {
        List<String> rows = new ArrayList<>();
        try (Connection connection = connect(config);
             Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select id,name,customer_type,contact_name,contact_phone,address,notes,"
                             + "membership_expires_on,benefits_returned_amount,"
                             + "activity_participation_count,no_win_count,source_order_at,"
                             + "created_at,updated_at from customer order by id")) {
            while (result.next()) {
                StringBuilder row = new StringBuilder();
                for (int i = 1; i <= 14; i++) {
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
                     "select id,customer_id,user_id,can_view_contact,can_view_address,can_view_notes,"
                             + "can_view_membership,can_view_activity_participation_count,"
                             + "can_view_no_win_count,granted_by,revoke_at from customer_user order by id")) {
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

    private static List<String> historySnapshot(Config config) throws SQLException {
        List<String> rows = new ArrayList<>();
        try (Connection connection = connect(config);
             Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select installed_rank,version,checksum,success,installed_on "
                             + "from flyway_schema_history order by installed_rank")) {
            while (result.next()) {
                rows.add(result.getInt(1) + "|" + result.getString(2) + "|"
                        + result.getObject(3) + "|" + result.getBoolean(4) + "|"
                        + result.getTimestamp(5));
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

    private static String failureMessages(Throwable failure) {
        StringBuilder messages = new StringBuilder();
        Throwable current = failure;
        while (current != null) {
            if (current.getMessage() != null) {
                messages.append(current.getMessage()).append('\n');
            }
            current = current.getCause();
        }
        return messages.toString();
    }

    private static void runOrganizationPreflight(Config config) throws Exception {
        Path root = Path.of(System.getProperty("user.dir")).toAbsolutePath();
        if (root.getFileName().toString().equals("pandora_server")) {
            root = root.getParent();
        }
        Path decisions = Files.createTempFile("customer-directory-decisions-", ".json");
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

    @Test
    @DisplayName("V70：旧值 ORDINARY 单向迁移为 PERSONAL，updated_at 不变，旧值写入被 CHECK 拒绝")
    void personalTypeMigrationRewritesOrdinaryAndRejectsOldValue() throws Exception {
        Config config = Config.require();
        recreateSchema(config);
        migrateTo(config, "48");
        runOrganizationPreflight(config);
        migrateTo(config, "67.1");
        try (Connection connection = connect(config)) {
            execute(connection,
                    "insert into customer(id,name,customer_type,updated_at) values "
                            + "(901,'个人客户','ORDINARY','2024-05-06 07:08:09.123')");
        }

        migrateTo(config, null);

        try (Connection connection = connect(config)) {
            assertEquals("PERSONAL",
                    queryString(connection, "select customer_type from customer where id=901"));
            assertEquals("2024-05-06 07:08:09.123",
                    queryTimestamp(connection, "select updated_at from customer where id=901").toString());
            assertThrows(SQLException.class, () -> execute(connection,
                    "insert into customer(id,name,customer_type) values (902,'旧值客户','ORDINARY')"));
        }
    }

}
