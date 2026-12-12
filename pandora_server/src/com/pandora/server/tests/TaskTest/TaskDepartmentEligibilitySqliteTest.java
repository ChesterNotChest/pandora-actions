package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.tests.shared.FakeOrganizationFacts;



import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.PersonCalendarOverview;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.shared.organization.OrganizationFacts;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.PersonCalendarService;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;

/**
 * 任务创建/派发的部门资格与目标人员有效关联的真实 SQLite 验证。
 *
 * <p>创建/派发统一走真实 {@link TaskService} 与真实仓储，关闭测试级事务：失败
 * 请求不留下任务、关联或通知半写；部门不存在、显式空、已归档、团队错配/停用时
 * 均拒绝。目标人员列表、total、月计数与筛选共用同一 SQL 谓词，不取回内存过滤。
 *
 * <p>SQLite 只提供本地事务、外键与 JPQL 回归；生产数据库仍为 MySQL，完整
 * Spring Boot 启动还受 A 的目标 schema/V49 与旧 bean 清理约束，本类不声称完成
 * 整应用启动验收。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-task-department-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(TaskDepartmentEligibilitySqliteTest.Beans.class)
@Sql(statements = {
        "DROP TABLE IF EXISTS tag_target",
        "DROP TABLE IF EXISTS tag",
        "DROP TABLE IF EXISTS task_pin",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "DROP TABLE IF EXISTS app_user",
        "CREATE TABLE app_user ("
                + "user_id INTEGER PRIMARY KEY, username TEXT NOT NULL, "
                + "password_hash TEXT NOT NULL, real_name TEXT NOT NULL, id_card TEXT, email TEXT, "
                + "birthday DATE, position_name TEXT NOT NULL, phone TEXT, mbti TEXT, "
                + "avatar_object_key TEXT, status TEXT NOT NULL, department_id INTEGER, team_id INTEGER, "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE team (team_id INTEGER PRIMARY KEY, team_name TEXT, dept_id INTEGER NOT NULL, "
                + "leader_id BIGINT, status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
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
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))",
        "CREATE TABLE task_pin (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "task_id BIGINT NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (user_id, task_id))",
        "CREATE TABLE tag (tag_id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT NOT NULL, "
                + "color_tag_HEX VARCHAR(7) NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE tag_target (id INTEGER PRIMARY KEY AUTOINCREMENT, tag_id BIGINT NOT NULL, "
                + "target_type VARCHAR(16) NOT NULL, target_id BIGINT NOT NULL, "
                + "selection_order BIGINT NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)"
})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
public class TaskDepartmentEligibilitySqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long DEPARTMENT_HEAD = 3L;
    private static final long TEAM_LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long OTHER = 6L;
    private static final long OTHER_LEAD = 7L;
    private static final int DEPARTMENT = 10;
    private static final int OTHER_DEPARTMENT = 11;
    private static final int ARCHIVED_DEPARTMENT = 12;
    private static final int TEAM = 20;
    private static final int OTHER_TEAM = 21;
    private static final int DISABLED_TEAM = 30;

    private static final String DATABASE_URL = "jdbc:sqlite:file:task-department-"
            + UUID.randomUUID() + "?mode=memory&cache=shared&busy_timeout=10000";
    private static final ZoneOffset BUSINESS = ZoneOffset.ofHours(8);

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired TaskService service;
    @Autowired TaskRepository repository;
    @Autowired TaskUserRepository relations;
    @Autowired TaskPermission permission;
    @Autowired PersonCalendarService calendar;
    @Autowired NotificationOperations notifications;
    @Autowired FakeTaskOrganizationFacts organization;
    @Autowired JdbcTemplate jdbc;

    @BeforeEach
    void seedOrganization() {
        organization.reset()
                .person(ADMIN, Role.ADMIN, true, null, null)
                .person(FOUNDER, Role.FOUNDER, true, null, null)
                .person(DEPARTMENT_HEAD, Role.DEPARTMENT_HEAD, true, DEPARTMENT, null)
                .person(TEAM_LEAD, Role.TEAM_LEAD, true, DEPARTMENT, TEAM)
                .person(EMPLOYEE, Role.EMPLOYEE, true, DEPARTMENT, TEAM)
                .person(OTHER, Role.EMPLOYEE, true, OTHER_DEPARTMENT, OTHER_TEAM)
                .person(OTHER_LEAD, Role.TEAM_LEAD, true, OTHER_DEPARTMENT, OTHER_TEAM)
                .department(DEPARTMENT, DEPARTMENT_HEAD, true)
                .department(OTHER_DEPARTMENT, OTHER_LEAD, true)
                .department(ARCHIVED_DEPARTMENT, DEPARTMENT_HEAD, false)
                .team(TEAM, DEPARTMENT, TEAM_LEAD, true)
                .team(OTHER_TEAM, OTHER_DEPARTMENT, OTHER_LEAD, true)
                .team(DISABLED_TEAM, OTHER_DEPARTMENT, OTHER_LEAD, false);
        jdbc.update("DELETE FROM app_user");
        jdbc.update("DELETE FROM team");
        jdbc.update("DELETE FROM department");
        jdbc.update("INSERT INTO department(dept_id,dept_name,leader_id,status) "
                + "VALUES (?,?,?,?)", DEPARTMENT, "任务部", DEPARTMENT_HEAD, "ENABLED");
        jdbc.update("INSERT INTO department(dept_id,dept_name,leader_id,status) "
                + "VALUES (?,?,?,?)", OTHER_DEPARTMENT, "他部", OTHER_LEAD, "ENABLED");
        jdbc.update("INSERT INTO department(dept_id,dept_name,leader_id,status) "
                + "VALUES (?,?,?,?)", ARCHIVED_DEPARTMENT, "归档部", DEPARTMENT_HEAD, "DISABLED");
        jdbc.update("INSERT INTO team(team_id,team_name,dept_id,leader_id,status) "
                + "VALUES (?,?,?,?,?)", TEAM, "任务团队", DEPARTMENT, TEAM_LEAD, "ENABLED");
        jdbc.update("INSERT INTO team(team_id,team_name,dept_id,leader_id,status) "
                + "VALUES (?,?,?,?,?)", OTHER_TEAM, "他部团队", OTHER_DEPARTMENT, OTHER_LEAD, "ENABLED");
        jdbc.update("INSERT INTO team(team_id,team_name,dept_id,leader_id,status) "
                + "VALUES (?,?,?,?,?)", DISABLED_TEAM, "停用团队", OTHER_DEPARTMENT, OTHER_LEAD,
                "DISABLED");
        insertUser(ADMIN, "管理员", null, null);
        insertUser(FOUNDER, "创始人", null, null);
        insertUser(DEPARTMENT_HEAD, "部门老总", DEPARTMENT, null);
        insertUser(TEAM_LEAD, "团队长", DEPARTMENT, TEAM);
        insertUser(EMPLOYEE, "员工", DEPARTMENT, TEAM);
        insertUser(OTHER, "他部员工", OTHER_DEPARTMENT, OTHER_TEAM);
        insertUser(OTHER_LEAD, "他部团队长", OTHER_DEPARTMENT, OTHER_TEAM);
    }

    @Test
    @DisplayName("创建/派发：缺失、空、不存在与归档部门均拒绝，真实事务不留半写")
    void createAndDispatchRejectInvalidDepartmentWithoutWrites() {
        long tasks = taskCount();
        long relationsBefore = relationCount();

        assertDepartmentValidation(() -> service.create(ADMIN, create("根缺省", null)));
        assertDepartmentValidation(() -> service.create(FOUNDER, create("根空部门", null)));
        assertDepartmentValidation(() -> service.create(ADMIN, request("根不存在", 999)));
        assertDepartmentValidation(() -> service.create(FOUNDER, request("根归档", ARCHIVED_DEPARTMENT)));
        assertDepartmentValidation(() -> service.create(EMPLOYEE, request("普通伪造", OTHER_DEPARTMENT)));

        organization.person(900L, Role.EMPLOYEE, true, null, null);
        assertDepartmentValidation(() -> service.create(900L, request("无部门普通人员", DEPARTMENT)));

        organization.person(901L, Role.EMPLOYEE, true, DEPARTMENT, OTHER_TEAM);
        ApiException mismatch = assertThrows(ApiException.class,
                () -> service.create(901L, request("部门团队错配", DEPARTMENT)));
        assertEquals(ErrorCode.FORBIDDEN, mismatch.getCode(),
                "错配团队人员没有创建资格");

        organization.person(902L, Role.EMPLOYEE, true, OTHER_DEPARTMENT, DISABLED_TEAM);
        ApiException disabledTeam = assertThrows(ApiException.class,
                () -> service.create(902L, request("停用团队", OTHER_DEPARTMENT)));
        assertEquals(ErrorCode.FORBIDDEN, disabledTeam.getCode(),
                "停用团队人员没有创建资格");

        assertEquals(tasks, taskCount(), "拒绝后不留下任务");
        assertEquals(relationsBefore, relationCount(), "拒绝后不留下关联");
        verifyNoInteractions(notifications);

        var employeeTask = service.create(EMPLOYEE,
                TaskFixture.createRequest("员工有效部门", TaskFixture.at(1), TaskFixture.at(5),
                        List.of(EMPLOYEE), DEPARTMENT)).task();
        assertEquals(Integer.valueOf(DEPARTMENT), employeeTask.departmentId());
        assertEquals(EMPLOYEE, employeeTask.responsibleUserId());
        assertEquals(tasks + 1, taskCount());
        assertEquals(relationsBefore + 1, relationCount());

        var dispatched = service.create(ADMIN,
                TaskFixture.createRequest("顶层显式派发", TaskFixture.at(1), TaskFixture.at(6),
                        List.of(EMPLOYEE), OTHER_DEPARTMENT)).task();
        assertEquals(Integer.valueOf(OTHER_DEPARTMENT), dispatched.departmentId(),
                "根用户使用显式选择的部门，不读取空部门或个人归属");
        assertEquals(ADMIN, dispatched.creatorId());
        assertEquals(ADMIN, dispatched.responsibleUserId());
        assertEquals(List.of(EMPLOYEE), dispatched.assigneeIds());
        assertEquals(TaskStatus.IN_PROGRESS, dispatched.status());
        assertEquals(tasks + 2, taskCount());
        assertEquals(relationsBefore + 2, relationCount());
    }

    @Test
    @DisplayName("目标人员有效关联：列表/日期计数/日历同源，调岗恢复与停用关系不复活")
    void targetPersonEffectiveAffiliationDrivesListTotalAndCalendar() {
        long oldDepartment = seedTask("原部门进行中", DEPARTMENT, OTHER, OTHER,
                TaskStatus.IN_PROGRESS, at(1), at(5), at(1));
        long newDepartment = seedTask("新部门进行中", OTHER_DEPARTMENT, OTHER, OTHER,
                TaskStatus.IN_PROGRESS, at(1), at(6), at(1));
        long closed = seedTask("新部门已完成", OTHER_DEPARTMENT, OTHER, OTHER,
                TaskStatus.CLOSED, at(1), at(7), at(1));
        long disabledRelation = seedTask("失效关联", OTHER_DEPARTMENT, OTHER, OTHER,
                TaskStatus.IN_PROGRESS, at(1), at(8), at(1));
        long pending = seedTask("待审核", OTHER_DEPARTMENT, OTHER, OTHER,
                TaskStatus.PENDING_REVIEW, at(1), at(9), at(1));
        long outsideMonth = seedTask("九月任务", OTHER_DEPARTMENT, OTHER, OTHER,
                TaskStatus.IN_PROGRESS,
                Instant.parse("2026-09-01T01:00:00Z"), Instant.parse("2026-09-30T01:00:00Z"),
                Instant.parse("2026-09-01T01:00:00Z"));
        long rootTask = seedTask("根关联任务", OTHER_DEPARTMENT, OTHER, OTHER,
                TaskStatus.IN_PROGRESS, at(1), at(10), at(1));
        long historyOwner = seedTask("历史负责人无关联", OTHER_DEPARTMENT, OTHER, EMPLOYEE,
                TaskStatus.CLOSED, at(1), at(11), at(1));

        link(oldDepartment, EMPLOYEE, 3);
        link(newDepartment, EMPLOYEE, null);
        link(closed, EMPLOYEE, null);
        link(disabledRelation, EMPLOYEE, null);
        link(pending, EMPLOYEE, null);
        link(outsideMonth, EMPLOYEE, null);
        link(rootTask, ADMIN, null);
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=?", disabledRelation);

        List<TaskStatus> executed = List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED);
        Instant from = business().startOfMonth(YearMonth.of(2026, 10));
        Instant to = business().startOfNextMonth(YearMonth.of(2026, 10));

        // 目标人员仍在原部门：只计原部门任务，旧关系行不因 disabled=false 就有效。
        assertEquals(List.of(oldDepartment), listIds(ADMIN, EMPLOYEE, executed, from, to, 0, 20));
        assertEquals(1, listTotal(ADMIN, EMPLOYEE, executed, from, to, 0, 20));
        assertEquals(1, count(executed, EMPLOYEE, from, to));
        assertCalendar(ADMIN, EMPLOYEE, 0, 1);
        assertEquals(List.of(rootTask), listIds(ADMIN, ADMIN, executed, from, to, 0, 20),
                "根用户位于部门之上，其保留关联仍有效");
        assertEquals(1, count(executed, ADMIN, from, to));

        // 调岗到新部门：旧部门保留关联失效，新部门关系立即生效。
        move(EMPLOYEE, OTHER_DEPARTMENT, OTHER_TEAM);
        var page0 = list(ADMIN, EMPLOYEE, executed, from, to, 0, 1);
        var page1 = list(ADMIN, EMPLOYEE, executed, from, to, 1, 1);
        assertEquals(2, page0.getTotalElements());
        assertEquals(2, page1.getTotalElements(), "total 与分页同源");
        assertEquals(1, page0.getContent().size());
        assertEquals(1, page1.getContent().size());
        assertEquals(List.of(newDepartment, closed),
                List.of(page0.getContent().get(0).id(), page1.getContent().get(0).id()));
        assertFalse(page0.getContent().get(0).id().equals(page1.getContent().get(0).id()));
        assertTrue(page1.isLast());
        assertEquals(2, count(executed, EMPLOYEE, from, to));
        assertCalendar(ADMIN, EMPLOYEE, 1, 2);
        assertFalse(listIds(ADMIN, EMPLOYEE, executed, from, to, 0, 20)
                .contains(outsideMonth), "九月任务不进入十月计数");
        assertFalse(listIds(ADMIN, EMPLOYEE, executed, from, to, 0, 20)
                .contains(historyOwner), "已完成任务的历史负责人不等于目标有效关联");

        // 部门/团队错配或停用团队时不构成有效节点，SQL 与实际仓储结果都不计。
        move(EMPLOYEE, OTHER_DEPARTMENT, TEAM);
        assertEquals(0, repositoryTotal(ADMIN, EMPLOYEE, executed, from, to));
        assertEquals(0, count(executed, EMPLOYEE, from, to));
        move(EMPLOYEE, OTHER_DEPARTMENT, DISABLED_TEAM);
        assertEquals(0, repositoryTotal(ADMIN, EMPLOYEE, executed, from, to));
        assertEquals(0, count(executed, EMPLOYEE, from, to));

        // 回到原部门：既有普通关联依法恢复，行与 display_order 均未清理。
        move(EMPLOYEE, DEPARTMENT, TEAM);
        assertEquals(List.of(oldDepartment), listIds(ADMIN, EMPLOYEE, executed, from, to, 0, 20));
        assertEquals(1, count(executed, EMPLOYEE, from, to));
        var retained = relations.findByTaskIdAndUserId(oldDepartment, EMPLOYEE).orElseThrow();
        assertEquals(3, retained.getDisplayOrder());
        assertFalse(retained.isDisabled());

        // 目标人员筛选只在既有可见范围内收窄，不授予跨部门查看权。
        assertEquals(0, repositoryTotalWithVisibility(EMPLOYEE, executed, from, to, false,
                -1, 8L));
        assertEquals(0, repositoryTotalWithVisibility(EMPLOYEE, executed, from, to, false,
                DEPARTMENT, 8L));

        // 显式移除后即使资格恢复也不复活，但关系行与顺序仍保留。
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=?", oldDepartment);
        move(EMPLOYEE, OTHER_DEPARTMENT, OTHER_TEAM);
        move(EMPLOYEE, DEPARTMENT, TEAM);
        assertEquals(0, listTotal(ADMIN, EMPLOYEE, executed, from, to, 0, 20),
                "已移除关联不得复活；其余新部门关系此时因调岗失效");
        var removed = relations.findByTaskIdAndUserId(oldDepartment, EMPLOYEE).orElseThrow();
        assertTrue(removed.isDisabled());
        assertEquals(3, removed.getDisplayOrder(), "失效关系行与顺序保留，不清理");
    }

    private void assertCalendar(long actor, long target, long completed, long executable) {
        PersonCalendarOverview overview = calendar.overview(actor, target, "2026-10");
        assertEquals(completed, overview.completed());
        assertEquals(executable, overview.executable());
        assertEquals(executable > 0, overview.applicable());
    }

    private void assertDepartmentValidation(Runnable action) {
        ApiException failure = assertThrows(ApiException.class, action::run);
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("departmentId"),
                "部门校验必须定位 departmentId：" + failure.getMessage());
    }

    private TaskCreateRequest create(String name, Integer departmentId) {
        return TaskFixture.createRequest(name, TaskFixture.at(1), TaskFixture.at(5),
                List.of(EMPLOYEE), departmentId);
    }

    private TaskCreateRequest request(String name, int departmentId) {
        return create(name, Integer.valueOf(departmentId));
    }

    private Page<com.pandora.server.requests.TaskListRow> list(long actor, long target,
                                                               Collection<TaskStatus> statuses,
                                                               Instant from, Instant to,
                                                               int page, int size) {
        TaskPermission.TargetAssociationScope targetScope = scopeOf(target);
        return repository.findSummaryRowsFiltered(
                statuses, TaskStatus.IN_PROGRESS, null, false, List.of(-1L),
                from, to, business().startOfDay(dateOf(from)),
                business().startOfDay(dateOf(to).plusDays(1)),
                true, false, false, false, false, -1, List.of(-1L), actor,
                false, false, target,
                targetScope.valid(), targetScope.aboveDepartment(), targetScope.departmentId(),
                null, null, false, null, PageRequest.of(page, size));
    }

    private List<Long> listIds(long actor, long target, Collection<TaskStatus> statuses,
                               Instant from, Instant to, int page, int size) {
        return list(actor, target, statuses, from, to, page, size).getContent().stream()
                .map(com.pandora.server.requests.TaskListRow::id).toList();
    }

    private long listTotal(long actor, long target, Collection<TaskStatus> statuses,
                           Instant from, Instant to, int page, int size) {
        return list(actor, target, statuses, from, to, page, size).getTotalElements();
    }

    private long repositoryTotal(long actor, long target, Collection<TaskStatus> statuses,
                                 Instant from, Instant to) {
        return listTotal(actor, target, statuses, from, to, 0, 20);
    }

    private long repositoryTotalWithVisibility(long target,
                                               Collection<TaskStatus> statuses,
                                               Instant from, Instant to, boolean viewAll,
                                               int viewDepartmentId, long visibilityActor) {
        TaskPermission.TargetAssociationScope targetScope = scopeOf(target);
        return repository.findSummaryRowsFiltered(
                statuses, TaskStatus.IN_PROGRESS, null, false, List.of(-1L),
                from, to, business().startOfDay(dateOf(from)),
                business().startOfDay(dateOf(to).plusDays(1)),
                viewAll, false, false, false, false, viewDepartmentId, List.of(-1L), visibilityActor,
                false, false, target,
                targetScope.valid(), targetScope.aboveDepartment(), targetScope.departmentId(),
                null, null, false, null, PageRequest.of(0, 20))
                .getTotalElements();
    }

    private long count(Collection<TaskStatus> statuses, long target, Instant from, Instant to) {
        TaskPermission.TargetAssociationScope targetScope = scopeOf(target);
        return repository.countTargetTasksInWindow(statuses, target,
                targetScope.valid(), targetScope.aboveDepartment(), targetScope.departmentId(),
                from, to, true, false, false, false, false, -1, List.of(-1L), ADMIN);
    }

    private TaskPermission.TargetAssociationScope scopeOf(long target) {
        return permission.targetAssociationScope(target);
    }

    private long seedTask(String name, int departmentId, long creatorId, long responsibleId,
                          TaskStatus status, Instant start, Instant end, Instant created) {
        jdbc.update("INSERT INTO task(name,detail,creator_id,department_id,responsible_user_id,"
                        + "start_time,end_time,status,all_day,effective_end_time,created_time) "
                        + "VALUES (?,?,?,?,?,?,?,?,0,?,?)",
                name, "详情", creatorId, departmentId, responsibleId,
                timestamp(start), timestamp(end), status.name(),
                timestamp(end), timestamp(created));
        return jdbc.queryForObject("SELECT MAX(id) FROM task", Long.class);
    }

    private void link(long taskId, long userId, Integer displayOrder) {
        jdbc.update("INSERT INTO task_user(task_id,user_id,display_order,disabled) VALUES (?,?,?,0)",
                taskId, userId, displayOrder);
    }

    private void move(long userId, Integer departmentId, Integer teamId) {
        jdbc.update("UPDATE app_user SET department_id=?, team_id=? WHERE user_id=?",
                departmentId, teamId, userId);
        var person = organization.findPerson(userId).orElseThrow();
        organization.person(userId, person.role(), person.active(), departmentId, teamId);
    }

    private void insertUser(long id, String position, Integer departmentId, Integer teamId) {
        jdbc.update("INSERT INTO app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id,created_at,updated_at) "
                        + "VALUES (?,?,?,?,?,'ENABLED',?,?,?,?)",
                id, "u" + id, "hash-" + id, position, position,
                departmentId, teamId, timestamp(at(1)), timestamp(at(1)));
    }

    private long taskCount() {
        return jdbc.queryForObject("SELECT COUNT(*) FROM task", Long.class);
    }

    private long relationCount() {
        return jdbc.queryForObject("SELECT COUNT(*) FROM task_user", Long.class);
    }

    private static java.sql.Timestamp timestamp(Instant instant) {
        return new java.sql.Timestamp(instant.toEpochMilli());
    }

    private static java.time.LocalDate dateOf(Instant instant) {
        return instant.atZone(BUSINESS).toLocalDate();
    }

    @Autowired BusinessTime businessTime;

    private BusinessTime business() {
        return businessTime;
    }

    private static Instant at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0).toInstant(BUSINESS);
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class Beans {
        @Bean AdminAuditRecorder adminAuditRecorder() { return AdminAuditRecorder.NOOP; }
        @Bean com.pandora.server.services.NotificationModule.OrganizationFactCorrection factCorrection() {
            return org.mockito.Mockito.mock(com.pandora.server.services.NotificationModule.OrganizationFactCorrection.class);
        }
        @Bean com.pandora.server.repositories.shared.PersistenceContextRepository persistenceContext(jakarta.persistence.EntityManager em) {
            return new com.pandora.server.repositories.shared.PersistenceContextRepository(em);
        }
        @Bean com.pandora.server.services.TaskModule.TaskHandoverOperations taskHandoverOperations() {
            return org.mockito.Mockito.mock(com.pandora.server.services.TaskModule.TaskHandoverOperations.class);
        }


        @Bean
        Clock clock() {
            return Clock.fixed(Instant.parse("2026-10-16T02:00:00Z"), ZoneId.of("Asia/Shanghai"));
        }

        @Bean
        BusinessTime businessTime(Clock clock) {
            return new BusinessTime(clock, BUSINESS);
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
            return new TaskPermission(facts, hierarchy, reviewers, relations,
                    FakePermissionCriteria.authoritativeMatrix());
        }

        @Bean
        OrganizationFacts organizationFacts() {
            FakeOrganizationFacts facts = new FakeOrganizationFacts();
            for (long id = 1; id <= 8; id++) {
                facts.user(id);
            }
            return facts;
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
        TagTargetRepository tagTargetRepository() {
            return mock(TagTargetRepository.class);
        }

        @Bean
        TagProjection tagProjection(TagTargetRepository tagTargets) {
            return new TagProjection(tagTargets);
        }

        @Bean
        NotificationOperations taskNotificationService() {
            return mock(NotificationOperations.class);
        }

        @Bean
        TaskWriteDepartmentLock taskWriteDepartmentLock(TaskRepository tasks,
                                                        DepartmentRepository departments) {
            return new TaskWriteDepartmentLock(tasks, departments);
        }

        @Bean
        TaskUserService taskUserService(TaskUserRepository relations, TaskRepository tasks,
                                        TaskPermission permission, OrganizationFacts organization,
                                        BusinessTime businessTime, UserLifecycleLockPort lock,
                                        TagProjection tags, NotificationOperations notifications,
                                        TaskWriteDepartmentLock writeLock) {
            return new TaskUserService(new com.pandora.server.services.TaskUserModule.TaskUserOperations(relations, tasks, permission, organization, businessTime,
                    lock, tags, AdminAuditRecorder.NOOP, notifications, writeLock));
        }

        @Bean
        TaskService taskService(TaskRepository tasks, TaskPermission permission,
                                FakeTaskOrganizationFacts facts,
                                OrganizationHierarchy hierarchy,
                                TaskReviewerResolver reviewers,
                                TaskUserService taskUserService,
                                BusinessTime businessTime, TagProjection tags,
                                TagRepository tagRepository,
                                TagTargetRepository tagTargetRepository,
                                NotificationOperations notifications,
                                TaskWriteDepartmentLock writeLock) {
            return new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(tasks, permission, facts, hierarchy, reviewers, (com.pandora.server.services.TaskUserModule.TaskUserOperations) org.springframework.test.util.ReflectionTestUtils.getField(taskUserService, "operations"),
                    businessTime, tags, tagRepository, tagTargetRepository, AdminAuditRecorder.NOOP,
                    notifications, writeLock));
        }

        @Bean
        PersonCalendarService personCalendarService(UserRepository users, TaskRepository tasks,
                                                    TaskPermission permission,
                                                    BusinessTime businessTime) {
            return new PersonCalendarService(users, tasks, permission, businessTime);
        }
    }
}
