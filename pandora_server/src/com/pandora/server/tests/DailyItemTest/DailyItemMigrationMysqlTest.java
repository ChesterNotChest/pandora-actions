package com.pandora.server.tests.DailyItemTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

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
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** V42 的真实 MySQL 结构、索引、可重放与不回填。 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class DailyItemMigrationMysqlTest {

    private static final String OPTIONS =
            "?sslMode=DISABLED&allowPublicKeyRetrieval=true"
                    + "&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true";

    @Test
    @DisplayName("V42 建立最小列集与 owner 范围索引，迁移可重放")
    void v42CreatesMinimalTableAndOwnerRangeIndex() throws Exception {
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"), schema);
        String server = server();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        try (Connection admin = DriverManager.getConnection(server + OPTIONS, user, password);
             Statement sql = admin.createStatement()) {
            sql.execute("drop database if exists " + schema);
            sql.execute("create database " + schema + " character set utf8mb4");
            String url = server + schema + OPTIONS;
            try {
                migrateTo(url, user, password, "42");
                try (Connection connection = DriverManager.getConnection(url, user, password)) {
                    List<Column> columns = columns(connection, schema);
                    assertEquals(List.of(
                                    "id", "owner_id", "content", "start_time",
                                    "created_at", "updated_at", "disabled"),
                            columns.stream().map(Column::name).toList());
                    Column content = columns.stream().filter(c -> c.name().equals("content")).findFirst().orElseThrow();
                    assertEquals("varchar(200)", content.type());
                    assertEquals("NO", content.nullable());
                    for (String time : List.of("start_time", "created_at", "updated_at")) {
                        Column column = columns.stream().filter(c -> c.name().equals(time)).findFirst().orElseThrow();
                        assertEquals("datetime(3)", column.type());
                        assertEquals("NO", column.nullable());
                    }
                    Column disabled = columns.stream().filter(c -> c.name().equals("disabled")).findFirst().orElseThrow();
                    assertEquals("tinyint(1)", disabled.type());
                    assertNotNull(disabled.defaultValue());
                    assertEquals("0", disabled.defaultValue());

                    assertEquals(List.of("owner_id", "disabled", "start_time", "id"),
                            indexColumns(connection, schema),
                            "owner 范围索引列顺序");
                    assertEquals(0, count(connection,
                            "select count(*) from information_schema.columns "
                                    + "where table_schema=? and table_name='daily_item' and column_name='end_time'",
                            schema));

                    migrateAll(url, user, password);
                    assertEquals(1, count(connection,
                            "select count(*) from flyway_schema_history "
                                    + "where version='42' and success=1"));
                }
            } finally {
                sql.execute("drop database if exists " + schema);
            }
        }
    }

    @Test
    @DisplayName("V42 只新增表，不修改既有哨兵行或回填")
    void v42LeavesExistingRowsUntouchedAndDoesNotBackfill() throws Exception {
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"), schema);
        String server = server();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        try (Connection admin = DriverManager.getConnection(server + OPTIONS, user, password);
             Statement sql = admin.createStatement()) {
            sql.execute("drop database if exists " + schema);
            sql.execute("create database " + schema + " character set utf8mb4");
            String url = server + schema + OPTIONS;
            try {
                migrateTo(url, user, password, "41");
                try (Connection connection = DriverManager.getConnection(url, user, password)) {
                    connection.createStatement().executeUpdate(
                            "insert into tag(content,color_tag_HEX,disabled) "
                                    + "values ('sentinel','#123456',false)");
                    List<List<String>> before = tagRows(connection);
                    List<String> schemaBefore = existingSchemaSnapshot(connection, schema);
                    migrateTo(url, user, password, "42");
                    assertEquals(before, tagRows(connection));
                    assertEquals(schemaBefore, existingSchemaSnapshot(connection, schema),
                            "V42 不得修改既有表的列或索引");
                    assertEquals(0, count(connection, "select count(*) from daily_item"));
                }
            } finally {
                sql.execute("drop database if exists " + schema);
            }
        }
    }

    @Test
    @DisplayName("V45 将旧事项结束时间回填为开始时间并设为非空")
    void v45BackfillsExistingItems() throws Exception {
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"), schema);
        String server = server();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        try (Connection admin = DriverManager.getConnection(server + OPTIONS, user, password);
             Statement sql = admin.createStatement()) {
            sql.execute("create database " + schema + " character set utf8mb4");
            String url = server + schema + OPTIONS;
            try {
                migrateTo(url, user, password, "44");
                try (Connection connection = DriverManager.getConnection(url, user, password)) {
                    connection.createStatement().executeUpdate("insert into daily_item (owner_id, content, start_time, created_at, updated_at, disabled) values (7, 'old', '2026-11-05 14:30:00.000', '2026-11-05 00:00:00.000', '2026-11-05 00:00:00.000', false)");
                    migrateAll(url, user, password);
                    assertEquals(1, count(connection, "select count(*) from daily_item where end_time = start_time"));
                    Column end = columns(connection, schema).stream().filter(c -> c.name().equals("end_time")).findFirst().orElseThrow();
                    assertEquals("NO", end.nullable());
                }
            } finally {
                sql.execute("drop database if exists " + schema);
            }
        }
    }

    @Test
    @DisplayName("V45 每日事项与 V46 任务版本依次升级且可重放")
    void v46TaskHistoryFollowsDailyItemMigration() throws Exception {
        String schema=TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"),schema);
        String user=System.getenv().getOrDefault("DB_USER","root");
        String password=System.getenv().getOrDefault("DB_PASSWORD","");
        try(Connection admin=DriverManager.getConnection(server()+OPTIONS,user,password); Statement sql=admin.createStatement()) {
            sql.execute("create database "+schema+" character set utf8mb4");
            String url=server()+schema+OPTIONS;
            try {
                migrateTo(url,user,password,"45");
                try(Connection connection=DriverManager.getConnection(url,user,password)) {
                    connection.createStatement().executeUpdate("insert into daily_item(owner_id,content,start_time,end_time,created_at,updated_at,disabled) values(7,'migration-sentinel','2026-11-05 00:00:00','2026-11-06 00:00:00','2026-11-05 00:00:00','2026-11-05 00:00:00',false)");
                    migrateTo(url,user,password,"46");
                    migrateAll(url,user,password);
                    assertEquals(2,count(connection,"select count(*) from flyway_schema_history where version in ('45','46') and success=1"));
                    assertEquals(1,count(connection,"select count(*) from daily_item where content='migration-sentinel' and end_time>start_time"));
                    assertEquals(0,count(connection,"select count(*) from task_version"));
                }
            } finally { sql.execute("drop database if exists "+schema); }
        }
    }

    private static String server() {
        String host = System.getenv().getOrDefault("DB_HOST", "localhost");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        return "jdbc:mysql://" + host + ":" + port + "/";
    }

    private static void migrateAll(String url, String user, String password) {
        Flyway.configure().dataSource(url, user, password)
                .locations("classpath:db/migration").target("46").load().migrate();
    }

    private static void migrateTo(String url, String user, String password, String target) {
        Flyway.configure().dataSource(url, user, password)
                .locations("classpath:db/migration").target(target).load().migrate();
    }

    private static List<Column> columns(Connection connection, String schema) throws SQLException {
        List<Column> columns = new ArrayList<>();
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_name,column_type,is_nullable,column_default "
                        + "from information_schema.columns "
                        + "where table_schema=? and table_name='daily_item' "
                        + "order by ordinal_position")) {
            statement.setString(1, schema);
            try (ResultSet result = statement.executeQuery()) {
                while (result.next()) {
                    columns.add(new Column(
                            result.getString(1), result.getString(2),
                            result.getString(3), result.getString(4)));
                }
            }
        }
        return columns;
    }

    private static List<String> indexColumns(Connection connection, String schema) throws SQLException {
        List<String> columns = new ArrayList<>();
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_name from information_schema.statistics "
                        + "where table_schema=? and table_name='daily_item' "
                        + "and index_name='ix_daily_item_owner_range' "
                        + "order by seq_in_index")) {
            statement.setString(1, schema);
            try (ResultSet result = statement.executeQuery()) {
                while (result.next()) {
                    columns.add(result.getString(1));
                }
            }
        }
        return columns;
    }

    private static List<List<String>> tagRows(Connection connection) throws SQLException {
        List<List<String>> rows = new ArrayList<>();
        try (Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(
                     "select content,color_tag_HEX,disabled from tag order by tag_id")) {
            while (result.next()) {
                rows.add(List.of(
                        result.getString(1), result.getString(2), result.getString(3)));
            }
        }
        return rows;
    }

    private static List<String> existingSchemaSnapshot(Connection connection, String schema) throws SQLException {
        List<String> snapshot = new ArrayList<>();
        for (String query : List.of(
                "select table_name,column_name,ordinal_position,column_type,is_nullable,column_default,extra "
                        + "from information_schema.columns where table_schema=? and table_name<>'daily_item' "
                        + "order by table_name,ordinal_position",
                "select table_name,index_name,non_unique,seq_in_index,column_name,sub_part,index_type "
                        + "from information_schema.statistics where table_schema=? and table_name<>'daily_item' "
                        + "order by table_name,index_name,seq_in_index")) {
            try (PreparedStatement statement = connection.prepareStatement(query)) {
                statement.setString(1, schema);
                try (ResultSet result = statement.executeQuery()) {
                    while (result.next()) {
                        List<String> row = new ArrayList<>();
                        for (int column = 1; column <= result.getMetaData().getColumnCount(); column++) {
                            row.add(java.util.Objects.toString(result.getString(column), "<null>"));
                        }
                        snapshot.add(String.join("|", row));
                    }
                }
            }
        }
        return snapshot;
    }

    private static int count(Connection connection, String query, Object... args) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(query)) {
            for (int i = 0; i < args.length; i++) {
                statement.setObject(i + 1, args[i]);
            }
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getInt(1);
            }
        }
    }

    private record Column(String name, String type, String nullable, String defaultValue) {
    }
}
