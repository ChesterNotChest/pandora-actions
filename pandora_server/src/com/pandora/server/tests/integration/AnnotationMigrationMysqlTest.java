package com.pandora.server.tests.integration;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import java.sql.*;
import static org.junit.jupiter.api.Assertions.*;

/** 先迁移已发布 V26 并写旧数据，再验证新增迁移，不以空库成功替代升级证据。 */
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST", matches="true")
class AnnotationMigrationMysqlTest {
    @Test void existingDuplicateNamesBlockUpgradeWithoutChangingTags() throws Exception {
        // CI 数据库账号只对 TestDatabaseFixtures 指定的迁移库有权限；
        // 临机库名会被 MySQL 拒绝，且无法在不改数据库授权的条件下建立。
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        assertTrue(schema.matches("pandora_test_[A-Za-z0-9_]+"));
        String host = System.getenv().getOrDefault("DB_HOST", "localhost");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        String server = "jdbc:mysql://" + host + ":" + port + "/";
        String options = "?sslMode=DISABLED&allowPublicKeyRetrieval=true";
        try (Connection admin = DriverManager.getConnection(server + options, user, password);
             Statement statement = admin.createStatement()) {
            statement.execute("drop database if exists " + schema);
            statement.execute("create database " + schema + " character set utf8mb4");
            String url = server + schema + options;
            try {
                Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("28").load().migrate();
                try (Connection connection = DriverManager.getConnection(url,user,password); Statement sql = connection.createStatement()) {
                    sql.executeUpdate("insert into tag(content,color_tag_HEX,disabled) values('duplicate','#112233',false),('duplicate','#445566',false)");
                }
                assertThrows(org.flywaydb.core.api.FlywayException.class,
                        () -> Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").load().migrate());
                try (Connection connection = DriverManager.getConnection(url,user,password); Statement sql = connection.createStatement();
                     ResultSet rows = sql.executeQuery("select count(*) from tag where content='duplicate' and disabled=false")) {
                    assertTrue(rows.next()); assertEquals(2, rows.getInt(1));
                }
            } finally { statement.execute("drop database if exists " + schema); }
        }
    }
    @Test void upgradeFromV26PreservesTaskAndJournal() throws Exception {
        // CI 数据库账号只对 TestDatabaseFixtures 指定的迁移库有权限；
        // 临机库名会被 MySQL 拒绝，且无法在不改数据库授权的条件下建立。
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        assertTrue(schema.matches("pandora_test_[A-Za-z0-9_]+"));
        String host = System.getenv().getOrDefault("DB_HOST", "localhost");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        String server = "jdbc:mysql://" + host + ":" + port + "/";
        String options = "?connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        try (Connection admin = DriverManager.getConnection(server + options, user, password);
             Statement statement = admin.createStatement()) {
            statement.execute("drop database if exists " + schema);
            statement.execute("create database " + schema + " character set utf8mb4");
            String url = server + schema + options;
            try {
                Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("26").load().migrate();
                try (Connection connection = DriverManager.getConnection(url,user,password); Statement sql = connection.createStatement()) {
                    sql.executeUpdate("insert into journal(id,content,creator_id,business_date,disabled) values(900001,'old journal',900001,'2026-10-21',false)");
                    sql.executeUpdate("insert into task(id,name,creator_id,start_time,end_time,status,created_time,disabled) values(900001,'old task',900001,'2026-10-01','2026-11-01','IN_PROGRESS','2026-10-01',false)");
                }
                Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("28").load().migrate();
                try (Connection connection = DriverManager.getConnection(url,user,password); Statement sql = connection.createStatement()) {
                    try (ResultSet rows = sql.executeQuery("select content from journal where id=900001")) {
                        assertTrue(rows.next()); assertEquals("old journal",rows.getString(1));
                    }
                    try (ResultSet rows = sql.executeQuery("select name,status from task where id=900001")) {
                        assertTrue(rows.next()); assertEquals("old task",rows.getString(1)); assertEquals("IN_PROGRESS",rows.getString(2));
                    }
                    for (String table : new String[]{"comment","tag","tag_target"}) {
                        try (ResultSet rows = sql.executeQuery("select count(*) from " + table)) {
                            assertTrue(rows.next()); assertEquals(0,rows.getInt(1));
                        }
                    }
                    try (ResultSet rows = sql.executeQuery("select count(*) from flyway_schema_history where version in ('27','28') and success=1")) {
                        assertTrue(rows.next()); assertEquals(2,rows.getInt(1));
                    }
                }
            } finally { statement.execute("drop database if exists " + schema); }
        }
    }
}
