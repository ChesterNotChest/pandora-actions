package com.pandora.server.tests;

import com.pandora.server.schema.*;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionRule;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.*;

class PermissionEvaluatorTest {
    private final UserFact employee = new UserFact(1, Role.EMPLOYEE);
    private final UserFact peer = new UserFact(2, Role.EMPLOYEE);
    private final UserFact lead = new UserFact(3, Role.TEAM_LEAD);

    @Test
    void parsesOnlyExactActiveTriples() {
        for (PermissionCriterion criterion : PermissionCriterion.values()) {
            for (PermissionOperation operation : PermissionOperation.values()) {
                for (PermissionResource resource : PermissionResource.values()) {
                    String name = criterion + ":" + operation + ":" + resource;
                    assertThat(PermissionRule.parse(name).entityName()).isEqualTo(name);
                }
            }
        }
        for (String invalid : List.of("mng:view:jrpc", "mng:delete:goal", "mng:view:goal:",
                "MNG:view:goal", " mng:view:goal", "mng::goal", "view:goal", "")) {
            assertThatIllegalArgumentException().isThrownBy(() -> PermissionRule.parse(invalid));
        }
        assertThatIllegalArgumentException().isThrownBy(() -> PermissionRule.parse(null));
    }

    @Test
    void criterionSeparatesDirectAndAssociatedUsers() {
        ResourceFacts associated = new ResourceFacts(peer, List.of(employee));
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.mng, associated)).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.stp,
                ResourceFacts.ownedBy(employee))).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.crt, associated)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.slf, associated)).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.crt,
                ResourceFacts.ownedBy(employee))).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.slf,
                ResourceFacts.ownedBy(peer))).isFalse();
    }

    @Test
    void hierarchyRequiresScopedFactsAndDoesNotIncludePeers() {
        assertThat(PermissionEvaluator.allows(lead, PermissionCriterion.hie,
                ResourceFacts.ownedBy(employee), (actor, target) -> target == employee.id())).isTrue();
        assertThat(PermissionEvaluator.allows(lead, PermissionCriterion.hie,
                new ResourceFacts(new UserFact(4, Role.ADMIN), List.of(employee)),
                (actor, target) -> target == employee.id())).isTrue();
        assertThat(PermissionEvaluator.allows(lead, PermissionCriterion.hie,
                ResourceFacts.ownedBy(employee))).isFalse();
        assertThat(PermissionEvaluator.allows(lead, PermissionCriterion.hie,
                ResourceFacts.ownedBy(employee), (actor, target) -> false)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie,
                ResourceFacts.ownedBy(peer))).isFalse();
        for (Role actor : Role.values()) {
            for (Role other : Role.values()) {
                boolean expected = switch (actor) {
                    case ADMIN, FOUNDER -> other != Role.ADMIN && other != Role.FOUNDER;
                    case DEPARTMENT_HEAD -> other == Role.TEAM_LEAD || other == Role.EMPLOYEE;
                    case TEAM_LEAD -> other == Role.EMPLOYEE;
                    case EMPLOYEE -> false;
                };
                assertThat(PermissionEvaluator.strictlyHigher(actor, other)).isEqualTo(expected);
            }
        }
    }

    @Test
    void employeeHierarchyDegeneratesToSelfForEveryRelationship() {
        for (ResourceFacts facts : List.of(ResourceFacts.ownedBy(employee),
                ResourceFacts.ownedBy(peer), new ResourceFacts(lead, List.of(employee)),
                new ResourceFacts(null, List.of(peer)))) {
            assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie, facts))
                    .isEqualTo(PermissionEvaluator.allows(employee, PermissionCriterion.slf, facts));
        }
    }

    @Test
    void auditRequiresStrictlyHigherCreatorAndNeverSelf() {
        assertThat(PermissionEvaluator.canAudit(lead, employee, (actor, target) -> true)).isTrue();
        assertThat(PermissionEvaluator.canAudit(lead, employee)).isFalse();
        assertThat(PermissionEvaluator.canAudit(lead, employee, (actor, target) -> false)).isFalse();
        assertThat(PermissionEvaluator.allows(lead, PermissionCriterion.crt,
                ResourceFacts.ownedBy(employee))).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, employee)).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, peer)).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, lead)).isFalse();
        assertThat(PermissionEvaluator.canAudit(new UserFact(5, Role.ADMIN),
                new UserFact(6, Role.FOUNDER))).isFalse();
    }

    @Test
    void adminAdmissionAndCompanyConfigurationAreDistinct() {
        for (Role role : Role.values()) {
            assertThat(PermissionEvaluator.canEnterAdmin(role)).isTrue();
            assertThat(PermissionEvaluator.canConfigureCompanyTasks(role))
                    .isEqualTo(role == Role.ADMIN || role == Role.FOUNDER);
        }
    }

    @Test
    void lowerPositionCannotAuditThroughTwoArgumentEntry() {
        assertThat(PermissionEvaluator.canAudit(employee, lead)).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, new UserFact(4, Role.ADMIN))).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, peer)).isFalse();
    }

    @Test
    void companyTaskConfigurationRejectsNullRole() {
        assertThat(PermissionEvaluator.canConfigureCompanyTasks(null)).isFalse();
    }
}
