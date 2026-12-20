package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;



import com.pandora.server.schema.Role;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskPermission.TaskViewScope;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.RolePermissionModule.PermissionCriteria;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.schema.TaskUser;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import com.pandora.server.services.shared.ApiException;

/**
 * 任务查看、维护与审核的核心锚点矩阵。
 *
 * <p>查看固定为有效负责人/关联人人员锚点与任务部门组织锚点的并集；编辑只认
 * 当前负责人；审核只认当前唯一审核人。不以历史创建人、职位或关联身份扩权。
 */
public class TaskPermissionTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long OTHER = 6L;
    private static final long OTHER_LEAD = 7L;
    private static final Instant AT = Instant.parse("2026-10-01T01:00:00Z");

    private final FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
            .person(ADMIN, Role.ADMIN, true, null, null)
            .person(FOUNDER, Role.FOUNDER, true, null, null)
            .person(DEPT_HEAD, Role.DEPARTMENT_HEAD, true, 10, null)
            .person(TEAM_LEAD, Role.TEAM_LEAD, true, 10, 20)
            .person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20)
            .person(OTHER, Role.EMPLOYEE, true, 11, 21)
            .person(OTHER_LEAD, Role.TEAM_LEAD, true, 11, 21)
            .department(10, DEPT_HEAD, true)
            .department(11, null, true)
            .team(20, 10, TEAM_LEAD, true)
            .team(21, 11, OTHER_LEAD, true);
    private final OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
    private final FakeTaskRepository tasks = new FakeTaskRepository();
    private final FakeTaskUserRepository relations = new FakeTaskUserRepository(tasks);
    private final TaskReviewerResolver reviewers = new TaskReviewerResolver(facts, hierarchy);
    private final TaskPermission permission =
            new TaskPermission(facts, hierarchy, reviewers, relations,
                    FakePermissionCriteria.authoritativeMatrix());

    @Test
    public void personAndDepartmentAnchorUnion() {
        Task employeeTask = tasks.seed(101, EMPLOYEE, TaskStatus.PENDING_REVIEW,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        Task departmentHeadTask = tasks.seed(102, DEPT_HEAD, TaskStatus.PENDING_REVIEW,
                AT, AT.plusSeconds(3600), AT, null, 10, DEPT_HEAD);

        assertTrue(permission.canView(EMPLOYEE, employeeTask), "负责人自身");
        assertTrue(permission.canView(TEAM_LEAD, employeeTask), "团队负责人是人员锚点祖先");
        assertTrue(permission.canView(DEPT_HEAD, employeeTask), "部门组织锚点");
        assertTrue(permission.canView(FOUNDER, employeeTask), "根用户");
        assertTrue(permission.canView(ADMIN, employeeTask), "根用户同级均可经部门锚点");
        assertFalse(permission.canView(OTHER, employeeTask), "无关部门普通成员");
        assertFalse(permission.canView(OTHER_LEAD, employeeTask), "其他团队负责人");

        assertTrue(permission.canView(DEPT_HEAD, departmentHeadTask));
        assertTrue(permission.canView(FOUNDER, departmentHeadTask));
        assertFalse(permission.canView(EMPLOYEE, departmentHeadTask),
                "普通成员不因同部门代表组织");

        relations.seed(103, OTHER, null);
        Task invalidCrossDepartmentAssignee = tasks.seed(103, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        assertFalse(permission.canView(OTHER, invalidCrossDepartmentAssignee),
                "跨部门关联不提供查看锚点");

        relations.seed(104, EMPLOYEE, null);
        Task validAssignee = tasks.seed(104, DEPT_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, DEPT_HEAD);
        assertTrue(permission.canView(EMPLOYEE, validAssignee),
                "有效关联人自身提供查看锚点");
    }

    @Test
    public void assigneeReadOnlyNoEdit() {
        Task task = tasks.seed(201, DEPT_HEAD, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, DEPT_HEAD);
        relations.seed(201, EMPLOYEE, null);

        assertTrue(permission.canView(EMPLOYEE, task));
        assertFalse(permission.canEdit(EMPLOYEE, task), "关联人不获得编辑权");
        assertFalse(permission.canReview(EMPLOYEE, task), "关联人不获得审核权");
    }

    @Test
    public void responsibleOnlyMaintenance() {
        Task task = tasks.seed(301, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);

        assertTrue(permission.canEdit(EMPLOYEE, task));
        assertFalse(permission.canEdit(DEPT_HEAD, task), "部门负责人不是当前负责人");
        assertFalse(permission.canEdit(FOUNDER, task), "创始人不是当前负责人");
        assertFalse(permission.canEdit(ADMIN, task), "管理员不是当前负责人");
    }

    @Test
    public void uniqueCurrentReviewerAndSelfReview() {
        Task employeeTask = tasks.seed(401, EMPLOYEE, TaskStatus.PENDING_REVIEW,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        assertEquals(TEAM_LEAD, permission.currentReviewer(employeeTask).orElseThrow(),
                "团队成员由团队负责人审核");
        assertTrue(permission.canReview(TEAM_LEAD, employeeTask));
        assertFalse(permission.canReview(DEPT_HEAD, employeeTask),
                "更远部门负责人不是当前唯一审核人");
        assertFalse(permission.canReview(FOUNDER, employeeTask),
                "根用户不能越过当前审核人");
        assertFalse(permission.canReview(EMPLOYEE, employeeTask),
                "负责人不是当前审核人时不能自审");

        Task headTask = tasks.seed(402, DEPT_HEAD, TaskStatus.PENDING_REVIEW,
                AT, AT.plusSeconds(3600), AT, null, 10, DEPT_HEAD);
        assertEquals(FOUNDER, permission.currentReviewer(headTask).orElseThrow(),
                "部门负责人由创始人审核");
        assertFalse(permission.canReview(DEPT_HEAD, headTask));
        assertTrue(permission.canReview(FOUNDER, headTask));

        Task founderTask = tasks.seed(403, FOUNDER, TaskStatus.PENDING_REVIEW,
                AT, AT.plusSeconds(3600), AT, null, 10, FOUNDER);
        assertEquals(FOUNDER, permission.currentReviewer(founderTask).orElseThrow(),
                "创始人兜底为本人");
        assertTrue(permission.canReview(FOUNDER, founderTask), "允许创始人自审兜底");
        assertFalse(permission.canReview(ADMIN, founderTask), "根同级不互为上级");

        Task inProgress = tasks.seed(404, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        assertFalse(permission.canReview(TEAM_LEAD, inProgress), "不可审核状态一律 false");
    }

    @Test
    public void completedHistoricalResponsibleUsesCurrentVisibility() {
        // 历史负责人仍存在但已调往无关部门，不是伪造的不存在外键。
        Task completed = tasks.seed(501, EMPLOYEE, TaskStatus.CLOSED,
                AT, AT.plusSeconds(3600), AT, AT.plusSeconds(1800), 10, OTHER);
        relations.seed(501, EMPLOYEE, null);

        assertTrue(permission.canView(EMPLOYEE, completed),
                "已完成任务的有效关联人仍按当前有效锚点查看");
        assertTrue(permission.canView(DEPT_HEAD, completed), "部门组织锚点仍有效");
        assertTrue(permission.canView(FOUNDER, completed), "根组织锚点仍有效");
        assertFalse(permission.canEdit(EMPLOYEE, completed), "已完成不可编辑");
        assertFalse(permission.canEdit(OTHER, completed), "跨部门历史负责人不是维护主体");
    }

    @Test
    public void unfinishedIllegalOwnerSafelyDenied() {
        Task illegal = tasks.seed(502, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, OTHER);

        assertFalse(permission.canEdit(OTHER, illegal), "跨部门负责人不是合法维护主体");
        assertFalse(permission.canView(EMPLOYEE, illegal),
                "未完成非法负责人不得以负责人身份视图；无有效关联时安全拒绝");
        assertFalse(permission.canReview(EMPLOYEE, illegal));
        assertEquals(java.util.Optional.empty(), permission.currentReviewer(illegal),
                "非法负责人不得退回历史创建人或随机选人");

        relations.seed(502, EMPLOYEE, null);
        assertTrue(permission.canView(EMPLOYEE, illegal),
                "独立有效关联人锚点仍可查看脏数据任务");
        assertFalse(permission.canEdit(EMPLOYEE, illegal),
                "有效关联人不因查看锚点获得维护权");
        assertTrue(permission.canView(DEPT_HEAD, illegal),
                "部门组织锚点仍可查看，但不能修复负责人");
        assertFalse(permission.canEdit(DEPT_HEAD, illegal));
        assertFalse(permission.canReview(DEPT_HEAD, illegal),
                "部门负责人不是唯一审核人且负责人非法");
        assertFalse(permission.canReview(EMPLOYEE, illegal));
    }

    @Test
    public void emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites() {
        Task emptyOwner = tasks.seed(701, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, null);
        Task emptyDepartment = tasks.seed(702, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, null, EMPLOYEE);
        int tasksBefore = tasks.all().size();
        int relationsBefore = relations.findAll().size();

        assertFalse(permission.canView(EMPLOYEE, emptyOwner));
        assertFalse(permission.canEdit(EMPLOYEE, emptyOwner));
        assertFalse(permission.isCurrentResponsible(EMPLOYEE, emptyOwner));
        assertFalse(permission.canReview(TEAM_LEAD, emptyOwner));
        assertTrue(permission.currentReviewer(emptyOwner).isEmpty());
        assertNull(emptyOwner.getResponsibleUserId());
        assertEquals(10, emptyOwner.getDepartmentId());

        assertFalse(permission.canView(EMPLOYEE, emptyDepartment));
        assertFalse(permission.canEdit(EMPLOYEE, emptyDepartment));
        assertFalse(permission.isCurrentResponsible(EMPLOYEE, emptyDepartment));
        assertFalse(permission.canReview(TEAM_LEAD, emptyDepartment));
        assertNull(emptyDepartment.getDepartmentId());
        assertEquals(EMPLOYEE, emptyDepartment.getResponsibleUserId());

        assertEquals(tasksBefore, tasks.all().size(), "权限读取不创建/删除任务");
        assertEquals(relationsBefore, relations.findAll().size(), "权限读取不写关联");
        assertNull(emptyOwner.getResponsibleUserId(), "不存在读时修复负责人");
        assertNull(emptyDepartment.getDepartmentId(), "不存在读时修复部门");
    }

    @Test
    public void conflictingFakeTeamMembershipIsExcludedFromSingleAndCollectionScope() {
        // 与生产端口同一事实契约：人员属于部门 11，却挂在部门 10 的团队 20。
        facts.person(12, Role.EMPLOYEE, true, 11, 20);
        assertFalse(facts.activeMemberIdsOfTeam(20).contains(12L));
        assertTrue(permission.viewScope(TEAM_LEAD).teamMemberIds().contains(EMPLOYEE));
        assertFalse(permission.viewScope(TEAM_LEAD).teamMemberIds().contains(12L),
                "集合范围不得包含团队部门矛盾成员");

        Task conflictingOwner = tasks.seed(601, 12, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, 12L);
        assertFalse(permission.canView(TEAM_LEAD, conflictingOwner),
                "单项查看也不得因矛盾团队隶属扩张");
        assertFalse(permission.canView(12L, conflictingOwner));
    }

    @Test
    public void taskMatrixStpAndMissingDenyEvenOwner() {
        FakePermissionCriteria stp = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.stp)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp);
        TaskPermission blocked = new TaskPermission(facts, hierarchy, reviewers, relations, stp);
        Task task = tasks.seed(801, EMPLOYEE, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);

        assertFalse(blocked.canView(EMPLOYEE, task), "stp 查看必须拒绝，即使本人是负责人");
        assertFalse(blocked.canEdit(EMPLOYEE, task), "stp 编辑必须拒绝，即使本人是负责人");
        assertFalse(blocked.canCreate(EMPLOYEE), "stp 创建必须拒绝");
        assertEquals(TaskViewScope.Kind.NONE, blocked.viewScope(EMPLOYEE).kind());

        TaskPermission missing = new TaskPermission(
                facts, hierarchy, reviewers, relations, new FakePermissionCriteria());
        assertFalse(missing.canView(EMPLOYEE, task), "缺格等同 stp");
        assertFalse(missing.canEdit(EMPLOYEE, task), "缺格编辑等同 stp");
        assertEquals(TaskViewScope.Kind.NONE, missing.viewScope(EMPLOYEE).kind());
    }

    @Test
    public void viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment() {
        FakePermissionCriteria slf = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.slf)
                .put(Role.ADMIN, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.slf);
        Task rootOwned = tasks.seed(810, OTHER, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, ADMIN);
        Task assignedOnly = tasks.seed(811, OTHER, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, OTHER);
        Task unrelated = tasks.seed(812, OTHER, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, OTHER);
        relations.seed(811, ADMIN, null);
        TaskPermission rootSlf = new TaskPermission(facts, hierarchy, reviewers, relations, slf);

        assertTrue(rootSlf.canView(ADMIN, rootOwned), "root slf 可看本人负责");
        assertTrue(rootSlf.canView(ADMIN, assignedOnly), "root slf 可看本人有效关联");
        assertFalse(rootSlf.canView(ADMIN, unrelated), "root slf 不看无关任务");
        assertEquals(TaskViewScope.Kind.SELF_ANY, rootSlf.viewScope(ADMIN).kind());
        assertNull(rootSlf.viewScope(ADMIN).departmentId());

        FakePermissionCriteria crt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt);
        TaskPermission rootCrt = new TaskPermission(facts, hierarchy, reviewers, relations, crt);
        assertTrue(rootCrt.canView(ADMIN, rootOwned));
        assertFalse(rootCrt.canView(ADMIN, assignedOnly), "crt 只认当前负责人");
        assertEquals(TaskViewScope.Kind.OWNER, rootCrt.viewScope(ADMIN).kind());
        assertNull(rootCrt.viewScope(ADMIN).departmentId());

        FakeTaskOrganizationFacts mismatch = new FakeTaskOrganizationFacts()
                .person(9, Role.EMPLOYEE, true, 10, 21)
                .department(10, null, true)
                .team(20, 10, 4L, true)
                .team(21, 11, 4L, true);
        OrganizationHierarchy mismatchHierarchy = new OrganizationHierarchy(mismatch);
        FakeTaskUserRepository mismatchRelations = new FakeTaskUserRepository(tasks);
        Task mismatched = tasks.seed(813, 9, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, 9L);
        FakePermissionCriteria employeeSlf = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.slf);
        TaskPermission invalid = new TaskPermission(mismatch, mismatchHierarchy,
                new TaskReviewerResolver(mismatch, mismatchHierarchy), mismatchRelations,
                employeeSlf);
        assertFalse(invalid.canView(9L, mismatched), "部门/团队错配不产生查看路径");
        assertEquals(TaskViewScope.Kind.NONE, invalid.viewScope(9L).kind());
        FakePermissionCriteria employeeCrt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt);
        TaskPermission invalidCrt = new TaskPermission(mismatch, mismatchHierarchy,
                new TaskReviewerResolver(mismatch, mismatchHierarchy), mismatchRelations,
                employeeCrt);
        assertFalse(invalidCrt.canView(9L, mismatched), "crt 也必须校验有效归属");
        assertEquals(TaskViewScope.Kind.NONE, invalidCrt.viewScope(9L).kind());

        FakeTaskOrganizationFacts stopped = new FakeTaskOrganizationFacts()
                .person(9, Role.EMPLOYEE, true, 10, 20)
                .department(10, null, true)
                .team(20, 10, null, false);
        OrganizationHierarchy stoppedHierarchy = new OrganizationHierarchy(stopped);
        FakeTaskUserRepository stoppedRelations = new FakeTaskUserRepository(tasks);
        Task stoppedTask = tasks.seed(815, 9, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, 9L);
        FakePermissionCriteria employeeViewSlf = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.slf);
        TaskPermission stoppedSlf = new TaskPermission(stopped, stoppedHierarchy,
                new TaskReviewerResolver(stopped, stoppedHierarchy), stoppedRelations,
                employeeViewSlf);
        FakePermissionCriteria employeeViewCrt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt);
        TaskPermission stoppedCrt = new TaskPermission(stopped, stoppedHierarchy,
                new TaskReviewerResolver(stopped, stoppedHierarchy), stoppedRelations,
                employeeViewCrt);
        assertFalse(stoppedSlf.canView(9L, stoppedTask), "停用团队不得留下 slf 集合范围");
        assertEquals(TaskViewScope.Kind.NONE, stoppedSlf.viewScope(9L).kind());
        assertFalse(stoppedCrt.canView(9L, stoppedTask), "停用团队不得留下 crt 集合范围");
        assertEquals(TaskViewScope.Kind.NONE, stoppedCrt.viewScope(9L).kind());

        facts.team(20, 10, TEAM_LEAD, false);
        assertFalse(permission.canView(EMPLOYEE,
                tasks.seed(814, EMPLOYEE, TaskStatus.IN_PROGRESS,
                        AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE)),
                "停用团队使负责人失效");
        assertEquals(TaskViewScope.Kind.NONE, permission.viewScope(EMPLOYEE).kind());
        facts.team(20, 10, TEAM_LEAD, true);
    }

    @Test
    public void taskMatrixGatesServiceCreateAndList() {
        TaskFixture stpFixture = new TaskFixture();
        stpFixture.criteria
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.stp)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp);
        assertThrows(com.pandora.server.services.shared.ApiException.class, () ->
                stpFixture.service.create(TaskFixture.员工,
                        TaskFixture.createRequest("stp-create", TaskFixture.at(1),
                                TaskFixture.at(5))));
        assertTrue(stpFixture.service.list(TaskFixture.员工, null, 0, 10).items().isEmpty());

        TaskFixture missingFixture = new TaskFixture();
        missingFixture.criteria.clear();
        assertThrows(com.pandora.server.services.shared.ApiException.class, () ->
                missingFixture.service.create(TaskFixture.员工,
                        TaskFixture.createRequest("missing-create", TaskFixture.at(1),
                                TaskFixture.at(5))));
        assertTrue(missingFixture.service.list(TaskFixture.员工, null, 0, 10).items().isEmpty());
    }

    @Test
    public void viewScopeDerivesFromSameAnchors() {
        TaskViewScope all = permission.viewScope(ADMIN);
        assertEquals(TaskViewScope.Kind.ALL, all.kind());

        TaskViewScope department = permission.viewScope(DEPT_HEAD);
        assertEquals(TaskViewScope.Kind.DEPARTMENT, department.kind());
        assertEquals(10, department.departmentId());

        TaskViewScope team = permission.viewScope(TEAM_LEAD);
        assertEquals(TaskViewScope.Kind.TEAM, team.kind());
        assertTrue(team.teamMemberIds().contains(EMPLOYEE));

        TaskViewScope self = permission.viewScope(EMPLOYEE);
        assertEquals(TaskViewScope.Kind.SELF, self.kind());

        facts.person(900, Role.EMPLOYEE, true, null, null);
        assertEquals(TaskViewScope.Kind.NONE, permission.viewScope(900L).kind(),
                "候选池普通人员没有任务集合锚点");
    }

    @Test
    public void canCreateReusesEffectiveAffiliation() {
        assertTrue(permission.canCreate(ADMIN), "根用户保留显式选部门语义");
        assertTrue(permission.canCreate(FOUNDER));
        assertTrue(permission.canCreate(EMPLOYEE), "有效部门直属成员可创建");
        assertTrue(permission.canCreate(TEAM_LEAD), "有效团队成员可创建");

        facts.person(15, Role.EMPLOYEE, true, 10, 21);
        assertFalse(permission.canCreate(15L), "部门与团队错配不是有效人员节点");

        facts.team(20, 10, TEAM_LEAD, false);
        assertFalse(permission.canCreate(EMPLOYEE), "停用团队成员不能创建任务");
        assertFalse(permission.canCreate(TEAM_LEAD), "停用团队负责人也不是有效节点");

        facts.person(16, Role.EMPLOYEE, true, null, null);
        assertFalse(permission.canCreate(16L), "候选池普通人员没有创建部门");

        facts.person(17, Role.EMPLOYEE, false, 10, 20);
        assertFalse(permission.canCreate(17L), "离职人员没有创建资格");
        assertFalse(permission.canCreate(999L), "不存在人员没有创建资格");
    }

    @Test
    public void targetAssociationScopeUsesEffectiveAffiliation() {
        var employee = permission.targetAssociationScope(EMPLOYEE);
        assertTrue(employee.valid());
        assertFalse(employee.aboveDepartment());
        assertEquals(10, employee.departmentId());

        var root = permission.targetAssociationScope(ADMIN);
        assertTrue(root.valid(), "在职根用户位于部门之上");
        assertTrue(root.aboveDepartment());
        assertNull(root.departmentId());

        var other = permission.targetAssociationScope(OTHER);
        assertTrue(other.valid());
        assertEquals(11, other.departmentId());

        facts.person(15, Role.EMPLOYEE, true, 10, 21);
        assertFalse(permission.targetAssociationScope(15L).valid(),
                "部门/团队错配不构成有效目标关联范围");

        facts.person(16, Role.EMPLOYEE, true, null, null);
        assertFalse(permission.targetAssociationScope(16L).valid(),
                "无部门候选池人员没有任务部门范围");

        facts.person(17, Role.EMPLOYEE, false, 10, 20);
        assertFalse(permission.targetAssociationScope(17L).valid(),
                "离职人员没有目标关联范围");

        facts.team(20, 10, TEAM_LEAD, false);
        assertFalse(permission.targetAssociationScope(EMPLOYEE).valid(),
                "停用团队成员没有目标关联范围");
    }

    @Test
    public void singleCanViewKeepsShortCircuitAndBatchUsesPreloadedAssignees() {
        TaskOrganizationFacts source = mock(TaskOrganizationFacts.class);
        OrganizationHierarchy view = mock(OrganizationHierarchy.class);
        PermissionCriteria criteria = mock(PermissionCriteria.class);
        TaskUserRepository relations = mock(TaskUserRepository.class);
        TaskRepository taskRepository = mock(TaskRepository.class);
        TaskReviewerResolver reviewerResolver = mock(TaskReviewerResolver.class);
        TaskPermission scoped = new TaskPermission(source, view, reviewerResolver,
                relations, criteria, taskRepository);

        when(view.activeDepartment(99)).thenReturn(Optional.empty());
        assertFalse(scoped.canView(5L, 501L, 99, 5L));
        verify(view, times(1)).activeDepartment(99);
        verifyNoInteractions(source, criteria, relations, taskRepository);

        TaskOrganizationFacts.DepartmentFact department =
                new TaskOrganizationFacts.DepartmentFact(10, null, true);
        when(view.activeDepartment(10)).thenReturn(Optional.of(department));
        when(source.findPerson(5L)).thenReturn(Optional.of(
                new TaskOrganizationFacts.Person(5L, Role.EMPLOYEE, true, 10, null)));
        when(criteria.criterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task))
                .thenReturn(PermissionCriterion.stp);
        assertFalse(scoped.canView(5L, 502L, 10, 6L));
        verify(view, times(1)).activeDepartment(10);
        verifyNoInteractions(relations);

        when(criteria.criterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task))
                .thenReturn(PermissionCriterion.crt);
        when(view.belongsToDepartmentOrAbove(any(), eq(10))).thenReturn(true);
        assertTrue(scoped.canView(5L, 503L, 10, 5L));
        verify(view, times(2)).activeDepartment(10);
        verifyNoInteractions(relations);

        Task task = Task.create("batch", "body", 5L, 10, 5L, AT,
                AT.plusSeconds(3600), TaskStatus.IN_PROGRESS, AT);
        org.springframework.test.util.ReflectionTestUtils.setField(task, "id", 90L);
        TaskOrganizationFacts.Snapshot snapshot = new TaskOrganizationFacts.Snapshot(
                List.of(new TaskOrganizationFacts.Person(5L, Role.EMPLOYEE, true, 10, null)),
                List.of(department), List.of());
        when(taskRepository.findActiveByIdIn(anyCollection())).thenReturn(List.of(task));
        when(relations.findActiveByTaskIdIn(anyCollection()))
                .thenReturn(List.of(TaskUser.create(90L, 6L)));
        when(criteria.criterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task))
                .thenReturn(PermissionCriterion.hie);
        when(reviewerResolver.resolveAll(any(), any()))
                .thenReturn(Map.of(90L, Optional.of(5L)));
        assertTrue(scoped.viewBatch(5L, List.of(90L), snapshot).canView(90L));
        verify(relations).findActiveByTaskIdIn(anyCollection());
        verify(relations, never()).findByTaskIdAndDisabledFalseOrderByIdAsc(anyLong());
    }

    @Test
    public void viewScopeReadsActorFactsOnceAndSharesResolution() {
        TaskOrganizationFacts source = mock(TaskOrganizationFacts.class);
        OrganizationHierarchy view = mock(OrganizationHierarchy.class);
        PermissionCriteria criteria = mock(PermissionCriteria.class);
        TaskPermission scoped = new TaskPermission(source, view,
                mock(TaskReviewerResolver.class), mock(TaskUserRepository.class), criteria);
        when(source.findPerson(5L)).thenReturn(Optional.of(
                new TaskOrganizationFacts.Person(5L, Role.EMPLOYEE, true, 10, null)));
        when(criteria.criterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task))
                .thenReturn(PermissionCriterion.hie);
        when(view.collectionScope(eq(5L), any()))
                .thenReturn(OrganizationHierarchy.CollectionScope.all(5L));

        assertEquals(TaskViewScope.Kind.ALL, scoped.viewScope(5L).kind());
        verify(source, times(1)).findPerson(5L);
        verify(criteria, times(1)).criterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task);

        clearInvocations(source, criteria, view);
        var resolution = scoped.viewScopeWithCriterion(5L);
        assertEquals(PermissionCriterion.hie, resolution.criterion());
        assertEquals(TaskViewScope.Kind.ALL, resolution.scope().kind());
        verify(source, times(1)).findPerson(5L);
        verify(criteria, times(1)).criterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task);

        clearInvocations(source);
        assertEquals(TaskViewScope.Kind.NONE,
                scoped.viewScope(5L, PermissionCriterion.stp).kind());
        verify(source, times(1)).findPerson(5L);
    }
}
