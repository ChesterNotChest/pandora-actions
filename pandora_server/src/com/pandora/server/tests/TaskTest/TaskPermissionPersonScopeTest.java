package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;

import com.pandora.server.tests.*;

import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.requests.TaskReviewRequest;

/** 人员/部门查看锚点与集合范围同源，历史创建人不是锚点。 */
public class TaskPermissionPersonScopeTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long OTHER = 6L;
    private static final long CANDIDATE = 8L;
    private static final Instant AT = Instant.parse("2026-10-01T01:00:00Z");

    private final FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
            .person(ADMIN, Role.ADMIN, true, null, null)
            .person(FOUNDER, Role.FOUNDER, true, null, null)
            .person(DEPT_HEAD, Role.DEPARTMENT_HEAD, true, 10, null)
            .person(TEAM_LEAD, Role.TEAM_LEAD, true, 10, 20)
            .person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20)
            .person(OTHER, Role.EMPLOYEE, true, 11, 21)
            .person(CANDIDATE, Role.EMPLOYEE, true, null, null)
            .department(10, DEPT_HEAD, true)
            .department(11, DEPT_HEAD, true)
            .team(20, 10, TEAM_LEAD, true)
            .team(21, 11, TEAM_LEAD, true);
    private final OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
    private final FakeTaskRepository tasks = new FakeTaskRepository();
    private final FakeTaskUserRepository relations = new FakeTaskUserRepository(tasks);
    private final TaskReviewerResolver reviewers = new TaskReviewerResolver(facts, hierarchy);
    private final TaskPermission permission =
            new TaskPermission(facts, hierarchy, reviewers, relations,
                    FakePermissionCriteria.authoritativeMatrix());

    @Test
    void viewAnchorAndArchiveFilter() {
        Task task = tasks.seed(101, OTHER, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        assertTrue(permission.canView(EMPLOYEE, task));
        assertTrue(permission.canView(TEAM_LEAD, task));
        assertTrue(permission.canView(DEPT_HEAD, task));
        assertTrue(permission.canView(FOUNDER, task));
        assertFalse(permission.canView(OTHER, task));

        facts.department(10, DEPT_HEAD, false);
        assertFalse(permission.canView(EMPLOYEE, task), "归档部门任务普通 getter 不返回");
        assertFalse(permission.canView(FOUNDER, task), "归档任务普通 getter 同样不返回");
    }

    @Test
    void noCreatorAnchorAndCandidatePoolExcluded() {
        Task task = tasks.seed(201, OTHER, TaskStatus.IN_PROGRESS,
                AT, AT.plusSeconds(3600), AT, null, 10, EMPLOYEE);
        assertFalse(permission.canView(OTHER, task), "历史创建人无查看锚点");
        assertFalse(permission.canView(CANDIDATE, task), "候选池普通人员无部门锚点");
        assertTrue(permission.canView(EMPLOYEE, task), "当前负责人提供人员锚点");
    }

    @Test
    void associatedOnlyVisibleScopeParity() {
        TaskFixture fixture = new TaskFixture();
        var first = fixture.service.create(TaskFixture.员工,
                TaskFixture.createRequest("负责人任务", TaskFixture.at(1), TaskFixture.at(5))).task();
        var second = fixture.service.create(TaskFixture.管理员,
                TaskFixture.createRequest("派发任务", TaskFixture.at(1), TaskFixture.at(6),
                        List.of(TaskFixture.员工), 10)).task();
        fixture.service.review(TaskFixture.队长, first.id(),
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.service.review(TaskFixture.创始人, second.id(),
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        var page = fixture.service.list(TaskFixture.员工, null, null, null, null,
                true, null, false, 0, 20);
        assertEquals(1, page.total(), "associatedOnly 只含当前有效关联，不并入负责人");
        assertEquals(second.id(), page.items().get(0).id(), "派发任务已成为普通关联");

        var mine = fixture.service.list(TaskFixture.员工, null, null, null, null,
                false, null, true, 0, 20);
        assertEquals(2, mine.total(), "我的任务 = 当前负责人或有效关联");
        assertTrue(mine.items().stream().map(TaskSummaryResponse::id)
                .allMatch(id -> id == first.id() || id == second.id()));
    }
}
