package com.pandora.server.tests.TaskUserTest;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;




import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 目标任务集合的真实 SQL：目标有效关联、查看者范围、状态/日期/排序与 total 同源，
 * 以及人员级授权的自/管理员/同级/更高/缺席分支。
 *
 * <p>测试身份必须落真实 {@code app_user} 行：V26 的 {@code fk_task_user_user}
 * 是物理外键，内存 TestUsers 只提供事实，不能替代父行。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskTargetPersonMysqlTest {

    @Autowired TaskService tasks;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();

    private com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact user(Role role) {
        var user = users.create(role);
        persistUser(user.id(), role);
        return user;
    }

    private void persistUser(long id, Role role) {
        TestDatabaseFixtures.upsertUser(jdbc, id,
                "tgt-" + id + "-" + UUID.randomUUID().toString().substring(0, 8),
                "目标测试" + id, positionLabel(role));
        fixtureUsers.add(id);
    }

    private static String positionLabel(Role role) {
        return switch (role) {
            case ADMIN -> "管理员";
            case FOUNDER -> "创始人";
            case DEPARTMENT_HEAD -> "部门老总";
            case TEAM_LEAD -> "团队长";
            case EMPLOYEE -> "员工";
        };
    }

    @AfterEach
    void cleanup() {
        if (fixtureUsers.isEmpty()) {
            return;
        }
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        String placeholders = String.join(",", java.util.Collections.nCopies(fixtureUsers.size(), "?"));
        Object[] ids = fixtureUsers.toArray();
        jdbc.update("delete from task_user where user_id in (" + placeholders + ")", ids);
        jdbc.update("delete from task_user where task_id in "
                + "(select id from task where creator_id in (" + placeholders + "))", ids);
        jdbc.update("delete from task where creator_id in (" + placeholders + ")", ids);
        jdbc.update("delete from app_user where user_id in (" + placeholders + ")", ids);
        fixtureUsers.clear();
    }

    private long create(long creator, String name, List<Long> assignees) {
        return tasks.create(creator, users.inDepartment(creator, createRequest(name, "详情", at(1), at(5), assignees))).task().id();
    }

    private long inProgress(long employee, long head, String name) {
        long id = create(employee, name, List.of(employee));
        tasks.review(head, id, TaskReviewRequest.ReviewDecision.ACCEPT);
        return id;
    }

    private PageResult<TaskSummaryResponse> list(long actor, long target,
                                                 List<TaskStatus> statuses, int page, int size) {
        return tasks.list(actor, statuses, null, null, null, false, target, page, size);
    }

    @Test void supervisorReadsTargetMonthlyTasks() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        inProgress(employee.id(), head.id(), "进行中-" + employee.id());
        long closed = create(employee.id(), "将关闭-" + employee.id(), List.of(employee.id()));
        tasks.review(head.id(), closed, TaskReviewRequest.ReviewDecision.ACCEPT);
        tasks.terminate(employee.id(), closed);
        tasks.review(head.id(), closed, TaskReviewRequest.ReviewDecision.ACCEPT);
        create(employee.id(), "无关联-" + employee.id(), List.of());

        PageResult<TaskSummaryResponse> first = list(head.id(), employee.id(),
                List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED), 0, 1);
        PageResult<TaskSummaryResponse> second = list(head.id(), employee.id(),
                List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED), 1, 1);
        assertEquals(2, first.total());
        assertEquals(2, second.total());
        assertEquals(1, first.items().size());
        assertEquals(1, second.items().size());
        assertNotEquals(first.items().get(0).id(), second.items().get(0).id());
        assertTrue(first.items().get(0).name().contains("进行中")
                || first.items().get(0).name().contains("将关闭"));
        assertTrue(second.last());
        assertEquals(TaskStatus.CLOSED, second.items().get(0).status());
    }

    @Test void creatorWithoutAssignmentIsExcluded() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        create(employee.id(), "仅创建-" + employee.id(), List.of());
        long assigned = create(employee.id(), "有效关联-" + employee.id(), List.of(employee.id()));

        PageResult<TaskSummaryResponse> result = list(head.id(), employee.id(), null, 0, 20);
        assertEquals(1, result.total());
        assertEquals(assigned, result.items().get(0).id());
    }

    @Test void targetWithNoTasksReturnsEmptyPage() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        PageResult<TaskSummaryResponse> result = list(head.id(), employee.id(), null, 0, 20);
        assertTrue(result.items().isEmpty());
        assertEquals(0, result.total());
        assertTrue(result.last());
    }

    @Test void adminHierarchyAllowsLowerTargetAndRejectsPeer() {
        var employee = user(Role.EMPLOYEE);
        var founder = user(Role.FOUNDER);
        var admin = user(Role.ADMIN);
        long employeeTask = create(employee.id(), "管理员看下属-" + employee.id(), List.of(employee.id()));
        long founderTask = create(founder.id(), "管理员看同级-" + founder.id(), List.of(founder.id()));

        PageResult<TaskSummaryResponse> employeePage = list(admin.id(), employee.id(), null, 0, 20);
        assertEquals(1, employeePage.total());
        assertEquals(employeeTask, employeePage.items().get(0).id());

        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> list(admin.id(), founder.id(), null, 0, 20)).getCode());
    }

    @Test void peerOrHigherOtherTargetIsForbidden() {
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        var higher = user(Role.DEPARTMENT_HEAD);
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class, () -> list(employee.id(), peer.id(), null, 0, 20)).getCode());
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class, () -> list(employee.id(), higher.id(), null, 0, 20)).getCode());
    }

    @Test void missingOrDisabledTargetIsNotFound() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        var disabled = user(Role.EMPLOYEE);
        jdbc.update("update app_user set status='DISABLED' where user_id=?", disabled.id());
        users.remove(disabled.id());
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> list(head.id(), disabled.id(), null, 0, 20)).getCode());
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> list(head.id(), Long.MAX_VALUE, null, 0, 20)).getCode());
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class, () -> list(employee.id(), head.id(), null, 0, 20)).getCode());
    }
}
