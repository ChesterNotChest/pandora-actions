package db.migration;

import java.sql.*;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.User;

/** Shared fail-closed migration checks; never starts the HTTP application. */
final class OrganizationMigrationChecks {
    private OrganizationMigrationChecks() {}
    static boolean table(Connection c,String name) throws SQLException {
        try(var s=c.prepareStatement("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name=?")){
            s.setString(1,name);try(var r=s.executeQuery()){r.next();return r.getInt(1)==1;}
        }
    }
    static boolean column(Connection c,String table,String name) throws SQLException {
        try(var s=c.prepareStatement("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name=? AND column_name=?")){
            s.setString(1,table);s.setString(2,name);try(var r=s.executeQuery()){r.next();return r.getInt(1)==1;}
        }
    }
    static boolean constraint(Connection c,String table,String name)throws SQLException{
        try(var s=c.prepareStatement("SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema=DATABASE() AND table_name=? AND constraint_name=?")){
            s.setString(1,table);s.setString(2,name);try(var r=s.executeQuery()){r.next();return r.getInt(1)==1;}
        }
    }
    static long count(Connection c,String sql) throws SQLException {try(var s=c.createStatement();var r=s.executeQuery(sql)){r.next();return r.getLong(1);}}
    static void execute(Connection c,String sql) throws SQLException {try(var s=c.createStatement()){s.execute(sql);}}
    static void require(boolean valid,String message) throws SQLException {if(!valid)throw new SQLException(message);}
    static void preflight(Connection c) throws SQLException {
        require(table(c,"organization_migration_state"),"Run the offline organization preflight before Flyway V49");
        require(count(c,"SELECT COUNT(*) FROM organization_migration_state WHERE id=1 AND ready=TRUE")==1,"Organization migration decisions are unresolved");
        require(count(c,"SELECT COUNT(*) FROM app_user") == count(c,"SELECT COUNT(*) FROM legacy_affiliation_decision"),"User facts changed after preflight");
        require(count(c,"SELECT COUNT(*) FROM legacy_affiliation_decision WHERE decision IS NULL OR decision='BLOCK' OR position_name IS NULL OR decided_by IS NULL OR TRIM(decided_by)='' OR decided_at IS NULL OR note IS NULL OR TRIM(note)=''")==0,"Affiliation decisions or metadata incomplete");
        require(count(c,"SELECT COUNT(*) FROM legacy_task_department_decision WHERE decision IS NULL OR decision='BLOCK' OR candidate_department_id IS NULL OR decided_by IS NULL OR TRIM(decided_by)='' OR decided_at IS NULL OR note IS NULL OR TRIM(note)=''")==0,"Task department decisions or metadata incomplete");
        for(String t:new String[]{"user_department","user_team"}) if(table(c,t)) {
            require(count(c,"SELECT COUNT(*) FROM "+t+" l LEFT JOIN organization_migration_export e ON e.source_table='"+t+"' AND e.source_id=l.id LEFT JOIN business_audit_log a ON a.id=e.audit_id WHERE a.id IS NULL OR a.action_code<>'LEGACY_AFFILIATION_EXPORT' OR a.actor_user_id<>0 OR a.success=FALSE OR SHA2(a.before_json,256)<>e.source_hash OR NOT(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.user_id')) <=> CAST(l.user_id AS CHAR)) OR NOT(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.id')) <=> CAST(l.id AS CHAR))") == 0,"Legacy export incomplete: "+t);
            require(count(c,"SELECT COUNT(*) FROM "+t)==count(c,"SELECT COUNT(*) FROM organization_migration_export WHERE source_table='"+t+"'"),"Source rows changed after export");
            String fields=t.equals("user_department")?" OR NOT(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.dept_id')) <=> CAST(l.dept_id AS CHAR)) OR NOT(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.status')) <=> l.status) OR NOT(CAST(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.created_at')) AS DATETIME(3)) <=> l.created_at) OR NOT(CAST(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.updated_at')) AS DATETIME(3)) <=> l.updated_at)":" OR NOT(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.team_id')) <=> CAST(l.team_id AS CHAR)) OR NOT(JSON_UNQUOTE(JSON_EXTRACT(a.before_json,'$.disabled')) <=> CAST(l.disabled AS CHAR))";
            require(count(c,"SELECT COUNT(*) FROM "+t+" l JOIN organization_migration_export e ON e.source_table='"+t+"' AND e.source_id=l.id JOIN business_audit_log a ON a.id=e.audit_id WHERE FALSE "+fields)==0,"Legacy source changed after preflight");
        }
        try(var statement=c.createStatement();var rows=statement.executeQuery("SELECT source_json FROM organization_migration_state WHERE id=1")) {
            rows.next();var source=tools.jackson.databind.json.JsonMapper.builder().build().readTree(rows.getString(1));
            for(var u:source.get("app_user"))try(var q=c.prepareStatement("SELECT COUNT(*) FROM app_user u JOIN legacy_affiliation_decision m ON m.user_id=u.user_id WHERE u.user_id=? AND u.status=? AND (u.position_name=? OR u.position_name=m.position_name)")){
                q.setLong(1,u.get("user_id").asLong());q.setString(2,u.get("status").asString());q.setString(3,u.get("position_name").asString());try(var r=q.executeQuery()){r.next();require(r.getInt(1)==1,"User facts changed after preflight");}
            }
        }
    }
    static void invariants(Connection c) throws SQLException {
        require(count(c,"SELECT COUNT(*) FROM app_user u LEFT JOIN department d ON d.dept_id=u.department_id LEFT JOIN team t ON t.team_id=u.team_id WHERE (u.department_id IS NOT NULL AND (d.dept_id IS NULL OR d.status<>'ENABLED')) OR (u.team_id IS NOT NULL AND (t.team_id IS NULL OR t.status<>'ENABLED' OR NOT(t.dept_id <=> u.department_id))) OR (u.position_name IN ('管理员','创始人') AND (u.department_id IS NOT NULL OR u.team_id IS NOT NULL))")==0,"Invalid single affiliation");
        require(count(c,"SELECT COUNT(*) FROM (SELECT leader_id FROM (SELECT leader_id FROM department WHERE leader_id IS NOT NULL UNION ALL SELECT leader_id FROM team WHERE leader_id IS NOT NULL) slots GROUP BY leader_id HAVING COUNT(*)>1) duplicate_slots")==0,"Multiple leader slots");
        require(count(c,"SELECT COUNT(*) FROM department d LEFT JOIN app_user u ON u.user_id=d.leader_id WHERE d.leader_id IS NOT NULL AND (d.status<>'ENABLED' OR u.user_id IS NULL OR u.status<>'ENABLED' OR u.position_name<>'部门老总' OR NOT(u.department_id <=> d.dept_id) OR u.team_id IS NOT NULL)")==0,"Invalid department leader");
        require(count(c,"SELECT COUNT(*) FROM team t LEFT JOIN app_user u ON u.user_id=t.leader_id WHERE t.leader_id IS NOT NULL AND (t.status<>'ENABLED' OR u.user_id IS NULL OR u.status<>'ENABLED' OR u.position_name<>'团队长' OR NOT(u.department_id <=> t.dept_id) OR NOT(u.team_id <=> t.team_id))")==0,"Invalid team leader");
        require(count(c,"SELECT COUNT(*) FROM app_user u WHERE (u.position_name='部门老总' AND NOT EXISTS(SELECT 1 FROM department d WHERE d.leader_id=u.user_id)) OR (u.position_name='团队长' AND NOT EXISTS(SELECT 1 FROM team t WHERE t.leader_id=u.user_id))")==0,"Role without appointment");
    }
}
