package com.pandora.server.services.shared;

import com.pandora.server.repositories.shared.SchemaFactsRepository;
import org.springframework.beans.factory.InitializingBean;
import org.springframework.boot.sql.init.dependency.DependsOnDatabaseInitialization;
import org.springframework.stereotype.Component;

/** Fail closed even if a caller disables Flyway or deliberately limits its target. */
@Component
@DependsOnDatabaseInitialization
public class OrganizationSchemaReadiness implements InitializingBean {

    private final SchemaFactsRepository facts;

    public OrganizationSchemaReadiness(SchemaFactsRepository facts) {
        this.facts = facts;
    }

    @Override
    public void afterPropertiesSet() {
        long old = facts.legacyOrganizationTables();
        if (old != 0) {
            throw new IllegalStateException(
                    "Legacy organization tables remain; complete offline V49-V52 migration before opening application");
        }
        long ready = facts.writeGuardRetired();
        if (ready != 1) {
            throw new IllegalStateException("Organization migration has not completed");
        }
        long columns = facts.organizationColumns();
        long oldTask = facts.legacyTaskDisabledColumns();
        if (columns != 4 || oldTask != 0) {
            throw new IllegalStateException(
                    "Organization/task schema contract incomplete; keep application closed");
        }
    }
}
