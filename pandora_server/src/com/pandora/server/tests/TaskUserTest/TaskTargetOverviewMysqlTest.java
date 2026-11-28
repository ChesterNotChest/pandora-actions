package com.pandora.server.tests.TaskUserTest;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;




import com.pandora.server.requests.PersonCalendarOverview;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.PersonCalendarService;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 目标员工月概览的真实 SQL：目标有效关联、查看者范围、业务月截止时间与状态口径。
 *
 * <p>与任务集合测试共用真实 app_user/task/task_user；不使用公司全局完成率，
 * 也不在前端或测试里遍历分页任务。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, TaskTargetOverviewMysqlTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskTargetOverviewMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock overviewFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-16T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired PersonCalendarService overview;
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
                "overview-" + id + "-" + UUID.randomUUID().toString().substring(0, 8),
                "概览测试" + id, positionLabel(role));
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
        jdbc.update("delete from business_audit_log where actor_user_id in (" + placeholders + ")", ids);
        jdbc.update("delete from app_user where user_id in (" + placeholders + ")", ids);
        fixtureUsers.clear();
    }

    private long create(long creator, String name, List<Long> assignees) {
        return tasks.create(creator, users.inDepartment(creator, createRequest(name, "详情", at(1), at(5), assignees)))
                .task().id();
    }

    @Test void countsOnlyTargetEffectiveAssociationsWithinViewerScope() {
        var employee = user(Role.EMPLOYEE);
        var other = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee,other);

        long closed = create(employee.id(), "已关闭-" + employee.id(), List.of(employee.id()));
        tasks.review(head.id(), closed, TaskReviewRequest.ReviewDecision.ACCEPT);
        tasks.terminate(employee.id(), closed);
        tasks.review(head.id(), closed, TaskReviewRequest.ReviewDecision.ACCEPT);

        long inProgress = create(employee.id(), "进行中-" + employee.id(), List.of(employee.id()));
        tasks.review(head.id(), inProgress, TaskReviewRequest.ReviewDecision.ACCEPT);
        create(employee.id(), "待审核-" + employee.id(), List.of(employee.id()));
        long rejected = create(employee.id(), "已驳回-" + employee.id(), List.of(employee.id()));
        tasks.review(head.id(), rejected, TaskReviewRequest.ReviewDecision.REJECT);
        create(other.id(), "他人关联-" + other.id(), List.of(other.id()));

        PersonCalendarOverview result = overview.overview(head.id(), employee.id(), "2026-10");
        assertEquals(employee.id(), result.userId());
        assertEquals("2026-10", result.month());
        assertEquals(1, result.completed());
        assertEquals(2, result.executable());
        assertTrue(result.applicable());
        assertEquals("概览测试" + employee.id(), result.name());
    }

    @Test void countsTargetEffectiveAssociationsWithinViewerScopeAndMonth() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        long task = create(employee.id(), "概览月任务-" + employee.id(), List.of(employee.id()));
        tasks.review(head.id(), task, TaskReviewRequest.ReviewDecision.ACCEPT);

        PersonCalendarOverview result = overview.overview(head.id(), employee.id(), "2026-10");
        assertEquals(0, result.completed());
        assertEquals(1, result.executable());
        assertTrue(result.applicable());
        assertEquals("2026-10", result.month());
    }

    @Test void zeroDenominatorForTargetWithoutExecutableTasks() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);

        PersonCalendarOverview result = overview.overview(head.id(), employee.id(), "2026-10");
        assertEquals(0, result.completed());
        assertEquals(0, result.executable());
        assertFalse(result.applicable());
    }

    @Test void missingOrDisabledTargetIsNotFound() {
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class,
                        () -> overview.overview(head.id(), Long.MAX_VALUE, "2026-10")).getCode());

        jdbc.update("update app_user set status='DISABLED' where user_id=?", employee.id());
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class,
                        () -> overview.overview(head.id(), employee.id(), "2026-10")).getCode());
    }

    @Test void peerOrHigherOtherTargetIsForbidden() {
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class,
                        () -> overview.overview(employee.id(), peer.id(), "2026-10")).getCode());
    }
}
