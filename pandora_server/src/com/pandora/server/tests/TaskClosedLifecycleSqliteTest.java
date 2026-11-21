package com.pandora.server.tests;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.OrganizationFacts;
import com.pandora.server.services.PermissionCriteria;
import com.pandora.server.services.RelationLifecycleService;
import com.pandora.server.services.ServerClock;
import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TaskPermission;
import com.pandora.server.services.TaskReviewPolicy;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 已关闭任务终态的 SQLite 事务验证。
 *
 * <p>测试类关闭测试级事务：每个服务调用自己开启并提交/回滚事务，失败后重新从数据库
 * 读取，能证明「任务与关系都没有被失败请求改写」，而不是只看到同一持久化上下文里的对象。
 * 生产数据库仍是 MySQL；SQLite 只用于本机事务回归。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-q109-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(TaskClosedLifecycleSqliteTest.Beans.class)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, "
                + "status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, active_request_notification_id BIGINT, "
                + "created_time TIMESTAMP NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "task_id BIGINT NOT NULL, user_id BIGINT NOT NULL, "
                + "display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
class TaskClosedLifecycleSqliteTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPARTMENT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;

    private static final String DATABASE_URL = "jdbc:sqlite:file:task-q109-"
            + UUID.randomUUID() + "?mode=memory&cache=shared&busy_timeout=10000";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private TaskRepository tasks;

    @Autowired
    private TaskUserRepository relations;

    @Autowired
    private TaskService service;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Test
    @DisplayName("SQLite 事务：已关闭任务五类变更均 409，任务与关系回滚不变")
    void failedMutationsRollBackWithoutChangingTaskOrRelations() {
        long taskId = seedClosedTask();
        TaskDetailResponse before = service.detail(EMPLOYEE, taskId);

        assertCode(ErrorCode.STATE_CONFLICT, () -> service.edit(
                EMPLOYEE, taskId, TaskFixture.editRequest("改已关闭任务", at(2), at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.resubmit(
                EMPLOYEE, taskId, TaskFixture.editRequest("重提已关闭任务", at(2), at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.review(
                ADMIN, taskId, ReviewDecision.ACCEPT));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.terminate(EMPLOYEE, taskId));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.replaceAssignees(
                EMPLOYEE, taskId, List.of(EMPLOYEE)));

        assertEquals(before, service.detail(EMPLOYEE, taskId),
                "失败请求不改变任务内容、状态、完成时间与关联人");
        assertEquals(List.of(TEAM_LEAD), relationUserIds(taskId),
                "关联关系仍保持原样");
    }

    @Test
    @DisplayName("SQLite：已关闭任务仍可逻辑删除，关系表不被物理删除")
    void closedTaskCanStillBeLogicallyDeleted() {
        long taskId = seedClosedTask();

        service.disable(EMPLOYEE, taskId);

        assertTrue(tasks.findByIdAndDisabledFalse(taskId).isEmpty(), "删除后任务不再可见");
        TaskUser relation = relations.findByTaskIdAndUserId(taskId, TEAM_LEAD).orElseThrow();
        assertTrue(relation.isDisabled(), "逻辑删除任务不物理删除关系行，但必须置失效");
        assertNull(relation.getDisplayOrder());
    }

    @Test
    void closureApprovalAndRejectionPersistAcrossTransactions() {
        long taskId = service.create(EMPLOYEE, TaskFixture.createRequest(
                "关闭事务", TaskFixture.at(1), TaskFixture.at(5))).task().id();
        // 关联人在接受之前设好：接受后再改会按编辑重新判定，任务回到待审核。
        service.replaceAssignees(EMPLOYEE, taskId, List.of(TEAM_LEAD));
        service.review(TEAM_LEAD, taskId, ReviewDecision.ACCEPT);
        var pending = service.terminate(EMPLOYEE, taskId);
        assertEquals(TaskStatus.TO_BE_CLOSED, service.detail(EMPLOYEE, taskId).status());
        assertNull(pending.completedTime());
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.edit(EMPLOYEE, taskId,
                TaskFixture.editRequest("不允许", TaskFixture.at(2), TaskFixture.at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.replaceAssignees(EMPLOYEE, taskId, List.of()));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.disable(EMPLOYEE, taskId));
        assertEquals(pending, service.detail(EMPLOYEE, taskId));
        service.review(TEAM_LEAD, taskId, ReviewDecision.REJECT);
        assertEquals(TaskStatus.IN_PROGRESS, service.detail(EMPLOYEE, taskId).status());
        assertNull(service.detail(EMPLOYEE, taskId).completedTime());
        service.terminate(EMPLOYEE, taskId);
        service.review(TEAM_LEAD, taskId, ReviewDecision.ACCEPT);
        var closed = service.detail(EMPLOYEE, taskId);
        assertEquals(TaskStatus.CLOSED, closed.status());
        org.junit.jupiter.api.Assertions.assertNotNull(closed.completedTime());
        assertEquals(List.of(TEAM_LEAD), relationUserIds(taskId));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.review(TEAM_LEAD, taskId, ReviewDecision.REJECT));
        assertEquals(closed, service.detail(EMPLOYEE, taskId));
    }

    private long seedClosedTask() {
        long[] id = new long[1];
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            Task task = tasks.save(Task.create(
                    "已关闭任务",
                    "原详情",
                    EMPLOYEE,
                    at(1),
                    at(5),
                    TaskStatus.IN_PROGRESS,
                    at(1)));
            id[0] = task.getId();
            int updated = tasks.updateStatusIfCurrent(
                    task.getId(), TaskStatus.IN_PROGRESS, TaskStatus.CLOSED, at(5));
            assertEquals(1, updated, "种子任务应转为已关闭");
            relations.save(TaskUser.create(task.getId(), TEAM_LEAD));
        });
        return id[0];
    }

    private List<Long> relationUserIds(long taskId) {
        return relations.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId).stream()
                .map(TaskUser::getUserId)
                .toList();
    }

    private static Instant at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0).toInstant(ZoneOffset.ofHours(8));
    }

    private static void assertCode(ErrorCode expected, Runnable action) {
        ApiException failure = assertThrows(ApiException.class, action::run);
        assertEquals(expected, failure.getCode());
    }

    @Test
    @DisplayName("SQLite：任务删除同事务停用 task_user 并清空 displayOrder")
    void taskDeletionInvalidatesRelationsAndClearsDisplayOrder() {
        long taskId = seedClosedTask();
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            TaskUser relation = relations.findByTaskIdAndUserId(taskId, TEAM_LEAD).orElseThrow();
            relation.showAt(1);
            relations.save(relation);
        });

        service.disable(EMPLOYEE, taskId);

        TaskUser relation = relations.findByTaskIdAndUserId(taskId, TEAM_LEAD).orElseThrow();
        assertTrue(relation.isDisabled(), "任务删除必须同事务停用关系，不能只靠读取过滤");
        assertNull(relation.getDisplayOrder(), "失效同时释放个人名单顺序槽");
        assertTrue(tasks.findByIdAndDisabledFalse(taskId).isEmpty());
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class Beans {

        @Bean
        Clock clock() {
            return Clock.fixed(
                    Instant.parse("2026-10-16T02:00:00Z"), ZoneId.of("Asia/Shanghai"));
        }

        @Bean
        BusinessTime businessTime(Clock clock) {
            return new BusinessTime(clock, ServerClock.parseBusinessOffset("+08:00"));
        }

        @Bean
        TaskActorFacts actorFacts() {
            return new FakeActorFacts()
                    .admin(ADMIN)
                    .founder(FOUNDER)
                    .departmentHead(DEPARTMENT_HEAD)
                    .teamLead(TEAM_LEAD)
                    .employee(EMPLOYEE);
        }

        @Bean
        PermissionCriteria permissionCriteria() {
            return FakePermissionCriteria.authoritativeMatrix();
        }

        @Bean
        OrganizationFacts organizationFacts() {
            return new FakeOrganizationFacts()
                    .role(ADMIN, Role.ADMIN)
                    .role(FOUNDER, Role.FOUNDER)
                    .role(DEPARTMENT_HEAD, Role.DEPARTMENT_HEAD)
                    .role(TEAM_LEAD, Role.TEAM_LEAD)
                    .role(EMPLOYEE, Role.EMPLOYEE);
        }

        @Bean
        TaskPermission taskPermission(TaskActorFacts actors,
                                      PermissionCriteria criteria,
                                      TaskUserRepository relations) {
            return new TaskPermission(actors, criteria, relations);
        }

        @Bean
        TaskReviewPolicy taskReviewPolicy() {
            return new TaskReviewPolicy();
        }

        @Bean
        UserLifecycleLockPort userLifecycleLock() {
            return ignored -> {
            };
        }

        @Bean
        RelationLifecycleService relationLifecycle(TaskUserRepository relations,
                                                   TaskRepository tasks,
                                                   TaskPermission permission,
                                                   PermissionCriteria criteria,
                                                   TaskActorFacts actors) {
            return new RelationLifecycleService(
                    relations,
                    org.mockito.Mockito.mock(UserTeamRepository.class),
                    tasks,
                    org.mockito.Mockito.mock(TeamRepository.class),
                    org.mockito.Mockito.mock(DepartmentRepository.class),
                    permission, criteria, actors,
                    org.mockito.Mockito.mock(
                            com.pandora.server.services.NotificationDeliveryCorrectionService.class));
        }

        @Bean
        TaskUserService taskUserService(TaskUserRepository relations,
                                        TaskRepository tasks,
                                        TaskPermission permission,
                                        OrganizationFacts organization,
                                        BusinessTime businessTime,
                                        UserLifecycleLockPort userLifecycleLock) {
            return new TaskUserService(
                    relations, tasks, permission, organization, businessTime, userLifecycleLock,
                    new com.pandora.server.services.TagProjection(org.mockito.Mockito.mock(com.pandora.server.repositories.TagRepository.class)));
        }

        @Bean
        TaskService taskService(TaskRepository tasks,
                                TaskPermission permission,
                                TaskActorFacts actors,
                                TaskReviewPolicy reviewPolicy,
                                TaskUserService taskUserService,
                                RelationLifecycleService relationLifecycle,
                                BusinessTime businessTime) {
            com.pandora.server.repositories.TagRepository tagRepository =
                    org.mockito.Mockito.mock(com.pandora.server.repositories.TagRepository.class);
            return new TaskService(
                    tasks, permission, actors, reviewPolicy, taskUserService, relationLifecycle, businessTime,
                    new com.pandora.server.services.TagProjection(tagRepository), tagRepository,
                    com.pandora.server.services.AdminAuditRecorder.NOOP);
        }
    }
}
