package com.pandora.server.services.shared;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.InitializingBean;
import org.springframework.boot.sql.init.dependency.DependsOnDatabaseInitialization;
import org.springframework.jdbc.core.JdbcTemplate;
/** Fail closed even if a caller disables Flyway or deliberately limits its target. */
@Component
@DependsOnDatabaseInitialization
public class OrganizationSchemaReadiness implements InitializingBean {
    private final JdbcTemplate db;
    public OrganizationSchemaReadiness(JdbcTemplate db){this.db=db;}
    @Override public void afterPropertiesSet(){
        var old=db.queryForObject("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name IN ('user_department','user_team')",Long.class);
        if(old==null||old!=0)throw new IllegalStateException("Legacy organization tables remain; complete offline V49-V52 migration before opening application");
        var ready=db.queryForObject("SELECT COUNT(*) FROM organization_write_guard WHERE id=1 AND retired=TRUE",Long.class);
        if(ready==null||ready!=1)throw new IllegalStateException("Organization migration has not completed");
        var columns=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND ((table_name='app_user' AND column_name IN ('department_id','team_id')) OR (table_name='task' AND column_name IN ('department_id','responsible_user_id') AND is_nullable='NO'))",Long.class);
        var oldTask=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='task' AND column_name='disabled'",Long.class);
        if(columns==null||columns!=4||oldTask==null||oldTask!=0)throw new IllegalStateException("Organization/task schema contract incomplete; keep application closed");
    }
}
