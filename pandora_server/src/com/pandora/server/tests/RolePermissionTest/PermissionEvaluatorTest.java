package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;

import com.pandora.server.tests.TaskTest.FakeTaskRepository;

import com.pandora.server.tests.TaskTest.FakeTaskOrganizationFacts;

import com.pandora.server.schema.*;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.RolePermissionModule.PermissionRule;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskPermission.TaskViewScope;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.*;

public class PermissionEvaluatorTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long OTHER_HEAD = 6L;
    private static final long OTHER_LEAD = 7L;
    private static final long OTHER_EMPLOYEE = 8L;
    private static final long CANDIDATE = 9L;
    private static final long INACTIVE = 10L;
    private static final long CONFLICT = 11L;
    private static final long DIRECT = 12L;
    private static final long INACTIVE_CANDIDATE = 13L;
    private static final Instant AT = Instant.parse("2026-10-01T00:00:00Z");

    private final UserFact employee = new UserFact(EMPLOYEE, Role.EMPLOYEE);
    private final UserFact peer = new UserFact(OTHER_EMPLOYEE, Role.EMPLOYEE);

    private final FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
            .person(ADMIN, Role.ADMIN, true, null, null)
            .person(FOUNDER, Role.FOUNDER, true, null, null)
            .person(DEPT_HEAD, Role.DEPARTMENT_HEAD, true, 10, null)
            .person(TEAM_LEAD, Role.TEAM_LEAD, true, 10, 20)
            .person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20)
            .person(OTHER_HEAD, Role.DEPARTMENT_HEAD, true, 11, null)
            .person(OTHER_LEAD, Role.TEAM_LEAD, true, 11, 21)
            .person(OTHER_EMPLOYEE, Role.EMPLOYEE, true, 11, 21)
            .person(CANDIDATE, Role.EMPLOYEE, true, null, null)
            .person(INACTIVE, Role.EMPLOYEE, false, 10, 20)
            .person(CONFLICT, Role.EMPLOYEE, true, 11, 20)
            .person(DIRECT, Role.EMPLOYEE, true, 10, null)
            .person(INACTIVE_CANDIDATE, Role.EMPLOYEE, false, null, null)
            .department(10, DEPT_HEAD, true)
            .department(11, OTHER_HEAD, true)
            .team(20, 10, TEAM_LEAD, true)
            .team(21, 11, OTHER_LEAD, true);
    private final OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
    private final FakeTaskRepository tasks = new FakeTaskRepository();
    private final FakeTaskUserRepository relations = new FakeTaskUserRepository(tasks);
    private final TaskPermission permission = new TaskPermission(
            facts, hierarchy, new TaskReviewerResolver(facts, hierarchy), relations,
            FakePermissionCriteria.authoritativeMatrix());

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
    void hieSlfSemantics() {
        ResourceFacts own = ResourceFacts.ownedBy(employee);
        ResourceFacts associated = new ResourceFacts(peer, List.of(employee));

        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.stp, associated)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.crt, own)).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.crt, associated)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.slf, own)).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.slf, associated)).isTrue();
        // 无树入口不替生产有效性判定：hie 的本人与祖先都必须给出树锚点判定。
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie, own)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie, associated)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie, own,
                (viewer, anchor) -> hierarchy.personAnchorHit(anchor, viewer))).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie, associated,
                (viewer, anchor) -> hierarchy.personAnchorHit(anchor, viewer))).isTrue();

        // 失效归属的本人不是默认可放行路径；候选池合法本人仍命中。
        UserFact conflict = new UserFact(CONFLICT, Role.EMPLOYEE);
        assertThat(PermissionEvaluator.allows(conflict, PermissionCriterion.hie,
                ResourceFacts.ownedBy(conflict),
                (viewer, anchor) -> hierarchy.personAnchorHit(anchor, viewer))).isFalse();
        UserFact candidate = new UserFact(CANDIDATE, Role.EMPLOYEE);
        assertThat(PermissionEvaluator.allows(candidate, PermissionCriterion.hie,
                ResourceFacts.ownedBy(candidate),
                (viewer, anchor) -> hierarchy.personAnchorHit(anchor, viewer))).isTrue();

        // hier 只由锚点自身/祖先决定，不再先比较职位 rank；同层组织路径也可命中。
        assertThat(PermissionEvaluator.strictlyHigher(Role.EMPLOYEE, Role.EMPLOYEE)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie,
                ResourceFacts.ownedBy(peer), (actor, anchor) -> true)).isTrue();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie,
                ResourceFacts.ownedBy(peer))).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie,
                ResourceFacts.ownedBy(peer), (actor, anchor) -> false)).isFalse();
        assertThat(PermissionEvaluator.allows(employee, PermissionCriterion.hie,
                new ResourceFacts(null, List.of()))).isFalse();

        assertThatNullPointerException().isThrownBy(() ->
                PermissionEvaluator.allows(employee, PermissionCriterion.hie, own, null));
        assertThatNullPointerException().isThrownBy(() ->
                PermissionEvaluator.allows(null, PermissionCriterion.stp, own));
    }

    @Test
    void taskEditResponsibleOnly() {
        FakePermissionCriteria matrix = FakePermissionCriteria.authoritativeMatrix();
        for (Role role : Role.values()) {
            assertThat(matrix.criterion(role, PermissionOperation.view, PermissionResource.task))
                    .isEqualTo(PermissionCriterion.hie);
            assertThat(matrix.criterion(role, PermissionOperation.edit, PermissionResource.task))
                    .isEqualTo(PermissionCriterion.slf);
        }

        Task task = tasks.seed(1001, OTHER_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        relations.seed(1001, DIRECT, null);

        assertThat(permission.canEdit(EMPLOYEE, task)).isTrue();
        assertThat(permission.canEdit(DIRECT, task)).isFalse();
        assertThat(permission.canEdit(TEAM_LEAD, task)).isFalse();
        assertThat(permission.canView(TEAM_LEAD, task)).isTrue();
        assertThat(permission.canEdit(DEPT_HEAD, task)).isFalse();
        assertThat(permission.canView(DEPT_HEAD, task)).isTrue();
        assertThat(permission.canEdit(ADMIN, task)).isFalse();
        assertThat(permission.canEdit(FOUNDER, task)).isFalse();
        assertThat(permission.canEdit(OTHER_HEAD, task)).isFalse();

        // 矩阵即便给出 hie/mng，也不能越过“当前负责人唯一维护主体”。
        UserFact deptHeadFact = new UserFact(DEPT_HEAD, Role.DEPARTMENT_HEAD);
        UserFact adminFact = new UserFact(ADMIN, Role.ADMIN);
        assertThat(PermissionEvaluator.allows(deptHeadFact, PermissionCriterion.hie,
                ResourceFacts.ownedBy(employee),
                (viewer, anchor) -> hierarchy.personAnchorHit(anchor, viewer))).isTrue();
        assertThat(PermissionEvaluator.allows(adminFact, PermissionCriterion.mng,
                ResourceFacts.ownedBy(employee))).isTrue();
        assertThat(permission.canEdit(DEPT_HEAD, task)).isFalse();
        assertThat(permission.canEdit(ADMIN, task)).isFalse();

        // 历史创建人既不是当前负责人也不是查看锚点。
        UserFact creator = new UserFact(OTHER_HEAD, Role.DEPARTMENT_HEAD);
        assertThat(PermissionEvaluator.allows(creator, PermissionCriterion.crt,
                new ResourceFacts(employee, List.of(creator)))).isFalse();
        assertThat(permission.canView(OTHER_HEAD, task)).isFalse();
    }

    @Test
    void rootPeerAndDepartmentAnchor() {
        // 人员锚点自身及实际有效祖先。
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, EMPLOYEE)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, TEAM_LEAD)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, DEPT_HEAD)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, FOUNDER)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, ADMIN)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, OTHER_HEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, OTHER_LEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, OTHER_EMPLOYEE)).isFalse();

        // 部门直属成员：只到部门负责人与根，不虚构团队路径。
        assertThat(hierarchy.personAnchorHit(DIRECT, DIRECT)).isTrue();
        assertThat(hierarchy.personAnchorHit(DIRECT, DEPT_HEAD)).isTrue();
        assertThat(hierarchy.personAnchorHit(DIRECT, TEAM_LEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(DIRECT, OTHER_HEAD)).isFalse();

        // 候选池普通人：本人与根命中，任何部门/团队负责人不命中。
        assertThat(hierarchy.personAnchorHit(CANDIDATE, CANDIDATE)).isTrue();
        assertThat(hierarchy.personAnchorHit(CANDIDATE, FOUNDER)).isTrue();
        assertThat(hierarchy.personAnchorHit(CANDIDATE, ADMIN)).isTrue();
        assertThat(hierarchy.personAnchorHit(CANDIDATE, DEPT_HEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(CANDIDATE, TEAM_LEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(INACTIVE_CANDIDATE, INACTIVE_CANDIDATE)).isFalse();
        assertThat(hierarchy.personAnchorHit(INACTIVE_CANDIDATE, FOUNDER)).isFalse();

        // 根同级人员锚点不互为上级；以部门/团队组织锚点时根都命中。
        assertThat(hierarchy.personAnchorHit(ADMIN, FOUNDER)).isFalse();
        assertThat(hierarchy.personAnchorHit(FOUNDER, ADMIN)).isFalse();
        assertThat(hierarchy.departmentAnchorHit(10, ADMIN)).isTrue();
        assertThat(hierarchy.departmentAnchorHit(10, FOUNDER)).isTrue();
        assertThat(hierarchy.departmentAnchorHit(11, ADMIN)).isTrue();
        assertThat(hierarchy.departmentAnchorHit(11, FOUNDER)).isTrue();

        // 部门组织锚点只命中本部门有效负责人与根。
        assertThat(hierarchy.departmentAnchorHit(10, DEPT_HEAD)).isTrue();
        assertThat(hierarchy.departmentAnchorHit(10, TEAM_LEAD)).isFalse();
        assertThat(hierarchy.departmentAnchorHit(10, DIRECT)).isFalse();
        assertThat(hierarchy.departmentAnchorHit(11, DEPT_HEAD)).isFalse();

        // 团队组织锚点命中团队负责人、其父部门负责人与根，不命中普通成员/无关分支。
        assertThat(hierarchy.teamAnchorHit(20, TEAM_LEAD)).isTrue();
        assertThat(hierarchy.teamAnchorHit(20, DEPT_HEAD)).isTrue();
        assertThat(hierarchy.teamAnchorHit(20, ADMIN)).isTrue();
        assertThat(hierarchy.teamAnchorHit(20, FOUNDER)).isTrue();
        assertThat(hierarchy.teamAnchorHit(20, EMPLOYEE)).isFalse();
        assertThat(hierarchy.teamAnchorHit(20, OTHER_HEAD)).isFalse();
        assertThat(hierarchy.teamAnchorHit(21, TEAM_LEAD)).isFalse();

        // 停用团队/部门、失效用户、错误部门/团队配对都不创造有效路径。
        facts.team(20, 10, TEAM_LEAD, false);
        assertThat(hierarchy.teamAnchorHit(20, TEAM_LEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, EMPLOYEE)).isFalse();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, TEAM_LEAD)).isFalse();
        facts.team(20, 10, TEAM_LEAD, true);
        facts.department(10, DEPT_HEAD, false);
        assertThat(hierarchy.departmentAnchorHit(10, DEPT_HEAD)).isFalse();
        assertThat(hierarchy.teamAnchorHit(20, TEAM_LEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, DEPT_HEAD)).isFalse();
        facts.department(10, DEPT_HEAD, true);
        facts.person(EMPLOYEE, Role.EMPLOYEE, false, 10, 20);
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, EMPLOYEE)).isFalse();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, TEAM_LEAD)).isFalse();
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20);

        assertThat(hierarchy.personAnchorHit(CONFLICT, CONFLICT)).isFalse();
        assertThat(hierarchy.personAnchorHit(CONFLICT, TEAM_LEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(CONFLICT, FOUNDER)).isFalse();
        assertThat(hierarchy.departmentAnchorHit(11, CONFLICT)).isFalse();
        assertThat(hierarchy.collectionScope(CONFLICT).allowed()).isFalse();

        // 负责人槽位事实决定路径，不依赖 rank 或缓存。
        facts.department(10, DIRECT, true);
        assertThat(hierarchy.departmentAnchorHit(10, DIRECT)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, DIRECT)).isTrue();
        assertThat(hierarchy.personAnchorHit(EMPLOYEE, DEPT_HEAD)).isFalse();
        assertThat(hierarchy.personAnchorHit(OTHER_EMPLOYEE, DEPT_HEAD)).isFalse();
    }

    @Test
    void singleSetParity() {
        Task employeeTask = tasks.seed(2001, OTHER_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        relations.seed(2001, DIRECT, null);
        Task teamLeadTask = tasks.seed(2002, OTHER_HEAD, TaskStatus.PENDING_REVIEW,
                AT, AT.plusSeconds(3600), AT, null, 10, TEAM_LEAD);
        Task completed = tasks.seed(2003, OTHER_HEAD, TaskStatus.CLOSED,
                AT, AT.plusSeconds(3600), AT, AT.plusSeconds(1800), 10, OTHER_HEAD);
        relations.seed(2003, EMPLOYEE, null);
        Task otherDepartment = tasks.seed(2004, OTHER_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 11, OTHER_EMPLOYEE);
        Task invalid = tasks.seed(2005, OTHER_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, CONFLICT);
        Task emptyDepartment = tasks.seed(2006, OTHER_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, null, EMPLOYEE);

        List<Task> all = List.of(employeeTask, teamLeadTask, completed,
                otherDepartment, invalid, emptyDepartment);
        List<Long> actors = List.of(ADMIN, FOUNDER, DEPT_HEAD, TEAM_LEAD,
                EMPLOYEE, DIRECT, CANDIDATE);
        for (long actor : actors) {
            TaskViewScope scope = permission.viewScope(actor);
            for (Task task : all) {
                assertThat(permission.canView(actor, task))
                        .as("actor=%s task=%s scope=%s", actor, task.getId(), scope.kind())
                        .isEqualTo(visibleByScope(scope, actor, task));
            }
        }

        // 纯判断：任务、负责人、部门、状态与关联均不变；非法负责人只安全拒绝。
        List<String> before = all.stream().map(this::ownershipSnapshot).toList();
        int relationCount = relations.findAll().size();
        for (int round = 0; round < 3; round++) {
            for (long actor : actors) {
                for (Task task : all) {
                    permission.canView(actor, task);
                    permission.canEdit(actor, task);
                    permission.canReview(actor, task);
                    permission.currentReviewer(task);
                }
            }
        }
        assertThat(all.stream().map(this::ownershipSnapshot).toList()).isEqualTo(before);
        assertThat(relations.findAll()).hasSize(relationCount);
        assertThat(permission.canView(EMPLOYEE, invalid)).isFalse();
        assertThat(permission.currentReviewer(invalid)).isEmpty();
        assertThat(permission.canView(EMPLOYEE, emptyDepartment)).isFalse();
        assertThat(emptyDepartment.getDepartmentId()).isNull();
    }

    private boolean visibleByScope(TaskViewScope scope, long actor, Task task) {
        if (!scope.allowed() || task.getDepartmentId() == null
                || hierarchy.activeDepartment(task.getDepartmentId()).isEmpty()) {
            return false;
        }
        return switch (scope.kind()) {
            case ALL -> true;
            case DEPARTMENT -> task.getDepartmentId().equals(scope.departmentId());
            case TEAM -> task.getDepartmentId().equals(scope.departmentId())
                    && (scope.teamMemberIds().contains(task.getResponsibleUserId())
                    || activeRelations(task.getId()).stream()
                            .anyMatch(userId -> scope.teamMemberIds().contains(userId)));
            case SELF -> task.getDepartmentId().equals(scope.departmentId())
                    && (task.getResponsibleUserId() == actor
                    || activeRelations(task.getId()).contains(actor));
            case SELF_ANY -> task.getResponsibleUserId() == actor
                    || activeRelations(task.getId()).contains(actor);
            case OWNER -> task.getResponsibleUserId() == actor
                    && (scope.departmentId() == null
                    || task.getDepartmentId().equals(scope.departmentId()));
            case NONE -> false;
        };
    }

    private List<Long> activeRelations(long taskId) {
        List<Long> ids = new ArrayList<>();
        relations.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId)
                .forEach(relation -> ids.add(relation.getUserId()));
        return ids;
    }

    private String ownershipSnapshot(Task task) {
        return task.getId() + "|" + task.getStatus() + "|" + task.getDepartmentId()
                + "|" + task.getResponsibleUserId() + "|" + task.getCompletedTime();
    }

    @Test
    void auditRequiresLegacyRankAndNeverSelf() {
        // 保留非 hier 的历史审核辅助方法；生产审核资格只认 TaskReviewerResolver。
        UserFact lead = new UserFact(TEAM_LEAD, Role.TEAM_LEAD);
        assertThat(PermissionEvaluator.canAudit(lead, employee, (actor, target) -> true)).isTrue();
        assertThat(PermissionEvaluator.canAudit(lead, employee)).isFalse();
        assertThat(PermissionEvaluator.canAudit(lead, employee, (actor, target) -> false)).isFalse();
        assertThat(PermissionEvaluator.allows(lead, PermissionCriterion.crt,
                ResourceFacts.ownedBy(employee))).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, employee)).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, peer)).isFalse();
        assertThat(PermissionEvaluator.canAudit(employee, lead)).isFalse();
        assertThat(PermissionEvaluator.canAudit(new UserFact(14, Role.ADMIN),
                new UserFact(15, Role.FOUNDER))).isFalse();
    }

    @Test
    void adminAdmissionAndCompanyConfigurationAreDistinct() {
        for (Role role : Role.values()) {
            assertThat(PermissionEvaluator.canEnterAdmin(role)).isEqualTo(role == Role.ADMIN);
            assertThat(PermissionEvaluator.canConfigureCompanyTasks(role))
                    .isEqualTo(role == Role.ADMIN || role == Role.FOUNDER);
        }
    }

    @Test
    void companyTaskConfigurationRejectsNullRole() {
        assertThat(PermissionEvaluator.canConfigureCompanyTasks(null)).isFalse();
    }
}
