package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.RolePermissionTest.FakeActorFacts;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.tests.shared.FakeOrganizationFacts;
import com.pandora.server.tests.shared.SqlCaptureStatementInspector;

import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;

import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.organization.OrganizationFacts;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionCriteria;
import com.pandora.server.services.TaskModule.TaskActorFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import jakarta.persistence.EntityManager;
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

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;

/**
 * 首页「公司十大任务」的 SQLite 真实 SQL 验证。
 *
 * <p>本机没有隔离 MySQL 测试库时，这条测试仍会经过 Hibernate 解析 JPQL、生成并执行
 * SQLite SQL，而不是对着 mock 的返回值自证。它验证：只查本人有效关联、未逻辑删除、
 * 只取进行中、东八区业务日零点起、查看范围、截止时间/id 排序，以及 limit 在过滤排序之后。
 *
 * <p>SQLite 只用于测试，不是生产数据库；Flyway 迁移仍是 MySQL。MySQL 上的同一查询
 * 还应在 CI 的隔离测试库重跑。测试库为每次 JVM 独立的内存 SQLite，不连接开发库。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.jpa.properties.hibernate.session_factory.statement_inspector="
                + "com.pandora.server.tests.shared.SqlCaptureStatementInspector",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-sqlite-test-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(TaskUpcomingHomeSqliteTest.Beans.class)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (100,'任务部','ENABLED')",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (200,'无效关联部','ENABLED')",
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
                + "created_time TIMESTAMP NOT NULL)",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "task_id BIGINT NOT NULL, user_id BIGINT NOT NULL, "
                + "display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
public class TaskUpcomingHomeSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    private static final long ADMIN = 1L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;

    private static final String DATABASE_URL = "jdbc:sqlite:file:task-upcoming-home-"
            + UUID.randomUUID() + "?mode=memory&cache=shared";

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
    private TaskUserService service;

    @Autowired
    private EntityManager entityManager;

    @BeforeEach
    void resetSqlCapture() {
        SqlCaptureStatementInspector.clear();
    }

    @Test
    @DisplayName("SQLite 真实 SQL：先按日期/有效关联/状态过滤，再按截止时间/id 排序并 limit 10")
    void filtersSortsAndLimitsInRealSql() {
        // 这些任务都排在有效任务之前，若先 limit 再过滤就会挤掉真实结果。
        Task yesterday = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 15, 23, 59, 59));
        assign(yesterday, TEAM_LEAD);

        Task earlyToday = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 0, 10));
        assign(earlyToday, TEAM_LEAD);

        Task invalidRelation = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 0, 20));
        assign(invalidRelation, TEAM_LEAD);

        Task noRelation = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 0, 30));
        assign(noRelation, EMPLOYEE);

        Task adminCreated = task(ADMIN, LocalDateTime.of(2026, 10, 16, 0, 40));
        assign(adminCreated, TEAM_LEAD);

        // 更早到期的非进行中任务：状态过滤必须先于 limit，不能先取十条再筛状态。
        Task closedBefore = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 0, 45),
                TaskStatus.CLOSED);
        Task pendingBefore = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 0, 50),
                TaskStatus.PENDING_REVIEW);
        assign(closedBefore, TEAM_LEAD);
        assign(pendingBefore, TEAM_LEAD);

        Task midnight = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 0, 0));
        Task todayEarly = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 8, 0));
        Task tomorrow = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 17, 9, 0));
        Task tieFirst = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 18, 9, 0));
        Task tieSecond = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 18, 9, 0));
        Task tieThird = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 18, 9, 0));
        Task day19 = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 19, 9, 0));
        Task day20 = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 20, 9, 0));
        Task day21 = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 21, 9, 0));
        Task day22 = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 22, 9, 0));
        Task day23 = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 23, 9, 0));
        Task day24 = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 24, 9, 0));
        List<Task> eligible = List.of(
                midnight, todayEarly, tomorrow, tieFirst, tieSecond, tieThird,
                day19, day20, day21, day22, day23, day24);
        for (Task task : eligible) {
            assign(task, TEAM_LEAD);
        }
        flushAndClear();

        // 失效关联不进入候选；任务本身不再有独立 disabled。
        relations.findByTaskIdAndUserId(invalidRelation.getId(), TEAM_LEAD)
                .orElseThrow().disable();
        flushAndClear();
        SqlCaptureStatementInspector.clear();

        List<Long> actual = summaryIds(service.upcomingHome(TEAM_LEAD));

        assertEquals(ids(List.of(
                midnight, earlyToday, adminCreated, todayEarly, tomorrow,
                tieFirst, tieSecond, tieThird, day19, day20)), actual,
                "独立删除已退役；有效关联与今日边界先过滤，再排序并 limit");

        String sql = taskSelect();
        String lower = sql.toLowerCase();
        int where = lower.indexOf(" where ");
        int orderBy = lower.indexOf(" order by ");
        int limit = lower.indexOf(" limit ");
        assertTrue(where >= 0 && where < orderBy && orderBy < limit,
                "过滤、排序、limit 必须按此顺序出现在同一条 SQL：" + sql);
        String ordering = lower.substring(orderBy);
        assertTrue(lower.contains("status"), "状态过滤在 SQL 内：" + sql);
        assertTrue(ordering.contains("effective_end_time"), "对外截止时间参与排序：" + sql);
        assertTrue(ordering.contains("id"), "任务 id 稳定兜底：" + sql);
        assertFalse(ordering.contains("effective_end_time desc") || ordering.contains("id desc"),
                "两个排序键都是升序（SQLite 省略 ASC 即升序）：" + sql);
        assertFalse(ordering.contains("status"), "状态不参与本场景排序：" + sql);
        assertTrue(lower.contains("task_user"), "关联子查询在 SQL 内：" + sql);
        assertTrue(lower.contains("disabled"), "删除与失效关联在 SQL 内过滤：" + sql);
        assertEquals(10, actual.size(), "上限由 SQL 的 limit 完成，服务层不做二次补足");
    }

    @Test
    @DisplayName("真实 SQL：跨部门失效关联在前也不占候选/首页名额，total 只算当前可见")
    void invalidEarlierAssociationsDoNotConsumePaginationOrHomeSlots() {
        for (int i = 0; i < 12; i++) {
            Task invalid = taskInDepartment(ADMIN, 200,
                    LocalDateTime.of(2026, 10, 16, 0, i));
            assign(invalid, TEAM_LEAD);
            flushAndClear();
        }
        Task firstValid = taskInDepartment(ADMIN, 100,
                LocalDateTime.of(2026, 10, 17, 9, 0));
        Task secondValid = taskInDepartment(ADMIN, 100,
                LocalDateTime.of(2026, 10, 18, 9, 0));
        assign(firstValid, TEAM_LEAD);
        assign(secondValid, TEAM_LEAD);
        flushAndClear();

        assertEquals(List.of(firstValid.getId(), secondValid.getId()),
                summaryIds(service.homeTopTen(TEAM_LEAD)),
                "首页先按当前查看谓词过滤，再 limit");
        var candidates = service.candidateTasks(TEAM_LEAD, 0, 1);
        assertEquals(1, candidates.items().size(), "分页 limit 在过滤之后");
        assertEquals(2, candidates.total(), "total 与当前可见集合同源");
        assertEquals(List.of(firstValid.getId(), secondValid.getId()),
                summaryIds(service.upcomingHome(TEAM_LEAD)),
                "失效关联不占首页十条名额");
        assertEquals(14, relations.findAll().size(), "读取不删除既有关系行");
    }

    @Test
    @DisplayName("SQLite 真实 SQL：关联可见准则可看到上级创建但关联给本人的任务")
    void associationViewScopeStillRequiresActiveRelation() {
        Task assigned = task(ADMIN, LocalDateTime.of(2026, 10, 17, 9, 0));
        assign(assigned, EMPLOYEE);
        task(ADMIN, LocalDateTime.of(2026, 10, 18, 9, 0));
        flushAndClear();
        SqlCaptureStatementInspector.clear();

        assertEquals(List.of(assigned.getId()), summaryIds(service.upcomingHome(EMPLOYEE)));
    }

    @Test
    @DisplayName("SQLite 真实 SQL：首页按对外截止排序，全天任务取业务日末尾")
    void upcomingHomeOrdersByEffectiveDeadline() {
        Task allDay = allDayTask(TEAM_LEAD,
                LocalDateTime.of(2026, 10, 16, 8, 0),
                LocalDateTime.of(2026, 10, 16, 9, 0),
                LocalDateTime.of(2026, 10, 15, 9, 0));
        Task normal = task(TEAM_LEAD, LocalDateTime.of(2026, 10, 16, 10, 0));
        assign(allDay, TEAM_LEAD);
        assign(normal, TEAM_LEAD);
        flushAndClear();

        assertEquals(List.of(normal.getId(), allDay.getId()),
                summaryIds(service.upcomingHome(TEAM_LEAD)),
                "普通任务 10:00 截止早于全天任务当日 23:59:59.999");
    }

    private Task allDayTask(long creatorId,
                            LocalDateTime start,
                            LocalDateTime end,
                            LocalDateTime createdTime) {
        ZoneOffset zone = ZoneOffset.ofHours(8);
        Task task = Task.create("全天-" + end, "详情", creatorId, 100, creatorId,
                start.toInstant(zone), end.toInstant(zone),
                TaskStatus.IN_PROGRESS, createdTime.toInstant(zone), true);
        task.applyEffectiveEndTime(
                end.toLocalDate().plusDays(1).atStartOfDay().toInstant(zone).minusMillis(1));
        return tasks.save(task);
    }

    private Task task(long creatorId, LocalDateTime endTime) {
        return task(creatorId, endTime, TaskStatus.IN_PROGRESS);
    }

    private Task taskInDepartment(long creatorId, int departmentId, LocalDateTime endTime) {
        ZoneOffset zone = ZoneOffset.ofHours(8);
        return tasks.save(Task.create(
                "任务-" + departmentId + "-" + endTime, "详情", creatorId, departmentId, creatorId,
                endTime.minusHours(2).toInstant(zone), endTime.toInstant(zone),
                TaskStatus.IN_PROGRESS, endTime.minusDays(1).toInstant(zone)));
    }

    private Task task(long creatorId, LocalDateTime endTime, TaskStatus status) {
        ZoneOffset zone = ZoneOffset.ofHours(8);
        return tasks.save(Task.create(
                "任务-" + status + "-" + endTime,
                "详情",
                creatorId,
                100,
                creatorId,
                endTime.minusHours(2).toInstant(zone),
                endTime.toInstant(zone),
                status,
                endTime.minusDays(1).toInstant(zone)));
    }

    private void assign(Task task, long userId) {
        relations.save(TaskUser.create(task.getId(), userId));
    }

    private void flushAndClear() {
        entityManager.flush();
        entityManager.clear();
    }

    private static List<Long> ids(List<Task> tasks) {
        return tasks.stream().map(Task::getId).toList();
    }

    private static List<Long> summaryIds(List<TaskSummaryResponse> summaries) {
        return summaries.stream().map(TaskSummaryResponse::id).toList();
    }

    private String taskSelect() {
        return SqlCaptureStatementInspector.statements().stream()
                .filter(statement -> statement.toLowerCase().contains(" from task "))
                .findFirst()
                .orElseThrow(() -> new AssertionError("没有捕获到任务查询 SQL"));
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class Beans {

        @Bean
        TaskActorFacts actorFacts() {
            return new FakeActorFacts()
                    .admin(ADMIN)
                    .teamLead(TEAM_LEAD)
                    .employee(EMPLOYEE);
        }

        @Bean
        PermissionCriteria permissionCriteria() {
            // 团队长只认创建者：使「本人关联但无查看权限」的任务被 SQL 排除。
            return FakePermissionCriteria.authoritativeMatrix()
                    .put(Role.TEAM_LEAD, PermissionOperation.view,
                            PermissionResource.task, PermissionCriterion.crt);
        }

        @Bean
        OrganizationFacts organizationFacts() {
            return new FakeOrganizationFacts().user(ADMIN).user(TEAM_LEAD).user(EMPLOYEE);
        }

        @Bean
        BusinessTime businessTime() {
            return new BusinessTime(Clock.fixed(
                    Instant.parse("2026-10-16T02:00:00Z"),
                    ZoneId.of("UTC")), ZoneOffset.ofHours(8));
        }

        @Bean
        FakeTaskOrganizationFacts taskOrganizationFacts() {
            return new FakeTaskOrganizationFacts()
                    .person(ADMIN, Role.ADMIN, true, null, null)
                    .person(TEAM_LEAD, Role.TEAM_LEAD, true, 100, 20)
                    .person(EMPLOYEE, Role.EMPLOYEE, true, 100, 20)
                    .department(100, TEAM_LEAD, true)
                    .team(20, 100, TEAM_LEAD, true);
        }

        @Bean
        OrganizationHierarchy organizationHierarchy(FakeTaskOrganizationFacts facts) {
            return new OrganizationHierarchy(facts);
        }

        @Bean
        com.pandora.server.services.UserModule.UserLifecycleLockPort userLifecycleLock() {
            return ignored -> { };
        }

        @Bean
        TaskPermission taskPermission(TaskUserRepository relations, FakeTaskOrganizationFacts facts,
                                      OrganizationHierarchy hierarchy) {
            return new TaskPermission(facts, hierarchy,
                    new com.pandora.server.services.TaskModule.TaskReviewerResolver(facts, hierarchy), relations,
                    FakePermissionCriteria.authoritativeMatrix());
        }

        @Bean
        TaskWriteDepartmentLock taskWriteDepartmentLock(TaskRepository tasks,
                                                        DepartmentRepository departments) {
            return new TaskWriteDepartmentLock(tasks, departments);
        }

        @Bean
        TaskUserService taskUserService(TaskUserRepository relations,
                                        TaskRepository tasks,
                                        TaskPermission permission,
                                        OrganizationFacts organization,
                                        BusinessTime businessTime,
                                        TaskWriteDepartmentLock writeLock) {
            return new TaskUserService(new com.pandora.server.services.TaskUserModule.TaskUserOperations(
                    relations, tasks, permission, organization, businessTime, ignored -> {
                    }, new com.pandora.server.services.TagTargetModule.TagProjection(org.mockito.Mockito.mock(com.pandora.server.repositories.TagTargetRepository.TagTargetRepository.class)),
                    com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP,
                    org.mockito.Mockito.mock(com.pandora.server.services.NotificationModule.NotificationOperations.class),
                    writeLock));
        }
    }
}
