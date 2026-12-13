package com.pandora.server.tests.NotificationTest;

import com.pandora.server.tests.shared.TestDatabaseFixtures;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.*;
import java.util.*;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
public class NotificationMigrationMysqlTest {
    @Test void notificationEligibilityDerivationAddsNoColumnOrMigration() throws Exception {
        java.nio.file.Path dir=java.nio.file.Path.of("src/resources/db/migration");
        List<String> scripts;
        try(var files=java.nio.file.Files.walk(dir)) {
            scripts=files.filter(p->p.toString().endsWith(".sql")).map(p->p.getFileName().toString()).toList();
        }
        for(String name:scripts) {
            String sql=java.nio.file.Files.readString(dir.resolve(name)).toLowerCase();
            assertFalse(sql.contains("delivery_active"),"不新增 delivery_active 资格列");
            assertFalse(sql.contains("notification_user")&&sql.contains("eligible"),"不新增资格索引列");
        }
    }
    @Test void upgradesExistingTasksAndNotificationsWithoutBackfillAndEnforcesUniqueKeys() throws Exception {
        String schema=TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"),schema);
        String server="jdbc:mysql://"+System.getenv().getOrDefault("DB_HOST","localhost")+":"
                +System.getenv().getOrDefault("DB_PORT","3306")+"/";
        String options="?sslMode=DISABLED&allowPublicKeyRetrieval=true";
        String user=System.getenv().getOrDefault("DB_USER","root"), password=System.getenv().getOrDefault("DB_PASSWORD","");
        try(Connection admin=DriverManager.getConnection(server+options,user,password);Statement sql=admin.createStatement()) {
            sql.execute("drop database if exists "+schema);
            sql.execute("create database "+schema+" character set utf8mb4");
            String url=server+schema+options;
            try {
                migrate(url,user,password,"38");
                try(Connection connection=DriverManager.getConnection(url,user,password);Statement rows=connection.createStatement()) {
                    rows.executeUpdate("insert into task(name,detail,creator_id,start_time,end_time,completed_time,status,created_time,disabled,all_day,effective_end_time) values "
                            +"('pending','original',7,'2026-11-01 00:00:00','2026-11-03 00:00:00',null,'PENDING_REVIEW','2026-10-30 00:00:00',0,0,'2026-11-03 00:00:00'),"
                            +"('closed','history',8,'2026-10-01 00:00:00','2026-10-03 00:00:00','2026-10-02 00:00:00','CLOSED','2026-09-30 00:00:00',0,0,'2026-10-03 00:00:00')");
                    var before=snapshot(rows);
                    migrate(url,user,password,"39");
                    assertEquals(before,snapshot(rows));
                    assertEquals(0,count(rows,"select count(*) from notification"));
                    assertEquals(0,count(rows,"select count(*) from task where notification_revision<>0 or active_request_notification_id is not null"));
                    rows.executeUpdate("insert into notification(event_type,target_id,target_type,occurred_at,actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,task_revision,resolution_state,created_at) "
                            +"values ('TASK_REVIEW_REQUESTED',1,'TASK',now(3),7,'actor','title','body','task',1,'OPEN',now(3))");
                    rows.executeUpdate("insert into notification_user(notification_id,user_id,delivered_at,read_at) values(1,9,now(3),'2026-11-03 00:00:00.123')");
                    migrate(url,user,password,"40");
                    migrate(url,user,password,"41");
                    assertEquals(before,snapshot(rows));
                    assertEquals(1,count(rows,"select count(*) from notification_user where deleted_at is null"));
                    assertEquals(1,count(rows,"select count(*) from notification where id=1 and resolution_state='OPEN' and comment_id is null"));
                    assertEquals(1,count(rows,"select count(*) from notification_user where notification_id=1 and user_id=9 and read_at='2026-11-03 00:00:00.123'"));
                    assertEquals(1062,assertThrows(SQLException.class,()->rows.executeUpdate("insert into notification_user(notification_id,user_id,delivered_at) values(1,9,now(3))")).getErrorCode());
                    String comment="insert into notification(event_type,target_id,target_type,occurred_at,actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,task_revision,resolution_state,created_at,comment_id) "
                            +"values ('TASK_COMMENT_CREATED',1,'TASK',now(3),7,'actor','title','body','task',99,'NOT_REQUIRED',now(3),99)";
                    rows.executeUpdate(comment);
                    assertEquals(1062,assertThrows(SQLException.class,()->rows.executeUpdate(comment)).getErrorCode());
                    rows.executeUpdate(comment.replace("'TASK_COMMENT_CREATED'","'JOURNAL_COMMENT_CREATED'").replace("'TASK'","'JOURNAL'"));
                    assertEquals(3819,assertThrows(SQLException.class,()->rows.executeUpdate(comment.replace("'TASK'","'JOURNAL'").replace("99,'NOT_REQUIRED'","100,'NOT_REQUIRED'"))).getErrorCode());
                }
            } finally {sql.execute("drop database if exists "+schema);}
        }
    }
    @Test void V67_1AllowsCustomerLiaisonNotificationTargetAndEvents() throws Exception {
        String schema=TestDatabaseFixtures.migrationDatabaseName();
        assertNotEquals(System.getenv("TEST_DB_NAME"),schema);
        String server="jdbc:mysql://"+System.getenv().getOrDefault("DB_HOST","localhost")+":"
                +System.getenv().getOrDefault("DB_PORT","3306")+"/";
        String options="?sslMode=DISABLED&allowPublicKeyRetrieval=true";
        String user=System.getenv().getOrDefault("DB_USER","root");
        String password=System.getenv().getOrDefault("DB_PASSWORD","");
        try(Connection admin=DriverManager.getConnection(server+options,user,password);
            Statement sql=admin.createStatement()) {
            sql.execute("drop database if exists "+schema);
            sql.execute("create database "+schema+" character set utf8mb4");
            String url=server+schema+options;
            try {
                // V49 的组织事实门禁必须由正式离线预检脚本满足；先停在 V48，
                // 空裁决只作用于本测试专用临时 schema，再继续到 V67.1。
                migrate(url,user,password,"48");
                runOrganizationPreflight(schema,user,password);
                migrate(url,user,password,"67.1");
                try(Connection connection=DriverManager.getConnection(url,user,password)) {
                    connection.setAutoCommit(true);
                    try(Statement rows=connection.createStatement()) {
                        String insert = "insert into notification(event_type,target_id,target_type,occurred_at,"
                                + "actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,"
                                + "task_revision,resolution_state,created_at) "
                                + "values ('%s',%d,'%s',now(3),7,'actor','title','body','target',0,'%s',now(3))";
                        for(String[] event: new String[][]{
                                {"CUSTOMER_LIAISON_REQUESTED","OPEN"},
                                {"CUSTOMER_LIAISON_APPROVED","NOT_REQUIRED"},
                                {"CUSTOMER_LIAISON_REJECTED","NOT_REQUIRED"}}) {
                            rows.executeUpdate(String.format(insert, event[0], 1,
                                    "CUSTOMER_LIAISON", event[1]));
                        }
                        assertNotEquals(0, assertThrows(SQLException.class, () ->
                                rows.executeUpdate(String.format(insert,
                                        "CUSTOMER_LIAISON_REQUESTED", 2, "TASK", "OPEN")))
                                .getErrorCode());
                        SQLException wrongTarget = assertThrows(SQLException.class, () ->
                                rows.executeUpdate(String.format(insert,
                                        "CUSTOMER_LIAISON_APPROVED", 2, "TASK", "NOT_REQUIRED")));
                        assertEquals(3819, wrongTarget.getErrorCode());
                        assertTrue(wrongTarget.getMessage().contains("ck_notification_target_event"));
                        rows.executeUpdate(String.format(insert, "TASK_ASSIGNED", 2,
                                "TASK", "NOT_REQUIRED"));
                        assertNotEquals(0, assertThrows(SQLException.class, () ->
                                rows.executeUpdate(String.format(insert,
                                        "TASK_ASSIGNED", 2, "CUSTOMER_LIAISON", "NOT_REQUIRED")))
                                .getErrorCode());
                        rows.executeUpdate("insert into notification(event_type,target_id,target_type,"
                                + "occurred_at,actor_id,actor_name_snapshot,title,body_summary,"
                                + "target_name_snapshot,task_revision,resolution_state,created_at,comment_id) "
                                + "values ('JOURNAL_COMMENT_CREATED',3,'JOURNAL',now(3),7,'actor',"
                                + "'title','body','target',0,'NOT_REQUIRED',now(3),9)");
                    }
                }
            } finally {sql.execute("drop database if exists "+schema);}
        }
    }

