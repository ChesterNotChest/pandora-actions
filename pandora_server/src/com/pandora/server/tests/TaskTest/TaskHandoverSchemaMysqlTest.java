package com.pandora.server.tests.TaskTest;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.*;
import java.util.*;
import static org.assertj.core.api.Assertions.assertThat;

/** 在独立空库先完成旧迁移，再验证交接迁移只增加空事实。 */
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST", matches="true")
class TaskHandoverSchemaMysqlTest {
    @Test void 新增结构不回填业务() throws Exception {
        String host=System.getenv().getOrDefault("DB_HOST","127.0.0.1");
        String port=System.getenv().getOrDefault("DB_PORT","3306");
        String user=System.getenv().getOrDefault("DB_USER","root");
        String password=System.getenv().getOrDefault("DB_PASSWORD","");
        String schema="pandora_test_handover_schema_"+UUID.randomUUID().toString().replace("-", "");
        String server="jdbc:mysql://"+host+":"+port+"/";
        String options="?sslMode=DISABLED&allowPublicKeyRetrieval=true";
        try (Connection admin=DriverManager.getConnection(server+options,user,password)) {
            sql(admin,"CREATE DATABASE `"+schema+"` CHARACTER SET utf8mb4");
            try {
                String url=server+schema+options;
                migrate(url,user,password,"48");
                try(Connection c=DriverManager.getConnection(url,user,password)) {
                    sql(c,"INSERT INTO department(dept_id,dept_name,status) VALUES (1,'fixture','ENABLED')");
                    sql(c,"INSERT INTO app_user(user_id,username,password_hash,real_name,position_name,status) VALUES (1,'fixture','x','fixture','员工','ENABLED')");
                    sql(c,"INSERT INTO user_department(user_id,dept_id,status) VALUES (1,1,'ENABLED')");
                    sql(c,"INSERT INTO task(id,name,creator_id,start_time,end_time,status,created_time) VALUES (1,'fixture',1,'2026-01-01','2026-01-02','IN_PROGRESS','2026-01-01')");
                }
                preflight(schema,host,port,user,password);
                migrate(url,user,password,"52");
                try(Connection c=DriverManager.getConnection(url,user,password)) {
                    sql(c,"INSERT INTO task_version(task_id,version_no,recorded_at,actor_user_id,actor_name,action_code,change_summary,snapshot_json,content_hash) VALUES (1,1,'2026-01-01',1,'fixture','TASK_CREATE','fixture','{}',REPEAT('a',64))");
                    sql(c,"INSERT INTO notification(id,event_type,target_id,target_type,occurred_at,actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,task_revision,resolution_state,created_at) VALUES (1,'TASK_REVIEW_REQUESTED',1,'TASK','2026-01-01',1,'fixture','fixture','fixture','fixture',1,'OPEN','2026-01-01')");
                    sql(c,"INSERT INTO notification_user(notification_id,user_id,delivered_at) VALUES (1,1,'2026-01-01')");
                    Map<String,List<String>> columns=new LinkedHashMap<>();
                    Map<String,List<List<Object>>> before=new LinkedHashMap<>();
                    for(String table:List.of("app_user","department","team","task","task_version","notification","notification_user")) {
                        columns.put(table,columns(c,table)); before.put(table,rows(c,table,columns.get(table)));
                    }
                    migrate(url,user,password,"53");
                    for(String table:columns.keySet()) assertThat(rows(c,table,columns.get(table))).as(table).isEqualTo(before.get(table));
                    assertThat(rows(c,"task_handover_request",columns(c,"task_handover_request"))).isEmpty();
                    try(var s=c.createStatement();var r=s.executeQuery("SELECT handover_request_id FROM notification WHERE id=1")) {
                        assertThat(r.next()).isTrue(); assertThat(r.getObject(1)).isNull();
                    }
                    migrate(url,user,password,"54");
                    for(String table:columns.keySet()) assertThat(rows(c,table,columns.get(table))).as("after V54: " + table).isEqualTo(before.get(table));
                    assertThat(rows(c,"task_handover_request",columns(c,"task_handover_request"))).isEmpty();
                }
            } finally { sql(admin,"DROP DATABASE `"+schema+"`"); }
        }
    }
    private static void migrate(String url,String user,String password,String target) {
        Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target(target).load().migrate();
    }
    private static void sql(Connection c,String statement) throws SQLException { try(var s=c.createStatement()){s.execute(statement);} }
    private static List<String> columns(Connection c,String table) throws SQLException {
        List<String> out=new ArrayList<>();
        try(var s=c.createStatement();var r=s.executeQuery("SELECT * FROM `"+table+"` LIMIT 0")) {
            for(int i=1;i<=r.getMetaData().getColumnCount();i++) out.add(r.getMetaData().getColumnName(i));
        } return out;
    }
    private static List<List<Object>> rows(Connection c,String table,List<String> cols) throws SQLException {
        String selected=cols.stream().map(x->"`"+x+"`").collect(java.util.stream.Collectors.joining(","));
        List<List<Object>> out=new ArrayList<>();
        try(var s=c.createStatement();var r=s.executeQuery("SELECT "+selected+" FROM `"+table+"` ORDER BY 1")) {
            while(r.next()) { List<Object> row=new ArrayList<>(); for(int i=1;i<=cols.size();i++) row.add(r.getObject(i)); out.add(row); }
        } return out;
    }
    private static void preflight(String schema,String host,String port,String user,String password) throws Exception {
        Path root=Path.of(System.getProperty("user.dir")).toAbsolutePath();
        if(root.getFileName().toString().equals("pandora_server")) root=root.getParent();
        Path choices=Files.createTempFile("handover-migration-decisions-", ".json");
        try {
            Files.writeString(choices,"{}");
            ProcessBuilder p=new ProcessBuilder(System.getenv().getOrDefault("PYTHON","python"),
                    root.resolve("pandora_server/scripts/legacy-affiliation-preflight.py").toString(),"--decisions",choices.toString());
            p.environment().putAll(Map.of("DB_HOST",host,"DB_PORT",port,"DB_USER",user,"DB_PASSWORD",password,"DB_NAME",schema));
            p.redirectErrorStream(true); Process process=p.start();
            String output=new String(process.getInputStream().readAllBytes(),StandardCharsets.UTF_8);
            assertThat(process.waitFor()).withFailMessage("Preflight failed: %s",output).isZero();
        } finally { Files.deleteIfExists(choices); }
    }
}
