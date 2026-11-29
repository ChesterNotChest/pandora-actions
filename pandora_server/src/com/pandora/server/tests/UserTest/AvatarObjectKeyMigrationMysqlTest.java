package com.pandora.server.tests.UserTest;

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
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** V53 的真实 MySQL 迁移：旧列退役、新列可空、旧测试引用不复制。 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AvatarObjectKeyMigrationMysqlTest {

    private static final String OPTIONS =
            "?sslMode=DISABLED&allowPublicKeyRetrieval=true"
                    + "&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true";

    @Test
    @DisplayName("空库与旧头像库迁移后只有可空 avatar_object_key")
    void freshAndLegacySchemasUseOnlyObjectKey() throws Exception {
        withSchema((schema, url, user, password) -> {
            migrateTo(url, user, password, "48");
            preflight(schema);
            migrateAll(url, user, password);
            try (Connection connection = DriverManager.getConnection(url, user, password)) {
                assertColumn(connection, schema, "avatar_object_key", "varchar(255)", "YES");
                assertEquals(0, count(connection,
                        "select count(*) from information_schema.columns "
                                + "where table_schema=? and table_name='app_user' "
                                + "and column_name='avatar_path'", schema));
                assertEquals(0, count(connection, "select count(*) from app_user"));
                execute(connection,
                        "insert into app_user(user_id,username,password_hash,real_name,"
                                + "position_name,avatar_object_key,status,created_at,updated_at) "
                                + "values (11,'fresh','hash','空头像','员工',NULL,'ENABLED',"
                                + "current_timestamp(3),current_timestamp(3))");
                assertNull(queryString(connection,
                        "select avatar_object_key from app_user where user_id=11"));
            }
        });
    }

    @Test
    @DisplayName("旧头像引用直接丢弃，不复制，其他用户字段与业务数据保留")
    void dropsLegacyReferencesWithoutCopying() throws Exception {
        withSchema((schema, url, user, password) -> {
            migrateTo(url, user, password, "48");
            preflight(schema);
            migrateTo(url, user, password, "52");
            try (Connection connection = DriverManager.getConnection(url, user, password)) {
                execute(connection,
                        "insert into app_user(user_id,username,password_hash,real_name,"
                                + "position_name,avatar_path,phone,mbti,status,created_at,updated_at) "
                                + "values (7,'legacy','hash','旧头像','员工',"
                                + "'avatars/7/00000000-0000-0000-0000-000000000001.png',"
                                + "'13800000000','ENFJ','ENABLED',current_timestamp(3),current_timestamp(3))");
                execute(connection,
                        "insert into tag(content,color_tag_HEX,disabled) "
                                + "values ('migration-sentinel','#123456',false)");
                assertEquals(1, count(connection,
                        "select count(*) from app_user where avatar_path is not null"));
            }
            migrateAll(url, user, password);
            try (Connection connection = DriverManager.getConnection(url, user, password)) {
                assertEquals(1, count(connection,
                        "select count(*) from flyway_schema_history where version='53' and success=1"));
                assertEquals(0, count(connection,
                        "select count(*) from information_schema.columns "
                                + "where table_schema=? and table_name='app_user' "
                                + "and column_name='avatar_path'", schema));
                assertEquals(1, count(connection,
                        "select count(*) from app_user where user_id=7 "
                                + "and avatar_object_key is null and phone='13800000000' "
                                + "and mbti='ENFJ' and real_name='旧头像'"));
                assertEquals(1, count(connection,
                        "select count(*) from tag where content='migration-sentinel' and disabled=false"));
            }
        });
    }

    private static void preflight(String schema) throws Exception {
        Path root = Path.of(System.getProperty("user.dir")).toAbsolutePath();
        if (root.getFileName().toString().equals("pandora_server")) {
            root = root.getParent();
        }
        Path decisions = Files.createTempFile("avatar-migration-decisions-", ".json");
        Files.writeString(decisions, "{}", StandardCharsets.UTF_8);
        try {
            ProcessBuilder builder = new ProcessBuilder(
                    System.getenv().getOrDefault("PYTHON", "python"),
                    root.resolve("pandora_server/scripts/legacy-affiliation-preflight.py").toString(),
                    "--decisions", decisions.toString());
            Map<String, String> env = builder.environment();
            env.put("DB_HOST", System.getenv().getOrDefault("DB_HOST", "localhost"));
            env.put("DB_PORT", System.getenv().getOrDefault("DB_PORT", "3306"));
            env.put("DB_USER", System.getenv().getOrDefault("DB_USER", "root"));
            env.put("DB_PASSWORD", System.getenv().getOrDefault("DB_PASSWORD", ""));
            env.put("DB_NAME", schema);
            builder.redirectErrorStream(true);
            Process process = builder.start();
            String output = new String(process.getInputStream().readAllBytes(),
                    StandardCharsets.UTF_8);
            int code = process.waitFor();
            if (code != 0) {
                throw new IllegalStateException("V49 preflight failed: " + output);
            }
        } finally {
            Files.deleteIfExists(decisions);
        }
    }

    private static void withSchema(SchemaAction action) throws Exception {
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
                action.run(schema, url, user, password);
            } finally {
                sql.execute("drop database if exists " + schema);
            }
        }
    }

    private static void migrateAll(String url, String user, String password) {
        Flyway.configure().dataSource(url, user, password)
                .locations("classpath:db/migration").target("53").load().migrate();
    }

    private static void migrateTo(String url, String user, String password, String target) {
        Flyway.configure().dataSource(url, user, password)
                .locations("classpath:db/migration").target(target).load().migrate();
    }

    private static void assertColumn(Connection connection, String schema, String name,
                                     String type, String nullable) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "select column_type,is_nullable from information_schema.columns "
                        + "where table_schema=? and table_name='app_user' and column_name=?")) {
            statement.setString(1, schema);
            statement.setString(2, name);
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next(), "missing column " + name);
                assertEquals(type, result.getString(1));
                assertEquals(nullable, result.getString(2));
            }
        }
    }

    private static int count(Connection connection, String sql, Object... args) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < args.length; i++) {
                statement.setObject(i + 1, args[i]);
            }
            try (ResultSet result = statement.executeQuery()) {
                assertTrue(result.next());
                return result.getInt(1);
            }
        }
    }

    private static String queryString(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement();
             ResultSet result = statement.executeQuery(sql)) {
            assertTrue(result.next());
            return result.getString(1);
        }
    }

    private static void execute(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.executeUpdate(sql);
        }
    }

    private static String server() {
        String host = System.getenv().getOrDefault("DB_HOST", "localhost");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        return "jdbc:mysql://" + host + ":" + port + "/";
    }

    @FunctionalInterface
    private interface SchemaAction {
        void run(String schema, String url, String user, String password) throws Exception;
    }
}
