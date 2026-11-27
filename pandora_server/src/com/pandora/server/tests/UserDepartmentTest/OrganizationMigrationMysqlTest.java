package com.pandora.server.tests.UserDepartmentTest;
import java.sql.*;
import java.nio.file.*;
import java.util.*;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.migration.Context;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import db.migration.V49__single_user_affiliation;
import db.migration.V52__retire_legacy_affiliations;

/** Isolated migration DB only. B schema fixtures certify A's gates, not B/C business implementation. */
@EnabledIfEnvironmentVariable(named="ORGANIZATION_MIGRATION_TEST",matches="true")
public class OrganizationMigrationMysqlTest {
    String host=System.getenv().getOrDefault("DB_HOST","127.0.0.1"),port=System.getenv().getOrDefault("DB_PORT","3306");
    String user=System.getenv().getOrDefault("DB_USER","root"),password=System.getenv().getOrDefault("DB_PASSWORD","");
    String server="jdbc:mysql://"+host+":"+port+"/",options="?sslMode=DISABLED&allowPublicKeyRetrieval=true";
    long count(Connection c,String sql)throws Exception{try(var s=c.createStatement();var r=s.executeQuery(sql)){r.next();return r.getLong(1);}}
    void sql(Connection c,String sql)throws Exception{try(var s=c.createStatement()){s.execute(sql);}}
    boolean table(Connection c,String name)throws Exception{return count(c,"SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='"+name+"'")==1;}
    void preflight(String schema,boolean expected)throws Exception{preflight(schema,"{}",expected);}
    void preflight(String schema,String decisions,boolean expected)throws Exception{
        Path root=Path.of(System.getProperty("user.dir")).toAbsolutePath();if(root.getFileName().toString().equals("pandora_server"))root=root.getParent();
        var choices=Files.createTempFile("organization-decisions-",".json");Files.writeString(choices,decisions);
        try{
            var pb=new ProcessBuilder(System.getenv().getOrDefault("PYTHON","python"),root.resolve("pandora_server/scripts/legacy-affiliation-preflight.py").toString(),"--decisions",choices.toString());
            var env=pb.environment();env.put("DB_HOST",host);env.put("DB_PORT",port);env.put("DB_USER",user);env.put("DB_PASSWORD",password);env.put("DB_NAME",schema);
            pb.redirectErrorStream(true);var process=pb.start();String output=new String(process.getInputStream().readAllBytes(),java.nio.charset.StandardCharsets.UTF_8);int code=process.waitFor();
            assertThat(code==0).withFailMessage("Preflight expected %s; code=%s; %s",expected,code,output).isEqualTo(expected);
        }finally{Files.deleteIfExists(choices);}
    }
    void fixtureB(Connection c)throws Exception{
        sql(c,"ALTER TABLE task ADD COLUMN department_id INT UNSIGNED NOT NULL,ADD COLUMN responsible_user_id BIGINT NOT NULL");
        sql(c,"ALTER TABLE task DROP COLUMN disabled");
        // These history rows are test-only B prerequisite, not shipping migrations.
        sql(c,"INSERT INTO flyway_schema_history(installed_rank,version,description,type,script,installed_by,execution_time,success) SELECT MAX(installed_rank)+1,'50','test B fixture','JDBC','fixture','test',0,TRUE FROM flyway_schema_history");
    }
    @Test void emptyBaselinePreflightAndForwardRecovery()throws Exception{
        String schema="pandora_test_org_migration_"+UUID.randomUUID().toString().replace("-","");
        try(var admin=DriverManager.getConnection(server+options,user,password)){
            sql(admin,"CREATE DATABASE "+schema+" CHARACTER SET utf8mb4");String url=server+schema+options;
            try{
                Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("48").load().migrate();
                try(var c=DriverManager.getConnection(url,user,password)){
                    var context=mock(Context.class);when(context.getConnection()).thenReturn(c);
                    assertThatThrownBy(()->new db.migration.V49__single_user_affiliation().migrate(context)).isInstanceOf(SQLException.class);
                    preflight(schema,true);preflight(schema,true);
                    Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("49").load().migrate();
                    new db.migration.V49__single_user_affiliation().migrate(context); // idempotent additive recovery
                    assertThatThrownBy(()->new db.migration.V52__retire_legacy_affiliations().migrate(context)).isInstanceOf(SQLException.class).hasMessageContaining("V50");
                    assertThat(table(c,"user_department")).isTrue();assertThat(table(c,"user_team")).isTrue();
                    fixtureB(c);
                    sql(c,"ALTER TABLE task ADD COLUMN disabled BOOLEAN NOT NULL DEFAULT FALSE");
                    assertThatThrownBy(()->new db.migration.V52__retire_legacy_affiliations().migrate(context)).isInstanceOf(SQLException.class).hasMessageContaining("task.disabled");
                    assertThat(table(c,"user_department")).isTrue();assertThat(table(c,"user_team")).isTrue();
                    sql(c,"ALTER TABLE task DROP COLUMN disabled");
                    sql(c,"DROP TABLE user_department"); // failure between the two destructive DDL steps
                    preflight(schema,true);
                    new db.migration.V52__retire_legacy_affiliations().migrate(context);
                    new db.migration.V52__retire_legacy_affiliations().migrate(context);
                    preflight(schema,true);
                    assertThat(table(c,"user_department")).isFalse();assertThat(table(c,"user_team")).isFalse();
                    assertThat(table(c,"organization_migration_state")).isFalse();
                }
            }finally{sql(admin,"DROP DATABASE "+schema);}
        }
    }
    @Test void exportAllRowsOnceAndUnresolvedBlocks()throws Exception{
        String schema="pandora_test_org_migration_"+UUID.randomUUID().toString().replace("-","");
        try(var admin=DriverManager.getConnection(server+options,user,password)){
            sql(admin,"CREATE DATABASE "+schema+" CHARACTER SET utf8mb4");String url=server+schema+options;
            try{
                Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("48").load().migrate();
                try(var c=DriverManager.getConnection(url,user,password)){
                    sql(c,"INSERT INTO app_user(user_id,username,password_hash,real_name,position_name,status) VALUES(101,'fixture','unused','员工','员工','ENABLED')");
                    sql(c,"INSERT INTO department(dept_id,dept_name,status) VALUES(101,'A','ENABLED'),(102,'B','ENABLED'),(103,'History','ENABLED')");
                    sql(c,"INSERT INTO user_department(user_id,dept_id,status) VALUES(101,101,'ENABLED'),(101,102,'ENABLED')");
                    sql(c,"INSERT INTO user_department(user_id,dept_id,status) VALUES(101,103,'DISABLED')");
                    sql(c,"INSERT INTO team(team_id,team_name,dept_id,status) VALUES(101,'History team',101,'ENABLED')");
                    sql(c,"INSERT INTO user_team(user_id,team_id,disabled) VALUES(101,101,TRUE)");
                    preflight(schema,false);preflight(schema,false);
                    assertThat(count(c,"SELECT COUNT(*) FROM business_audit_log WHERE action_code='LEGACY_AFFILIATION_EXPORT' AND actor_user_id=0 AND actor_name='数据迁移' AND actor_position='SYSTEM'")).isEqualTo(4);
                    var context=mock(Context.class);when(context.getConnection()).thenReturn(c);
                    assertThatThrownBy(()->new db.migration.V49__single_user_affiliation().migrate(context)).isInstanceOf(SQLException.class);
                    assertThat(count(c,"SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='app_user' AND column_name='department_id'")).isZero();
                    preflight(schema,"{\"USER:101\":{\"action\":\"USE_DEPARTMENT\",\"id\":101,\"leader\":true,\"decided_by\":\"operator\",\"decided_at\":\"2026-11-22T00:00:00Z\",\"note\":\"Resolve duplicate affiliation\"}}",true);
                    Flyway.configure().dataSource(url,user,password).locations("classpath:db/migration").target("49").load().migrate();
                    assertThat(count(c,"SELECT COUNT(*) FROM app_user WHERE user_id=101 AND department_id=101 AND team_id IS NULL AND position_name='部门老总'")).isEqualTo(1);
                    fixtureB(c);new db.migration.V52__retire_legacy_affiliations().migrate(context);
                    assertThat(table(c,"user_department")).isFalse();assertThat(table(c,"user_team")).isFalse();
                    assertThat(count(c,"SELECT COUNT(*) FROM business_audit_log WHERE action_code='LEGACY_AFFILIATION_EXPORT'")).isEqualTo(4);
                }
            }finally{sql(admin,"DROP DATABASE "+schema);}
        }
    }
}
