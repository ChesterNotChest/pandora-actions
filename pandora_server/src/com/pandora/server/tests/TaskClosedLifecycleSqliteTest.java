package com.pandora.server.tests;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.TagRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.AdminAuditRecorder;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.OrganizationFacts;
import com.pandora.server.services.OrganizationHierarchy;
import com.pandora.server.services.TagProjection;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskPermission;
import com.pandora.server.services.TaskReviewerResolver;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.BeforeEach;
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
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;

/**
 * 已完成任务终态的真实 SQLite 事务验证。
 *
 * <p>测试类关闭测试级事务：每个服务调用自行提交/回滚，失败后重新从数据库读取，
 * 能证明任务与关联都没有被失败请求改写。生产数据库仍为 MySQL；SQLite 只做本地
 * 事务/外键/JPQL 回归。旧独立删除与 disabled 断言已按新合同退役。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-task-closed-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(TaskClosedLifecycleSqliteTest.Beans.class)
@Sql(statements = {
        "DROP TABLE IF EXISTS tag_target",
        "DROP TABLE IF EXISTS tag",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "INSERT INTO department(dept_id,dept_name,leader_id,status) VALUES (10,'任务部',3,'ENABLED')",
        "INSERT INTO department(dept_id,dept_name,leader_id,status) VALUES (11,'归档部',3,'DISABLED')",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, department_id INTEGER NOT NULL, "
                + "responsible_user_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, "
                + "status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, active_request_notification_id BIGINT, "
                + "created_time TIMESTAMP NOT NULL, "
                + "FOREIGN KEY (department_id) REFERENCES department(dept_id))",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "task_id BIGINT NOT NULL, user_id BIGINT NOT NULL, "
                + "display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order), "
                + "FOREIGN KEY (task_id) REFERENCES task(id))",
        "CREATE TABLE tag (tag_id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT NOT NULL, "
                + "color_tag_HEX VARCHAR(7) NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE tag_target (id INTEGER PRIMARY KEY AUTOINCREMENT, tag_id BIGINT NOT NULL, "
                + "target_type VARCHAR(16) NOT NULL, target_id BIGINT NOT NULL, "
                + "selection_order BIGINT NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)"
})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
class TaskClosedLifecycleSqliteTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPARTMENT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final int DEPARTMENT = 10;

    private static final String DATABASE_URL = "jdbc:sqlite:file:task-closed-"
            + UUID.randomUUID() + "?mode=memory&cache=shared&busy_timeout=10000";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired TaskRepository tasks;
    @Autowired TaskUserRepository relations;
    @Autowired TaskService service;
    @Autowired org.springframework.jdbc.core.JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager transactionManager;
    @Autowired FakeTaskOrganizationFacts organization;

    @BeforeEach
    void seedOrganization() {
        organization.reset()
                .person(ADMIN, Role.ADMIN, true, null, null)
                .person(FOUNDER, Role.FOUNDER, true, null, null)
                .person(DEPARTMENT_HEAD, Role.DEPARTMENT_HEAD, true, DEPARTMENT, null)
                .person(TEAM_LEAD, Role.TEAM_LEAD, true, DEPARTMENT, 20)
                .person(EMPLOYEE, Role.EMPLOYEE, true, DEPARTMENT, 20)
                .department(DEPARTMENT, DEPARTMENT_HEAD, true)
                .team(20, DEPARTMENT, TEAM_LEAD, true);
    }

    @Test
    @DisplayName("SQLite 事务：已关闭任务变更均 409，任务与关联回滚不变")
    void failedMutationsRollBackWithoutChangingTaskOrRelations() {
        long taskId = seedClosedTask();
        TaskDetailResponse before = service.detail(EMPLOYEE, taskId);

        assertCode(ErrorCode.STATE_CONFLICT, () -> service.edit(
                EMPLOYEE, taskId, TaskFixture.editRequest("改已关闭任务", at(2), at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.resubmit(
                EMPLOYEE, taskId, TaskFixture.editRequest("重提已关闭任务", at(2), at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.review(
                TEAM_LEAD, taskId, ReviewDecision.ACCEPT));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.terminate(EMPLOYEE, taskId));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.replaceAssignees(
                EMPLOYEE, taskId, List.of(EMPLOYEE)));

        assertEquals(before, service.detail(EMPLOYEE, taskId),
                "失败请求不改变任务内容、状态、完成时间与关联人");
        assertEquals(List.of(TEAM_LEAD), relationUserIds(taskId),
                "关联关系仍保持原样");
    }

    @Test
    @DisplayName("SQLite：归档任务只能经管理员只读投影读取，普通详情和恢复入口均拒绝")
    void archivedTaskOnlyUsesAdministratorReadProjection() {
        long taskId = seedArchivedTask();

        assertCode(ErrorCode.NOT_FOUND, () -> service.detail(ADMIN, taskId));
        assertCode(ErrorCode.NOT_FOUND, () -> service.edit(ADMIN, taskId,
                TaskFixture.editRequest("改归档任务", at(2), at(6))));
        assertCode(ErrorCode.NOT_FOUND, () -> service.review(
                TEAM_LEAD, taskId, ReviewDecision.ACCEPT));
        assertCode(ErrorCode.FORBIDDEN, () -> service.archivedDetail(FOUNDER, taskId));

        TaskDetailResponse archived = service.archivedDetail(ADMIN, taskId);
        assertEquals(taskId, archived.id());
        assertEquals(TaskStatus.PENDING_REVIEW, archived.status());
        assertEquals(11, archived.departmentId());
        assertEquals(EMPLOYEE, archived.responsibleUserId());
        assertFalse(archived.reviewEligible(), "归档只读不计算审核资格");
        assertEquals(EMPLOYEE, responsibleOf(taskId));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from task_user where task_id=?", Integer.class, taskId),
                "归档读取不创建管理员关联");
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
        assertEquals(pending, service.detail(EMPLOYEE, taskId));
        service.review(TEAM_LEAD, taskId, ReviewDecision.REJECT);
        assertEquals(TaskStatus.IN_PROGRESS, service.detail(EMPLOYEE, taskId).status());
        assertNull(service.detail(EMPLOYEE, taskId).completedTime());
        service.terminate(EMPLOYEE, taskId);
        service.review(TEAM_LEAD, taskId, ReviewDecision.ACCEPT);
        var closed = service.detail(EMPLOYEE, taskId);
        assertEquals(TaskStatus.CLOSED, closed.status());
        assertNotNull(closed.completedTime());
        assertEquals(List.of(TEAM_LEAD), relationUserIds(taskId));
        assertCode(ErrorCode.STATE_CONFLICT, () -> service.review(
                TEAM_LEAD, taskId, ReviewDecision.REJECT));
        assertEquals(closed, service.detail(EMPLOYEE, taskId));
    }

    private long seedClosedTask() {
        long[] id = new long[1];
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            Task task = tasks.save(Task.create(
                    "已关闭任务",
                    "原详情",
                    EMPLOYEE,
                    DEPARTMENT,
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

    private long seedArchivedTask() {
        long[] id = new long[1];
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            Task task = tasks.save(Task.create(
                    "归档任务", "历史详情", EMPLOYEE, 11, EMPLOYEE,
                    at(1), at(5), TaskStatus.PENDING_REVIEW, at(1)));
            id[0] = task.getId();
        });
        return id[0];
    }

    private long responsibleOf(long taskId) {
        return jdbc.queryForObject(
                "select responsible_user_id from task where id=?", Long.class, taskId);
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

    @TestConfiguration(proxyBeanMethods = false)
    static class Beans {

        @Bean
        Clock clock() {
            return Clock.fixed(Instant.parse("2026-10-16T02:00:00Z"), ZoneId.of("Asia/Shanghai"));
        }

        @Bean
        BusinessTime businessTime(Clock clock) {
            return new BusinessTime(clock, ZoneOffset.ofHours(8));
        }

        @Bean
        FakeTaskOrganizationFacts taskOrganizationFacts() {
            return new FakeTaskOrganizationFacts();
        }

        @Bean
        OrganizationHierarchy organizationHierarchy(FakeTaskOrganizationFacts facts) {
            return new OrganizationHierarchy(facts);
        }

        @Bean
        TaskReviewerResolver taskReviewerResolver(FakeTaskOrganizationFacts facts,
                                                  OrganizationHierarchy hierarchy) {
            return new TaskReviewerResolver(facts, hierarchy);
        }

        @Bean
        TaskPermission taskPermission(FakeTaskOrganizationFacts facts,
                                      OrganizationHierarchy hierarchy,
                                      TaskReviewerResolver reviewers,
                                      TaskUserRepository relations) {
            return new TaskPermission(facts, hierarchy, reviewers, relations);
        }

        @Bean
        OrganizationFacts organizationFacts() {
            return new FakeOrganizationFacts()
                    .user(1).user(2).user(3).user(4).user(5);
        }

        @Bean
        UserLifecycleLockPort userLifecycleLock() {
            return ignored -> {
            };
        }

        @Bean
        TagRepository tagRepository() {
            return mock(TagRepository.class);
        }

        @Bean
        TaskNotificationService taskNotificationService() {
            return mock(TaskNotificationService.class);
        }

        @Bean
        TaskUserService taskUserService(TaskUserRepository relations, TaskRepository tasks,
                                        TaskPermission permission, OrganizationFacts organization,
                                        BusinessTime businessTime, UserLifecycleLockPort lock,
                                        TagRepository tags) {
            return new TaskUserService(relations, tasks, permission, organization, businessTime,
                    lock, new TagProjection(tags), AdminAuditRecorder.NOOP,
                    taskNotificationService());
        }

        @Bean
        TaskService taskService(TaskRepository tasks, TaskPermission permission,
                                FakeTaskOrganizationFacts facts,
                                OrganizationHierarchy hierarchy,
                                TaskReviewerResolver reviewers,
                                TaskUserService taskUserService,
                                BusinessTime businessTime, TagRepository tags,
                                TaskNotificationService notifications) {
            return new TaskService(tasks, permission, facts, hierarchy, reviewers, taskUserService,
                    businessTime, new TagProjection(tags), tags, AdminAuditRecorder.NOOP, notifications);
        }
    }
}
