package com.pandora.server.tests;

import java.sql.*;
import java.util.*;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
class NotificationMigrationMysqlTest {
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
                    // V51：新增收件有效列。既有行默认有效且读态不变；新插入默认有效；重复执行不重写。
                    migrate(url,user,password,"51");
                    assertEquals(1,count(rows,"select count(*) from notification_user where notification_id=1 and user_id=9 "
                            +"and delivery_active=1 and read_at='2026-11-03 00:00:00.123' and deleted_at is null"));
                    rows.executeUpdate("insert into notification_user(notification_id,user_id,delivered_at) values(2,10,now(3))");
                    assertEquals(1,count(rows,"select count(*) from notification_user where notification_id=2 and user_id=10 and delivery_active=1"));
                    String beforeV51=deliverySnapshot(rows);
                    migrate(url,user,password,"51");
                    assertEquals(beforeV51,deliverySnapshot(rows));
                    migrate(url,user,password,"51");
                    assertEquals(beforeV51,deliverySnapshot(rows));
                }
            } finally {sql.execute("drop database if exists "+schema);}
        }
    }
    private static void migrate(String url,String user,String password,String target) {
        Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target(target).load().migrate();
    }
    private static int count(Statement sql,String query) throws SQLException {
        try(ResultSet r=sql.executeQuery(query)){assertTrue(r.next());return r.getInt(1);}
    }
    private static String deliverySnapshot(Statement sql) throws SQLException {
        var result=new StringBuilder();
        try(ResultSet r=sql.executeQuery("select notification_id,user_id,delivered_at,read_at,deleted_at,delivery_active "
                +"from notification_user order by notification_id,user_id")) {
            while(r.next()) result.append(r.getLong(1)).append('|').append(r.getLong(2)).append('|')
                    .append(r.getObject(3)).append('|').append(r.getObject(4)).append('|')
                    .append(r.getObject(5)).append('|').append(r.getBoolean(6)).append(';');
        }
        return result.toString();
    }
    private static List<List<String>> snapshot(Statement sql) throws SQLException {
        var result=new ArrayList<List<String>>();
        try(ResultSet r=sql.executeQuery("select id,name,detail,creator_id,start_time,end_time,completed_time,status,created_time,disabled,all_day,effective_end_time from task order by id")) {
            while(r.next()) {var row=new ArrayList<String>();for(int i=1;i<=12;i++)row.add(r.getString(i));result.add(row);}
        }
        return result;
    }
}
