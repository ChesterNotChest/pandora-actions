package db.migration;

import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;

/** A-owned additive stage. B owns V50; notification eligibility adds no migration. */
public class V49__single_user_affiliation extends BaseJavaMigration {
    @Override public void migrate(Context context) throws Exception {
        var c=context.getConnection();OrganizationMigrationChecks.preflight(c);
        if(!OrganizationMigrationChecks.column(c,"app_user","department_id"))OrganizationMigrationChecks.execute(c,"ALTER TABLE app_user ADD COLUMN department_id INT UNSIGNED NULL, ADD INDEX ix_user_department_id(department_id)");
        if(!OrganizationMigrationChecks.column(c,"app_user","team_id"))OrganizationMigrationChecks.execute(c,"ALTER TABLE app_user ADD COLUMN team_id INT UNSIGNED NULL, ADD INDEX ix_user_team_id(team_id)");
        OrganizationMigrationChecks.execute(c,"CREATE TABLE IF NOT EXISTS organization_write_guard(id INT PRIMARY KEY, retired BOOLEAN NOT NULL DEFAULT FALSE) ENGINE=InnoDB");
        OrganizationMigrationChecks.execute(c,"INSERT IGNORE INTO organization_write_guard(id) VALUES(1)");
        // Staging is immutable during the maintenance window; rerun repeats the same decided state.
        OrganizationMigrationChecks.execute(c,"UPDATE app_user u JOIN legacy_affiliation_decision m ON m.user_id=u.user_id SET u.department_id=m.department_id,u.team_id=m.team_id,u.position_name=m.position_name");
        OrganizationMigrationChecks.execute(c,"UPDATE department SET leader_id=NULL");
        OrganizationMigrationChecks.execute(c,"UPDATE team SET leader_id=NULL");
        OrganizationMigrationChecks.execute(c,"UPDATE department d JOIN legacy_affiliation_decision m ON m.slot_type='DEPARTMENT' AND m.slot_id=d.dept_id SET d.leader_id=m.user_id");
        OrganizationMigrationChecks.execute(c,"UPDATE team t JOIN legacy_affiliation_decision m ON m.slot_type='TEAM' AND m.slot_id=t.team_id SET t.leader_id=m.user_id");
        OrganizationMigrationChecks.invariants(c);
        if(!OrganizationMigrationChecks.constraint(c,"app_user","ck_user_team_department"))OrganizationMigrationChecks.execute(c,"ALTER TABLE app_user ADD CONSTRAINT ck_user_team_department CHECK(team_id IS NULL OR department_id IS NOT NULL)");
        if(!OrganizationMigrationChecks.constraint(c,"app_user","ck_user_top_organization"))OrganizationMigrationChecks.execute(c,"ALTER TABLE app_user ADD CONSTRAINT ck_user_top_organization CHECK(position_name NOT IN ('管理员','创始人') OR (department_id IS NULL AND team_id IS NULL))");
    }
}
