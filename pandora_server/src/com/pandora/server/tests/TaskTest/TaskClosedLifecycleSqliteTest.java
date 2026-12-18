package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.tests.shared.FakeOrganizationFacts;

import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;
import com.pandora.server.repositories.UserRepository.UserRepository;

import com.pandora.server.services.UserModule.CurrentOperatorProvider;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.shared.organization.OrganizationFacts;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskTopOrderService;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.UserModule.UserFacts;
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
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import jakarta.persistence.EntityManager;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;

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
        "DROP TABLE IF EXISTS organization_write_guard",
        "CREATE TABLE organization_write_guard(id INTEGER PRIMARY KEY)",
        "INSERT INTO organization_write_guard VALUES(1)",
        "DROP TABLE IF EXISTS tag_target",
        "DROP TABLE IF EXISTS tag",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS department",
        "DROP TABLE IF EXISTS team",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, real_name TEXT, username TEXT, "
                + "password_hash TEXT NOT NULL DEFAULT 'x', position_name TEXT NOT NULL DEFAULT 'STAFF', "
                + "department_id INTEGER, team_id INTEGER, id_card TEXT, email TEXT, birthday DATE, "
                + "mbti TEXT, avatar_object_key TEXT, created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "phone TEXT, status TEXT)",
        "INSERT INTO app_user(user_id,real_name,username,position_name,status) "
                + "VALUES (1,'管理员','admin','管理员','ENABLED')",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE team (team_id INTEGER PRIMARY KEY AUTOINCREMENT, team_name VARCHAR(64) NOT NULL, "
                + "dept_id INTEGER NOT NULL, leader_id BIGINT, status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)",
        "INSERT INTO department(dept_id,dept_name,leader_id,status) VALUES (10,'任务部',3,'ENABLED')",
        "INSERT INTO department(dept_id,dept_name,leader_id,status) VALUES (11,'归档部',3,'DISABLED')",
        "INSERT INTO department(dept_id,dept_name,leader_id,status) VALUES (12,'第二归档部',3,'DISABLED')",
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
public class TaskClosedLifecycleSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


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
    @Autowired TaskUserService taskUserService;
    @Autowired DepartmentService departmentService;
    @Autowired TaskTopOrderService taskTopOrderCleaner;
    @Autowired org.springframework.jdbc.core.JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager transactionManager;
    @Autowired FakeTaskOrganizationFacts organization;
    @Autowired EntityManager em;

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
    @DisplayName("真实 SQLite：部门归档清空个人顺序，保留关系/disabled 并拒绝普通关联写")
    void archivedTaskPreservesExistingRelationsAndRejectsWrites() {
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) "
                + "values (13,'待归档部',NULL,'ENABLED')");
        organization.department(13, null, true)
                .team(23, 13, TEAM_LEAD, true)
                .team(20, 10, null, true)
                .person(EMPLOYEE, Role.EMPLOYEE, true, 13, 23)
                .person(TEAM_LEAD, Role.TEAM_LEAD, true, 13, 23);
        long taskId = seedArchivedTask(13, 1, 5, "归档既有关系");
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            TaskUser first = relations.save(TaskUser.create(taskId, EMPLOYEE));
            first.showAt(1);
            TaskUser second = relations.save(TaskUser.create(taskId, TEAM_LEAD));
            second.showAt(2);
            TaskUser removed = relations.save(TaskUser.create(taskId, FOUNDER));
            removed.disable();
        });
        departmentService.deleteDepartment(13);
        organization.department(13, null, false)
                .team(23, 13, null, false)
                .person(EMPLOYEE, Role.EMPLOYEE, true, null, null)
                .person(TEAM_LEAD, Role.EMPLOYEE, true, null, null);

        jdbc.execute("drop table if exists task_version");
        jdbc.execute("create table task_version (id integer primary key autoincrement, "
                + "task_id bigint not null, version_no bigint not null, "
                + "recorded_at timestamp not null, actor_user_id bigint not null, "
                + "actor_name text not null, action_code text not null, "
                + "source_version_id bigint, change_summary text not null, "
                + "snapshot_json text not null, content_hash text not null)");
        jdbc.update("insert into task_version(task_id,version_no,recorded_at,actor_user_id,"
                        + "actor_name,action_code,change_summary,snapshot_json,content_hash) "
                        + "values (?,1,current_timestamp,?,?,?,?,?,?)",
                taskId, ADMIN, "管理员", "ARCHIVE_TEST", "既有版本", "{}", "hash");
        TaskVersionRepository versions = new TaskVersionRepository(em, jdbc);
        long versionsBefore = versions.countByTaskId(taskId);

        List<Map<String, Object>> taskBefore = jdbc.queryForList(
                "select * from task where id=?", taskId);
        List<Map<String, Object>> relationsBefore = jdbc.queryForList(
                "select * from task_user where task_id=? order by id", taskId);

        assertCode(ErrorCode.NOT_FOUND, () -> service.detail(ADMIN, taskId));
        assertCode(ErrorCode.FORBIDDEN, () -> service.archivedDetail(FOUNDER, taskId));

        TaskDetailResponse archived = service.archivedDetail(ADMIN, taskId);
        assertEquals(taskId, archived.id());
        assertEquals("归档既有关系", archived.name());
        assertEquals("历史详情", archived.detail());
        assertEquals(EMPLOYEE, archived.creatorId());
        assertEquals(TaskStatus.PENDING_REVIEW, archived.status());
        assertEquals(13, archived.departmentId());
        assertEquals(EMPLOYEE, archived.responsibleUserId());
        assertFalse(archived.reviewEligible());
        assertNull(archived.completedTime());

        assertEquals(3, jdbc.queryForObject(
                "select count(*) from task_user where task_id=?", Integer.class, taskId));
        assertEquals(2, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and disabled=0",
                Integer.class, taskId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and disabled=1",
                Integer.class, taskId));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and user_id=?",
                Integer.class, taskId, ADMIN), "归档不新增管理员关联");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and display_order is not null",
                Integer.class, taskId), "部门归档清空全部非空显示顺序");

        assertCode(ErrorCode.NOT_FOUND, () -> service.replaceAssignees(
                ADMIN, taskId, List.of(EMPLOYEE)));
        assertCode(ErrorCode.NOT_FOUND, () -> service.replaceAssignees(
                EMPLOYEE, taskId, List.of(TEAM_LEAD)));

        assertEquals(taskBefore, jdbc.queryForList("select * from task where id=?", taskId),
                "归档读取/拒绝写不改变任务全字段");
        List<Map<String, Object>> relationsAfter = jdbc.queryForList(
                "select * from task_user where task_id=? order by id", taskId);
        assertEquals(relationsBefore.size(), relationsAfter.size(),
                "归档保留全部关系行");
        for (int i = 0; i < relationsBefore.size(); i++) {
            assertEquals(relationsBefore.get(i).get("id"), relationsAfter.get(i).get("id"));
            assertEquals(relationsBefore.get(i).get("task_id"), relationsAfter.get(i).get("task_id"));
            assertEquals(relationsBefore.get(i).get("user_id"), relationsAfter.get(i).get("user_id"));
            assertEquals(relationsBefore.get(i).get("disabled"), relationsAfter.get(i).get("disabled"));
            assertNull(relationsAfter.get(i).get("display_order"),
                    "归档仅清空 display_order，其他关系字段保持");
        }
        assertEquals(versionsBefore, versions.countByTaskId(taskId),
                "归档读取/拒绝写不新增版本");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and user_id=?",
                Integer.class, taskId, ADMIN), "拒绝写后仍无管理员关联");
    }

    @Test
    @DisplayName("SQLite：部门归档清空跨用户/disabled 顺序，保留其他部门并允许 order1 复用")
    void archivedTaskClearsDisplayOrdersButKeepsRelations() {
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) "
                + "values (14,'待归档顺序部',NULL,'ENABLED')");
        long archivedTask = seedArchivedTask(14, 1, 5, "清序任务");
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values (?,?,1,0)", archivedTask, EMPLOYEE);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values (?,?,2,0)", archivedTask, TEAM_LEAD);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values (?,?,3,1)", archivedTask, FOUNDER);

        long otherDepartmentTask = seedArchivedTask(10, 2, 6, "其他部门顺序");
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values (?,?,1,0)", otherDepartmentTask, FOUNDER);
        long reusableTask = seedArchivedTask(10, 3, 7, "复用顺序");
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values (?,?,null,0)", reusableTask, EMPLOYEE);

        Map<String, Object> taskBefore = jdbc.queryForMap(
                "select * from task where id=?", archivedTask);

        departmentService.deleteDepartment(14);

        assertEquals(taskBefore, jdbc.queryForMap("select * from task where id=?", archivedTask),
                "归档不写任务字段");
        assertEquals(3, jdbc.queryForObject(
                "select count(*) from task_user where task_id=?", Integer.class, archivedTask),
                "关系行保留");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and disabled=1",
                Integer.class, archivedTask), "disabled 保留");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and display_order is not null",
                Integer.class, archivedTask), "跨用户与 disabled 行顺序全部清空");
        assertEquals(1, jdbc.queryForObject(
                "select display_order from task_user where task_id=? and user_id=?",
                Integer.class, otherDepartmentTask, FOUNDER), "其他部门顺序保留");
        assertTrue(taskUserService.personalTop(EMPLOYEE).isEmpty(),
                "归档读取不修复个人顺序");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and display_order is not null",
                Integer.class, archivedTask), "读路径不得回填归档顺序");

        taskUserService.replacePersonalTop(EMPLOYEE,
                List.of(new com.pandora.server.requests.PersonalTopTasksRequest.Entry(reusableTask, 1)));
        assertEquals(1, jdbc.queryForObject(
                "select display_order from task_user where task_id=? and user_id=?",
                Integer.class, reusableTask, EMPLOYEE), "归档释放的 order1 可被活跃任务复用");
        new TransactionTemplate(transactionManager).executeWithoutResult(status ->
                assertEquals(0, taskTopOrderCleaner.clearArchivedDepartment(14),
                        "清序本身幂等；重复调用不再改变任何关系"));
    }

    @Test
    @DisplayName("SQLite：归档清序失败时部门、任务与关系顺序整体回滚")
    void archivedTaskClearsDisplayOrdersButKeepsRelationsRollback() {
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) "
                + "values (16,'清序失败部',NULL,'ENABLED')");
        long taskId = seedArchivedTask(16, 1, 5, "清序失败任务");
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values (?,?,1,0)", taskId, EMPLOYEE);
        jdbc.execute("create trigger fail_order_cleanup before update of display_order on task_user "
                + "when old.display_order is not null begin "
                + "select raise(abort, 'forced order cleanup failure'); end");
        try {
            assertThrows(RuntimeException.class, () -> departmentService.deleteDepartment(16));
        } finally {
            jdbc.execute("drop trigger if exists fail_order_cleanup");
        }
        assertEquals("ENABLED", jdbc.queryForObject(
                "select status from department where dept_id=16", String.class),
                "清理失败回滚部门状态");
        assertEquals(1, jdbc.queryForObject(
                "select display_order from task_user where task_id=? and user_id=?",
                Integer.class, taskId, EMPLOYEE), "清理失败回滚个人顺序");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from task where id=?", Integer.class, taskId), "任务保留");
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
    @DisplayName("SQLite：归档集合按部门先过滤后分页，count 同源，普通/归档互斥且读取无写")
    void archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects() {
        long first = seedArchivedTask(11, 1, 3, "归档甲");
        long second = seedArchivedTask(11, 2, 4, "归档乙");
        long other = seedArchivedTask(12, 1, 3, "归档丙");
        long active = seedClosedTask();

        Page<TaskListRow> firstPage = archivedRows(11, 0, 1);
        Page<TaskListRow> secondPage = archivedRows(11, 1, 1);
        assertEquals(2, firstPage.getTotalElements(), "count 在部门过滤后");
        assertEquals(1, firstPage.getContent().size(), "部门过滤先于分页");
        assertEquals(first, firstPage.getContent().get(0).id());
        assertEquals(11, firstPage.getContent().get(0).departmentId());
        assertEquals(second, secondPage.getContent().get(0).id());
        assertEquals(2, secondPage.getTotalElements());

        assertEquals(3, archivedRows(null, 0, 20).getTotalElements(), "无部门时仍为全部归档");
        assertEquals(1, archivedRows(12, 0, 20).getTotalElements());
        assertEquals(other, archivedRows(12, 0, 20).getContent().get(0).id());

        assertEquals(3, tasks.countArchived(), "归档计数仍只数部门已删除任务");
        assertTrue(tasks.findById(first).isEmpty(), "普通 getter 不返回归档任务");
        assertTrue(tasks.findArchivedSnapshotById(active).isEmpty(), "归档 getter 不返回普通任务");
        assertEquals(TaskStatus.PENDING_REVIEW,
                tasks.findArchivedSnapshotById(first).orElseThrow().status());

        String firstState = taskState(first);
        int taskCount = countRows("task");
        int relationCount = countRows("task_user");

        assertEquals(3, service.archived(ADMIN, null, null, null, null,
                null, null, null, 0, 20).total());
        var departmentPage = service.archived(ADMIN, null, null, null, null,
                11, null, null, 0, 20);
        assertEquals(2, departmentPage.total());
        assertEquals(List.of(first, second),
                departmentPage.items().stream().map(com.pandora.server.requests.TaskSummaryResponse::id).toList());
        assertEquals(0, service.archived(ADMIN, null, null, null, null,
                10, null, null, 0, 20).total(), "活动部门不混入归档集合");
        assertEquals(2, service.archived(ADMIN, List.of(TaskStatus.PENDING_REVIEW), null,
                null, null, 11, null, null, 0, 20).total());
        assertEquals(0, service.archived(ADMIN, List.of(TaskStatus.CLOSED), null,
                null, null, 11, null, null, 0, 20).total());
        assertEquals(2, service.archived(ADMIN, null, null, null, null,
                11, EMPLOYEE, EMPLOYEE, 0, 20).total(), "既有创建人/负责人过滤仍在归档集合内生效");

        assertCode(ErrorCode.FORBIDDEN, () -> service.archived(FOUNDER, null, null,
                null, null, 11, null, null, 0, 20));
        assertCode(ErrorCode.FORBIDDEN, () -> service.archived(EMPLOYEE, null, null,
                null, null, 11, null, null, 0, 20));
        assertCode(ErrorCode.VALIDATION_FAILED, () -> service.archived(ADMIN, null, null,
                null, null, 0, null, null, 0, 20));
        assertCode(ErrorCode.VALIDATION_FAILED, () -> service.archived(ADMIN, null, null,
                null, null, 11, -1L, null, 0, 20));
        var archivedOverflow = org.junit.jupiter.api.Assertions.assertThrows(
                com.pandora.server.services.shared.ApiException.class,
                () -> service.archived(ADMIN, null, null, null, null, 11, null, null,
                        Integer.MAX_VALUE, 20));
        assertEquals(ErrorCode.VALIDATION_FAILED, archivedOverflow.getCode());
        org.junit.jupiter.api.Assertions.assertTrue(
                archivedOverflow.getFields().containsKey("page"),
                "归档列表溢出偏移须返回 fields.page");
        assertCode(ErrorCode.VALIDATION_FAILED, () -> service.archived(ADMIN, null, null,
                null, null, 11, null, -1L, 0, 20));
        assertCode(ErrorCode.NOT_FOUND, () -> service.archivedDetail(ADMIN, active));

        TaskDetailResponse archived = service.archivedDetail(ADMIN, first);
        assertEquals(first, archived.id());
        assertEquals(11, archived.departmentId());
        assertFalse(archived.reviewEligible(), "归档只读不计算审核资格");

        assertEquals(taskCount, countRows("task"), "归档读取不写任务");
        assertEquals(relationCount, countRows("task_user"), "归档读取不写关联");
        assertEquals(firstState, taskState(first), "归档读取不改任务字段");
    }

    @Test
    @DisplayName("SQLite：归档任务列表溢出页码在查询前拒绝且归档数据不变")
    void oversizedArchivedPageRejected() {
        long archived = seedArchivedTask();
        String stateBefore = taskState(archived);
        int taskCountBefore = countRows("task");
        int relationCountBefore = countRows("task_user");

        ApiException failure = assertThrows(ApiException.class, () ->
                service.archived(ADMIN, null, null, null, null,
                        null, null, null, Integer.MAX_VALUE, 20));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("page"));
        assertEquals(taskCountBefore, countRows("task"));
        assertEquals(relationCountBefore, countRows("task_user"));
        assertEquals(stateBefore, taskState(archived));
    }

    @Test
    @DisplayName("SQLite：归档关键词只搜索归档关联人员，不调用普通人员 getter")
    void archivedKeywordSearchesOnlyArchivedPeople() {
        long archived = seedArchivedTask(11, 1, 3, "普通归档");
        jdbc.update("insert into app_user(user_id,real_name,username,phone,status) "
                + "values (7,'归档独有','onlyarchive_person','13900000007','ENABLED')");
        link(archived, 7L);

        assertTrue(tasks.findSearchPeople().stream().noneMatch(person -> person.id() == 7L),
                "普通人员 getter 只看普通活动部门任务，不能看到只归档关联");
        assertTrue(tasks.findArchivedSearchPeople().stream().anyMatch(person -> person.id() == 7L),
                "归档人员 getter 只读归档关系");

        var page = service.archived(ADMIN, null, "onlyarchive", null, null,
                11, null, null, 0, 20);
        assertEquals(1, page.total(), "归档关键词必须命中只归档关联人员");
        assertEquals(archived, page.items().get(0).id());
        assertEquals(11, page.items().get(0).departmentId());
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
        return seedArchivedTask(11, 1, 5, "归档任务");
    }

    private long seedArchivedTask(int departmentId, int startDay, int endDay, String name) {
        long[] id = new long[1];
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            Task task = tasks.save(Task.create(
                    name, "历史详情", EMPLOYEE, departmentId, EMPLOYEE,
                    at(startDay), at(endDay), TaskStatus.PENDING_REVIEW, at(startDay)));
            id[0] = task.getId();
        });
        return id[0];
    }

    private void link(long taskId, long userId) {
        new TransactionTemplate(transactionManager).executeWithoutResult(status ->
                relations.save(TaskUser.create(taskId, userId)));
    }

    private Page<TaskListRow> archivedRows(Integer departmentId, int page, int size) {
        return tasks.findArchivedSummaryRows(
                List.of(TaskStatus.values()), TaskStatus.IN_PROGRESS, null, false,
                List.of(-1L), null, null, null, null, departmentId, null, null,
                PageRequest.of(page, size));
    }

    private int countRows(String table) {
        return jdbc.queryForObject("select count(*) from " + table, Integer.class);
    }

    private String taskState(long taskId) {
        String status = jdbc.queryForObject(
                "select status from task where id=?", String.class, taskId);
        Long responsible = jdbc.queryForObject(
                "select responsible_user_id from task where id=?", Long.class, taskId);
        return status + ":" + responsible;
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
            return new TaskPermission(facts, hierarchy, reviewers, relations,
                    FakePermissionCriteria.authoritativeMatrix());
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
        TagTargetRepository tagTargetRepository() {
            return mock(TagTargetRepository.class);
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
        TaskTopOrderService taskTopOrderCleaner(TaskUserRepository relations) {
            return new TaskTopOrderService(relations);
        }

        @Bean
        com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations organizationPersonnelOperations(
                com.pandora.server.repositories.UserRepository.UserRepository users,
                DepartmentRepository departments,
                TeamRepository teams,
                EntityManager entityManager,
                TaskTopOrderService cleaner) {
            com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository guard =
                    mock(com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository.class);
            when(guard.lock()).thenReturn(1);
            return new com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations(users, departments,
                    teams, guard, ignored -> { }, new com.pandora.server.repositories.shared.PersistenceContextRepository(entityManager),
                    new com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission(),
                    mock(com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.class),
                    mock(com.pandora.server.services.UserModule.SessionRevocation.class),
                    AdminAuditRecorder.NOOP, cleaner);
        }

        @Bean
        com.pandora.server.services.OrganizationPersonnelService organizationPersonnelService(com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations operations) {
            return new com.pandora.server.services.OrganizationPersonnelService(operations);
        }

        @Bean
        DepartmentService departmentService(DepartmentRepository departments,
                                            com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations personnel) {
            PermissionService permissions = mock(PermissionService.class);
            when(permissions.criterion(Role.ADMIN, PermissionOperation.edit,
                    PermissionResource.dept)).thenReturn(PermissionCriterion.mng);
            return new DepartmentService(departments, mock(UserFacts.class), permissions,
                    () -> new UserFact(ADMIN, Role.ADMIN), personnel,
                    new com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission(),
                    AdminAuditRecorder.NOOP);
        }

        @Bean
        TaskUserService taskUserService(TaskUserRepository relations, TaskRepository tasks,
                                        TaskPermission permission, OrganizationFacts organization,
                                        BusinessTime businessTime, UserLifecycleLockPort lock,
                                        TagTargetRepository tagTargets,
                                        TaskWriteDepartmentLock writeLock) {
            return new TaskUserService(new com.pandora.server.services.TaskUserModule.TaskUserOperations(relations, tasks, permission, organization, businessTime,
                    lock, new TagProjection(tagTargets), AdminAuditRecorder.NOOP,
                    taskNotificationService(), writeLock));
        }

        @Bean
        TaskService taskService(TaskRepository tasks, TaskPermission permission,
                                FakeTaskOrganizationFacts facts,
                                OrganizationHierarchy hierarchy,
                                TaskReviewerResolver reviewers,
                                TaskUserService taskUserService,
                                BusinessTime businessTime, TagRepository tags,
                                TagTargetRepository tagTargets,
                                NotificationOperations notifications,
                                TaskWriteDepartmentLock writeLock) {
            return new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(tasks, permission, facts, hierarchy, reviewers, (com.pandora.server.services.TaskUserModule.TaskUserOperations) org.springframework.test.util.ReflectionTestUtils.getField(taskUserService, "operations"),
                    businessTime, new TagProjection(tagTargets), tags, tagTargets,
                    AdminAuditRecorder.NOOP, notifications, writeLock));
        }
    }
}