    /** 正式离线预检：空库也要先建立裁决状态，V49 才能前向执行。 */
    private static void runOrganizationPreflight(
            String schema,String user,String password) throws Exception {
        Path root=Path.of(System.getProperty("user.dir")).toAbsolutePath();
        if(root.getFileName().toString().equals("pandora_server")) root=root.getParent();
        Path decisions=Files.createTempFile("notification-decisions-", ".json");
        Files.writeString(decisions,"{}",StandardCharsets.UTF_8);
        try {
            ProcessBuilder builder=new ProcessBuilder(
                    System.getenv().getOrDefault("PYTHON","python"),
                    root.resolve("pandora_server/scripts/legacy-affiliation-preflight.py").toString(),
                    "--decisions",decisions.toString());
            builder.environment().put("DB_HOST",
                    System.getenv().getOrDefault("DB_HOST","localhost"));
            builder.environment().put("DB_PORT",
                    System.getenv().getOrDefault("DB_PORT","3306"));
            builder.environment().put("DB_USER",user);
            builder.environment().put("DB_PASSWORD",password);
            builder.environment().put("DB_NAME",schema);
            builder.redirectErrorStream(true);
            Process process=builder.start();
            String output=new String(process.getInputStream().readAllBytes(),StandardCharsets.UTF_8);
            int code=process.waitFor();
            assertEquals(0,code,"组织离线预检失败："+output);
        } finally {
            Files.deleteIfExists(decisions);
        }
    }

    private static void migrate(String url,String user,String password,String target) {
        Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target(target).load().migrate();
    }
    private static int count(Statement sql,String query) throws SQLException {
        try(ResultSet r=sql.executeQuery(query)){assertTrue(r.next());return r.getInt(1);}
    }
    private static List<List<String>> snapshot(Statement sql) throws SQLException {
        var result=new ArrayList<List<String>>();
        try(ResultSet r=sql.executeQuery("select id,name,detail,creator_id,start_time,end_time,completed_time,status,created_time,disabled,all_day,effective_end_time from task order by id")) {
            while(r.next()) {var row=new ArrayList<String>();for(int i=1;i<=12;i++)row.add(r.getString(i));result.add(row);}
        }
        return result;
    }
}
