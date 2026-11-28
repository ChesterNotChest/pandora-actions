package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.tests.shared.TestDatabaseFixtures;

import java.sql.*;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
public class AuditSnapshotMigrationMysqlTest {
    @Test void preservesRecordAndEntryTruncationWhenUpgradingHistoricalDetails() throws Exception {
        String schema = TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"), schema);
        String server = "jdbc:mysql://" + System.getenv().getOrDefault("DB_HOST", "localhost") + ":"
                + System.getenv().getOrDefault("DB_PORT", "3306") + "/";
        String options = "?sslMode=DISABLED&allowPublicKeyRetrieval=true";
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        try (Connection admin = DriverManager.getConnection(server + options, user, password);
             Statement sql = admin.createStatement()) {
            sql.execute("create database " + schema + " character set utf8mb4");
            String url = server + schema + options;
            try {
                Flyway.configure().dataSource(url, user, password).locations("classpath:db/migration")
                        .target("42").load().migrate();
                try (Connection connection = DriverManager.getConnection(url, user, password);
                     PreparedStatement insert = connection.prepareStatement("insert into business_audit_log "
                             + "(occurred_at,actor_user_id,actor_name,actor_position,action_code,target_type,target_id,details,details_truncated) "
                             + "values(now(3),1,'actor','管理员','TAG_UPDATE','TAG',1,?,?)")) {
                    String[] details = {"[{\"key\":\"name\",\"value\":\"record-cut\"}]",
                            "[{\"key\":\"name\",\"value\":\"entry-cut\",\"truncated\":true}]",
                            "[{\"key\":\"name\",\"value\":\"complete\",\"truncated\":false}]", "[]", null};
                    for (int i = 0; i < details.length; i++) {
                        insert.setString(1, details[i]);
                        insert.setBoolean(2, i == 0);
                        insert.executeUpdate();
                    }
                    Flyway.configure().dataSource(url, user, password).locations("classpath:db/migration")
                            .target("44").load().migrate();
                    try (Statement query = connection.createStatement();
                         ResultSet rows = query.executeQuery("select before_json,before_truncated,after_truncated,"
                                 + "JSON_UNQUOTE(JSON_EXTRACT(after_json,'$.name')) from business_audit_log order by id")) {
                        String[] names = {"record-cut", "entry-cut", "complete", null, null};
                        for (int i = 0; i < names.length; i++) {
                            assertTrue(rows.next());
                            assertEquals("{}", rows.getString(1));
                            assertFalse(rows.getBoolean(2));
                            assertEquals(i < 2, rows.getBoolean(3));
                            assertEquals(names[i], rows.getString(4));
                        }
                        assertFalse(rows.next());
                    }
                }
            } finally { sql.execute("drop database if exists " + schema); }
        }
    }
}
