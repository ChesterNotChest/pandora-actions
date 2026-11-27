package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;

import com.pandora.server.tests.*;

import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;

/**
 * 原按创建者 rank 的审核范围测试已退役，改为覆盖现行唯一审核人、锚点与状态分区。
 *
 * <p>审核人只由当前负责人、任务部门与当前组织树解析；状态只由任务状态机约束。
 * 不比较 rank、不调用旧 TaskReviewPolicy 的豁免方法。
 */
public class TaskReviewPolicyPartitionTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long OTHER_HEAD = 6L;
    private static final long OTHER_LEAD = 7L;
    private static final long OTHER_EMPLOYEE = 8L;
    private static final long DIRECT = 9L;
    private static final long NEW_LEAD = 10L;
    private static final Instant AT = Instant.parse("2026-10-01T00:00:00Z");

    private final FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
            .person(ADMIN, Role.ADMIN, true, null, null)
            .person(FOUNDER, Role.FOUNDER, true, null, null)
            .person(DEPT_HEAD, Role.DEPARTMENT_HEAD, true, 10, null)
            .person(TEAM_LEAD, Role.TEAM_LEAD, true, 10, 20)
            .person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20)
            .person(OTHER_HEAD, Role.DEPARTMENT_HEAD, true, 11, null)
            .person(OTHER_LEAD, Role.TEAM_LEAD, true, 11, 21)
            .person(OTHER_EMPLOYEE, Role.EMPLOYEE, true, 11, 21)
            .person(DIRECT, Role.EMPLOYEE, true, 10, null)
            .person(NEW_LEAD, Role.TEAM_LEAD, true, 10, 22)
            .department(10, DEPT_HEAD, true)
            .department(11, OTHER_HEAD, true)
            .team(20, 10, TEAM_LEAD, true)
            .team(21, 11, OTHER_LEAD, true)
            .team(22, 10, NEW_LEAD, true);
    private final OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
    private final TaskReviewerResolver reviewers = new TaskReviewerResolver(facts, hierarchy);
    private final FakeTaskRepository tasks = new FakeTaskRepository();
    private final FakeTaskUserRepository relations = new FakeTaskUserRepository(tasks);
    private final TaskPermission permission = new TaskPermission(
            facts, hierarchy, reviewers, relations, FakePermissionCriteria.authoritativeMatrix());

    @Test
    void teamDeptFounderFallback() {
        Task teamTask = seed(101, EMPLOYEE, TaskStatus.PENDING_REVIEW, 10, EMPLOYEE);
        assertEquals(TEAM_LEAD, reviewers.resolve(teamTask).orElseThrow(),
                "团队成员由团队有效负责人审核");
        assertFalse(reviewers.isCurrentReviewer(DEPT_HEAD, teamTask),
                "更远部门负责人不是唯一当前审核人");
        assertFalse(reviewers.isCurrentReviewer(FOUNDER, teamTask));

        Task directTask = seed(102, DIRECT, TaskStatus.PENDING_REVIEW, 10, DIRECT);
        assertEquals(DEPT_HEAD, reviewers.resolve(directTask).orElseThrow(),
                "部门直属成员由部门负责人审核");
        assertFalse(reviewers.isCurrentReviewer(TEAM_LEAD, directTask),
                "部门直属成员不虚构团队负责人");

        Task leadTask = seed(103, TEAM_LEAD, TaskStatus.PENDING_REVIEW, 10, TEAM_LEAD);
        assertEquals(DEPT_HEAD, reviewers.resolve(leadTask).orElseThrow(),
                "团队负责人由部门负责人审核，不选择本人");

        Task headTask = seed(104, DEPT_HEAD, TaskStatus.PENDING_REVIEW, 10, DEPT_HEAD);
        assertEquals(FOUNDER, reviewers.resolve(headTask).orElseThrow(),
                "部门负责人由创始人审核，不选择本人");

        Task founderTask = seed(105, FOUNDER, TaskStatus.PENDING_REVIEW, 10, FOUNDER);
        assertEquals(FOUNDER, reviewers.resolve(founderTask).orElseThrow(),
                "创始人兜底为本人，允许自审");
        Task adminTask = seed(106, ADMIN, TaskStatus.PENDING_REVIEW, 10, ADMIN);
        assertEquals(FOUNDER, reviewers.resolve(adminTask).orElseThrow(),
                "管理员负责人由创始人审核，不因 rank 免审");

        assertTrue(reviewers.resolve((Task) null).isEmpty());
        assertTrue(reviewers.resolve(10, null).isEmpty());
        assertTrue(reviewers.resolve(null, EMPLOYEE).isEmpty());

        // 同部门换团队：负责人不变，审核人按当前团队负责人重算。
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 22);
        assertEquals(NEW_LEAD, reviewers.resolve(teamTask).orElseThrow());
        assertFalse(reviewers.isCurrentReviewer(TEAM_LEAD, teamTask));
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20);

        // 团队负责人空缺/离职：顺序回退部门负责人、创始人，不选同部门其他团队负责人。
        facts.team(20, 10, null, true);
        assertEquals(DEPT_HEAD, reviewers.resolve(teamTask).orElseThrow());
        facts.person(TEAM_LEAD, Role.TEAM_LEAD, false, 10, 20);
        assertEquals(DEPT_HEAD, reviewers.resolve(teamTask).orElseThrow(),
                "离职负责人被跳过，仍回退部门负责人");
        facts.person(TEAM_LEAD, Role.TEAM_LEAD, true, 10, 20);
        facts.team(20, 10, TEAM_LEAD, true);

        facts.department(10, null, true);
        assertEquals(TEAM_LEAD, reviewers.resolve(teamTask).orElseThrow(),
                "团队成员仍有团队负责人时不到部门负责人");
        assertEquals(FOUNDER, reviewers.resolve(directTask).orElseThrow(),
                "部门直属成员的部门负责人空缺回退创始人");
        facts.person(FOUNDER, Role.FOUNDER, false, null, null);
        assertTrue(reviewers.resolve(directTask).isEmpty(),
                "没有有效创始人时安全拒绝，不猜人");
        facts.person(FOUNDER, Role.FOUNDER, true, null, null);
        facts.department(10, DEPT_HEAD, true);

        // 没有实际上级账号时仍按结构槽解析，不因账号集合变化。
        facts.removePerson(TEAM_LEAD);
        assertEquals(DEPT_HEAD, reviewers.resolve(teamTask).orElseThrow());
        facts.removePerson(DEPT_HEAD);
        assertEquals(FOUNDER, reviewers.resolve(teamTask).orElseThrow());
        facts.person(TEAM_LEAD, Role.TEAM_LEAD, true, 10, 20);
        facts.person(DEPT_HEAD, Role.DEPARTMENT_HEAD, true, 10, null);
    }

    @Test
    void oldReviewerAndGlobalRoleDenied() {
        Task task = seed(201, EMPLOYEE, TaskStatus.PENDING_REVIEW, 10, EMPLOYEE);
        assertTrue(permission.canReview(TEAM_LEAD, task));
        assertFalse(permission.canReview(DEPT_HEAD, task), "更远负责人不能越权审核");
        assertFalse(permission.canReview(FOUNDER, task), "根用户不能越过当前审核人");
        assertFalse(permission.canReview(ADMIN, task), "完全放行不绕过审核资格");
        assertFalse(permission.canReview(EMPLOYEE, task), "负责人不是当前审核人时不能自审");
        assertFalse(permission.canEdit(TEAM_LEAD, task), "审核人不是维护主体");

        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 22);
        assertFalse(permission.canReview(TEAM_LEAD, task), "旧审核人按当前事实拒绝");
        assertTrue(permission.canReview(NEW_LEAD, task));
        assertEquals(TaskStatus.PENDING_REVIEW, task.getStatus(), "判定不改变任务状态");
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20);

        Task closed = seed(202, EMPLOYEE, TaskStatus.CLOSED, 10, EMPLOYEE);
        assertFalse(permission.canReview(TEAM_LEAD, closed));
        Task accepted = seed(203, EMPLOYEE, TaskStatus.IN_PROGRESS, 10, EMPLOYEE);
        assertFalse(permission.canReview(TEAM_LEAD, accepted));
        Task rejected = seed(204, EMPLOYEE, TaskStatus.REJECTED, 10, EMPLOYEE);
        assertFalse(permission.canReview(TEAM_LEAD, rejected));
        Task closing = seed(205, EMPLOYEE, TaskStatus.TO_BE_CLOSED, 10, EMPLOYEE);
        assertTrue(permission.canReview(TEAM_LEAD, closing));

        // 没有实际上级账号只改变解析结果，不自动通过审核。
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 22);
        facts.team(22, 10, null, true);
        assertEquals(DEPT_HEAD, reviewers.resolve(task).orElseThrow(),
                "团队负责人空缺回退部门负责人");
        assertTrue(permission.canReview(DEPT_HEAD, task));
        assertFalse(permission.canReview(TEAM_LEAD, task));
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20);
        Task noLead = seed(206, EMPLOYEE, TaskStatus.PENDING_REVIEW, 10, EMPLOYEE);
        facts.team(20, 10, null, true);
        assertFalse(permission.canReview(TEAM_LEAD, noLead));
        assertTrue(permission.canReview(DEPT_HEAD, noLead));
        assertEquals(TaskStatus.PENDING_REVIEW, noLead.getStatus());
    }

    @Test
    void reviewEligibleCurrentReviewer() {
        Task pending = seed(301, EMPLOYEE, TaskStatus.PENDING_REVIEW, 10, EMPLOYEE);
        assertTrue(permission.canReview(TEAM_LEAD, pending));
        assertFalse(permission.canReview(EMPLOYEE, pending), "本人不是审核人");
        assertFalse(permission.canReview(OTHER_LEAD, pending), "无关团队不获审核");
        assertFalse(permission.canReview(DEPT_HEAD, pending), "唯一审核人之外的部门负责人不获审核");

        Task direct = seed(302, DIRECT, TaskStatus.PENDING_REVIEW, 10, DIRECT);
        assertTrue(permission.canReview(DEPT_HEAD, direct));
        assertFalse(permission.canReview(TEAM_LEAD, direct));

        Task founder = seed(303, FOUNDER, TaskStatus.PENDING_REVIEW, 10, FOUNDER);
        assertTrue(permission.canReview(FOUNDER, founder), "创始人兜底允许自审");
        assertFalse(permission.canReview(ADMIN, founder), "根同级不互为审核人");

        Task closing = seed(304, EMPLOYEE, TaskStatus.TO_BE_CLOSED, 10, EMPLOYEE);
        assertTrue(permission.canReview(TEAM_LEAD, closing));
        for (TaskStatus status : java.util.List.of(TaskStatus.IN_PROGRESS,
                TaskStatus.REJECTED, TaskStatus.CLOSED)) {
            Task task = seed(400 + status.ordinal(), EMPLOYEE, status, 10, EMPLOYEE);
            assertFalse(permission.canReview(TEAM_LEAD, task), status.name());
        }

        // 事实变化后实时重算，不复用旧响应或缓存。
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 22);
        assertFalse(permission.canReview(TEAM_LEAD, pending));
        assertTrue(permission.canReview(NEW_LEAD, pending));
        facts.person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20);

        // 投影/判定是纯读：任务、负责人、关联与状态不变。
        String owner = pending.getResponsibleUserId() + "|" + pending.getDepartmentId()
                + "|" + pending.getStatus();
        int relationsBefore = relations.findAll().size();
        for (int i = 0; i < 3; i++) {
            permission.canReview(TEAM_LEAD, pending);
            permission.currentReviewer(pending);
        }
        assertEquals(owner, pending.getResponsibleUserId() + "|" + pending.getDepartmentId()
                + "|" + pending.getStatus());
        assertEquals(relationsBefore, relations.findAll().size());

        // 非法负责人安全拒绝，不退回旧审核人或历史创建人。
        Task illegal = seed(305, EMPLOYEE, TaskStatus.PENDING_REVIEW, 10, OTHER_EMPLOYEE);
        assertTrue(permission.currentReviewer(illegal).isEmpty());
        assertFalse(permission.canReview(TEAM_LEAD, illegal));
        assertFalse(permission.canReview(OTHER_LEAD, illegal));
        assertNull(illegal.getCompletedTime());
    }

    private Task seed(long id, long creator, TaskStatus status, Integer departmentId, Long responsible) {
        return tasks.seed(id, creator, status, AT, AT.plusSeconds(3600), AT, null,
                departmentId, responsible);
    }
}
