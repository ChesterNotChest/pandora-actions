package db.migration;

import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;
import com.pandora.server.schema.Task;

/** A-owned retirement after the V49/V50 schema contracts and offline audit gates. */
public class V52__retire_legacy_affiliations extends BaseJavaMigration {
    @Override public void migrate(Context context) throws Exception {
        var c=context.getConnection();
        OrganizationMigrationChecks.require(OrganizationMigrationChecks.count(c,"SELECT COUNT(*) FROM flyway_schema_history WHERE version IN ('49','50') AND success=TRUE")==2,"V49 and V50 task migration are required before V52");
        boolean retired=OrganizationMigrationChecks.table(c,"organization_write_guard") && OrganizationMigrationChecks.count(c,"SELECT COUNT(*) FROM organization_write_guard WHERE id=1 AND retired=TRUE")==1;
        if(!retired)OrganizationMigrationChecks.preflight(c);
        OrganizationMigrationChecks.invariants(c);
        OrganizationMigrationChecks.require(OrganizationMigrationChecks.column(c,"task","department_id") && OrganizationMigrationChecks.column(c,"task","responsible_user_id"),"Task ownership schema is incomplete");
        OrganizationMigrationChecks.require(!OrganizationMigrationChecks.column(c,"task","disabled"),"V50 must retire task.disabled before V52");
        OrganizationMigrationChecks.require(OrganizationMigrationChecks.count(c,"SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='task' AND column_name IN ('department_id','responsible_user_id') AND is_nullable='NO'")==2,"Task ownership constraints must be NOT NULL");
        OrganizationMigrationChecks.require(OrganizationMigrationChecks.count(c,"SELECT COUNT(*) FROM task WHERE department_id IS NULL OR responsible_user_id IS NULL")==0,"Task ownership backfill incomplete");
        if(!retired) {
            OrganizationMigrationChecks.require(OrganizationMigrationChecks.count(c,"SELECT COUNT(*) FROM app_user u LEFT JOIN legacy_affiliation_decision m ON m.user_id=u.user_id WHERE m.user_id IS NULL OR NOT(u.department_id <=> m.department_id) OR NOT(u.team_id <=> m.team_id) OR u.position_name<>m.position_name")==0,"Affiliation facts differ from approved migration decisions");
            OrganizationMigrationChecks.require(OrganizationMigrationChecks.count(c,"SELECT COUNT(*) FROM task t LEFT JOIN legacy_task_department_decision m ON m.task_id=t.id WHERE m.task_id IS NULL OR NOT(t.department_id <=> m.candidate_department_id)")==0,"Task department backfill differs from approved decisions");
        }
        for(String t:new String[]{"user_department","user_team"})OrganizationMigrationChecks.execute(c,"DROP TABLE IF EXISTS "+t);
        OrganizationMigrationChecks.execute(c,"UPDATE organization_write_guard SET retired=TRUE WHERE id=1");
        // Keep the decision/export ledger through interruption recovery. It is removed only once both old tables are gone.
        for(String t:new String[]{"organization_migration_issue","legacy_task_department_decision","legacy_affiliation_decision","organization_migration_export","organization_migration_state"})OrganizationMigrationChecks.execute(c,"DROP TABLE IF EXISTS "+t);
    }
}
