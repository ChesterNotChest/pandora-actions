package com.pandora.server.tests.integration;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskResponsibleSuccession;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;



import com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter;

import com.pandora.server.repositories.TaskRepository.TaskOrganizationJdbcAdapter;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.requests.NotificationDtos.EventCategory;
import com.pandora.server.requests.NotificationDtos.InboxFilter;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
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
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.*;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import com.pandora.server.requests.NotificationDtos;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;

/**
 * A/B/C 真实 SQLite 集成：人事命令 → 同事务负责人顺延 → 当前唯一审核人 →
 * 开放请求收件关系刷新。
 *
 * <p>使用真实 A 组织命令、真实 B 顺延/版本与真实 C 修正编排及通知读取；只替换
 * 会话撤销、审计落库和日志权限这些与场景无关的横切端口。SQLite 只用于本地
 * 事务/外键/JPQL 回归，生产数据库仍为 MySQL。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-abc-integration-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(OrganizationTaskNotificationSqliteTest.Beans.class)
@Sql(statements = {
        "DROP TABLE IF EXISTS notification_user",
        "DROP TABLE IF EXISTS liaison",
        "DROP TABLE IF EXISTS customer_user",
        "DROP TABLE IF EXISTS organization_write_guard",
        "DROP TABLE IF EXISTS notification",
        "DROP TABLE IF EXISTS task_handover_request",
        "DROP TABLE IF EXISTS comment",
        "DROP TABLE IF EXISTS task_version",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS tag_target",
        "DROP TABLE IF EXISTS tag",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS journal",
        "CREATE TABLE organization_write_guard (id INTEGER PRIMARY KEY)",
        "INSERT INTO organization_write_guard (id) VALUES (1)",
        "CREATE TABLE app_user (user_id INTEGER PRIMARY KEY AUTOINCREMENT, real_name TEXT, username TEXT, "
                + "password_hash TEXT NOT NULL DEFAULT 'x', position_name TEXT NOT NULL DEFAULT '员工', "
                + "department_id INTEGER, team_id INTEGER, id_card TEXT, email TEXT, birthday DATE, "
                + "mbti TEXT, avatar_object_key TEXT, created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "phone TEXT, status TEXT)",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY AUTOINCREMENT, dept_name TEXT NOT NULL, "
                + "leader_id BIGINT, status TEXT NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE team (team_id INTEGER PRIMARY KEY AUTOINCREMENT, team_name TEXT NOT NULL, "
                + "dept_id INTEGER NOT NULL, leader_id BIGINT, status TEXT NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE task (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, department_id INTEGER NOT NULL, responsible_user_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, completed_time TIMESTAMP, "
                + "status TEXT NOT NULL, all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, notification_revision BIGINT NOT NULL DEFAULT 0, "
                + "active_request_notification_id BIGINT, created_time TIMESTAMP NOT NULL)",
        "CREATE TABLE task_user (id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))",
        "CREATE TABLE task_version (id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "version_no BIGINT NOT NULL, recorded_at TIMESTAMP NOT NULL, actor_user_id BIGINT NOT NULL, "
                + "actor_name TEXT NOT NULL, action_code TEXT NOT NULL, source_version_id BIGINT, "
                + "change_summary TEXT NOT NULL, snapshot_json TEXT NOT NULL, content_hash TEXT NOT NULL)",
        "CREATE TABLE tag (tag_id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT NOT NULL, "
                + "color_tag_HEX TEXT NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE tag_target (id INTEGER PRIMARY KEY AUTOINCREMENT, tag_id BIGINT NOT NULL, "
                + "target_type TEXT NOT NULL, target_id BIGINT NOT NULL, selection_order BIGINT NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE task_handover_request (id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "applicant_id BIGINT NOT NULL, target_responsible_user_id BIGINT NOT NULL, idempotency_key TEXT NOT NULL, "
                + "status TEXT NOT NULL, notification_id BIGINT, reviewer_id BIGINT, created_at TIMESTAMP NOT NULL, decided_at TIMESTAMP)",
        "CREATE TABLE customer_user (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, can_view_contact BOOLEAN NOT NULL DEFAULT 0, "
                + "can_view_address BOOLEAN NOT NULL DEFAULT 0, can_view_notes BOOLEAN NOT NULL DEFAULT 0, "
                + "can_view_membership BOOLEAN NOT NULL DEFAULT 0, "
                + "can_view_activity_participation_count BOOLEAN NOT NULL DEFAULT 0, "
                + "can_view_no_win_count BOOLEAN NOT NULL DEFAULT 0, granted_by BIGINT NOT NULL, "
                + "created_at TIMESTAMP NOT NULL, updated_at TIMESTAMP NOT NULL, revoke_at TIMESTAMP)",
        "CREATE TABLE liaison (id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id BIGINT NOT NULL, "
                + "author_user_id BIGINT NOT NULL, liaison_at TIMESTAMP NOT NULL, content TEXT NOT NULL, "
                + "status TEXT NOT NULL DEFAULT 'APPROVED', reviewer_user_id BIGINT, reviewed_at TIMESTAMP, "
                + "review_comment TEXT)",
        "CREATE TABLE notification (id INTEGER PRIMARY KEY AUTOINCREMENT, event_type TEXT NOT NULL, "
                + "target_id BIGINT NOT NULL, target_type TEXT NOT NULL, occurred_at TIMESTAMP NOT NULL, "
                + "actor_id BIGINT NOT NULL, actor_name_snapshot TEXT NOT NULL, title TEXT NOT NULL, "
                + "body_summary TEXT NOT NULL, target_name_snapshot TEXT NOT NULL, task_revision BIGINT NOT NULL, "
                + "request_notification_id BIGINT, handover_request_id BIGINT, comment_id BIGINT, resolution_state TEXT NOT NULL, "
                + "processed_by BIGINT, processor_name_snapshot TEXT, processed_at TIMESTAMP, "
                + "resolution_reason TEXT, created_at TIMESTAMP NOT NULL, "
                + "UNIQUE (target_type, target_id, task_revision, event_type))",
        "CREATE TABLE notification_user (id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "notification_id BIGINT NOT NULL, user_id BIGINT NOT NULL, delivered_at TIMESTAMP NOT NULL, "
                + "read_at TIMESTAMP, deleted_at TIMESTAMP, UNIQUE (notification_id, user_id))",
        "CREATE TABLE comment (comment_id INTEGER PRIMARY KEY AUTOINCREMENT, comment TEXT NOT NULL, "
                + "target_type TEXT NOT NULL, target_id BIGINT NOT NULL, creator_id BIGINT NOT NULL, "
                + "created_at TIMESTAMP NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE journal (id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT NOT NULL, "
                + "creator_id BIGINT NOT NULL, business_date DATE NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "created_at TIMESTAMP NOT NULL)"
})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
public class OrganizationTaskNotificationSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    private static final String DATABASE_URL = "jdbc:sqlite:file:abc-integration-"
            + UUID.randomUUID() + "?mode=memory&cache=shared&busy_timeout=10000";
    private static final Instant NOW = Instant.parse("2026-11-23T02:00:00Z");

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired OrganizationPersonnelService personnel;
    @Autowired TaskNotificationService notifications;
    @Autowired TaskTopOrderService cleaner;
    @Autowired UserRepository users;
    @Autowired DepartmentRepository departments;
    @Autowired TeamRepository teams;
    @Autowired TaskRepository tasks;
    @Autowired TaskUserRepository taskUsers;
    @Autowired NotificationRepository events;
    @Autowired NotificationUserRepository inbox;
    @Autowired CommentRepository comments;
    @Autowired TaskVersionRepository taskVersions;
    @Autowired TaskPermission permission;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManager em;
    @Autowired PlatformTransactionManager tx;
    @Autowired OrganizationFactCorrectionService correction;

    User founder;
    User admin;
    User deptHeadA;
    User teamLeadA;
    User employeeA;
    User deptHeadB;
    User teamLeadB;
    User employeeB;
    Department deptA;
    Department deptB;
    Team teamA;
    Team teamB;
    Task openTask;
    Task resultTask;
    Task closedTask;
    Notification openRequest;
    Notification resultEvent;

    @BeforeEach
    void resetAndSeed() {
        for (String table : List.of("notification_user", "notification", "task_handover_request", "comment", "task_version",
                "task_user", "task", "team", "department", "app_user", "journal")) {
            jdbc.execute("delete from " + table);
        }
        founder = user("founder", "创始人", Position.FOUNDER, null, null, AccountStatus.ENABLED);
        admin = user("admin", "管理员", Position.ADMIN, null, null, AccountStatus.ENABLED);
        deptHeadA = user("headA", "A部长", Position.DEPT_HEAD, null, null, AccountStatus.ENABLED);
        teamLeadA = user("leadA", "A组长", Position.TEAM_LEAD, null, null, AccountStatus.ENABLED);
        employeeA = user("empA", "A员工", Position.STAFF, null, null, AccountStatus.ENABLED);
        deptHeadB = user("headB", "B部长", Position.DEPT_HEAD, null, null, AccountStatus.ENABLED);
        teamLeadB = user("leadB", "B组长", Position.TEAM_LEAD, null, null, AccountStatus.ENABLED);
        employeeB = user("empB", "B员工", Position.STAFF, null, null, AccountStatus.ENABLED);

        deptA = departments.save(new Department("A部", null));
        deptB = departments.save(new Department("B部", null));
        teamA = teams.save(new Team("A组", deptA.getDeptId(), null));
        teamB = teams.save(new Team("B组", deptB.getDeptId(), null));

        deptHeadA.setDepartmentId(deptA.getDeptId());
        deptHeadA.setPosition(Position.DEPT_HEAD);
        users.save(deptHeadA);
        deptA.setLeaderId(deptHeadA.getId());
        departments.save(deptA);

        teamLeadA.setDepartmentId(deptA.getDeptId());
        teamLeadA.setTeamId(teamA.getTeamId());
        teamLeadA.setPosition(Position.TEAM_LEAD);
        users.save(teamLeadA);
        teamA.setLeaderId(teamLeadA.getId());
        teams.save(teamA);

        employeeA.setDepartmentId(deptA.getDeptId());
        employeeA.setTeamId(teamA.getTeamId());
        users.save(employeeA);

        deptHeadB.setDepartmentId(deptB.getDeptId());
        deptHeadB.setPosition(Position.DEPT_HEAD);
        users.save(deptHeadB);
        deptB.setLeaderId(deptHeadB.getId());
        departments.save(deptB);

        teamLeadB.setDepartmentId(deptB.getDeptId());
        teamLeadB.setTeamId(teamB.getTeamId());
        teamLeadB.setPosition(Position.TEAM_LEAD);
        users.save(teamLeadB);
        teamB.setLeaderId(teamLeadB.getId());
        teams.save(teamB);

        employeeB.setDepartmentId(deptB.getDeptId());
        employeeB.setTeamId(teamB.getTeamId());
        users.save(employeeB);

        openTask = task("开放审核任务", deptA.getDeptId(), employeeA.getId(), TaskStatus.PENDING_REVIEW);
        resultTask = task("结果任务", deptA.getDeptId(), employeeA.getId(), TaskStatus.IN_PROGRESS);
        closedTask = task("已完成任务", deptA.getDeptId(), employeeA.getId(), TaskStatus.CLOSED);

        openRequest = events.save(new Notification(NotificationEventType.TASK_REVIEW_REQUESTED,
                openTask, employeeA.getId(), "A员工", NOW, null));
        openTask.setActiveRequestNotificationId(openRequest.getId());
        tasks.save(openTask);
        // 当前唯一审核人：A组组长；结果收件人：当前负责人。
        inbox.saveAll(List.of(new NotificationUser(openRequest.getId(), teamLeadA.getId(), NOW)));
        resultEvent = events.save(new Notification(NotificationEventType.TASK_REVIEW_APPROVED,
                resultTask, employeeA.getId(), "A员工", NOW, null));
        inbox.saveAll(List.of(new NotificationUser(resultEvent.getId(), employeeA.getId(), NOW)));
        // 已完成任务的历史与未读关系不得被后续人事变化重建。
        Notification closedResult = events.save(new Notification(NotificationEventType.TASK_CLOSED,
                closedTask, employeeA.getId(), "A员工", NOW, null));
        inbox.saveAll(List.of(new NotificationUser(closedResult.getId(), employeeA.getId(), NOW)));
    }

    @Test
    @DisplayName("SQLite：未完成责任阻止离职和跨部门调动，已完成责任不阻止")
    void unfinishedResponsibilitiesBlockPersonnelChanges() {
        assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> personnel.disable(adminFact(), employeeA.getId()));
        assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> personnel.assignDepartment(founderFact(), employeeA.getId(), deptB.getDeptId()));
        assertTrue(users.findById(employeeA.getId()).orElseThrow().isActive());
        assertEquals(employeeA.getId(), tasks.findById(openTask.getId()).orElseThrow().getResponsibleUserId());
        jdbc.update("update task set status = 'CLOSED' where responsible_user_id = ?", employeeA.getId());
        em.clear();
        personnel.disable(adminFact(), employeeA.getId());
        assertFalse(users.findById(employeeA.getId()).orElseThrow().isActive());
    }

    @Test
    @DisplayName("SQLite 真实事务：同部门换组后开放请求收件人切到新组长，任务负责人与结果历史不变")
    void sameDepartmentTeamChangeMovesOpenRequestReviewer() {
        User newLead = user("newLead", "新组长", Position.STAFF, deptA.getDeptId(), teamA.getTeamId(),
                AccountStatus.ENABLED);
        Team newTeam = teams.save(new Team("新组", deptA.getDeptId(), null));
        personnel.appointTeamLeader(founderFact(), newTeam.getTeamId(), newLead.getId());
        long versionsBefore = taskVersionCount(openTask.getId());

        personnel.assignTeam(founderFact(), employeeA.getId(), newTeam.getTeamId());

        User moved = users.findById(employeeA.getId()).orElseThrow();
        assertEquals(newTeam.getTeamId(), moved.getTeamId());
        assertEquals(employeeA.getId(), tasks.findById(openTask.getId()).orElseThrow().getResponsibleUserId(),
                "负责人仍在职且有效，不触发顺延");
        assertEquals(versionsBefore, taskVersionCount(openTask.getId()), "无实际顺延不追加版本");

        assertTrue(relationExists(openRequest.getId(), newLead.getId()), "新组长收到开放请求");
        assertTrue(relationExists(openRequest.getId(), teamLeadA.getId()), "历史关系保留但不放行");
        assertEquals(List.of(openTask.getId()),
                events.requestTargetIdsForUser(newLead.getId(),
                        List.of(NotificationEventType.TASK_REVIEW_REQUESTED,
                                NotificationEventType.TASK_CLOSE_REQUESTED)),
                "本人关系内请求候选任务");
        assertEquals(newLead.getId(),
                permission.currentReviewer(tasks.findById(openTask.getId()).orElseThrow()).orElse(-1L),
                "B 解析出的当前唯一审核人");
        assertEquals(TaskPermission.TaskViewScope.Kind.TEAM, permission.viewScope(newLead.getId()).kind(),
                "新组长集合范围为本团队");
        assertTrue(permission.canView(newLead.getId(), tasks.findById(openTask.getId()).orElseThrow()),
                "新组长可查看本团队任务");
        assertEquals(1, notifications.page(newLead.getId(), 0, 20, InboxFilter.ALL, EventCategory.REVIEW).total());
        assertEquals(0, notifications.page(teamLeadA.getId(), 0, 20, InboxFilter.ALL, EventCategory.REVIEW).total());
        assertTrue(relationExists(resultEvent.getId(), employeeA.getId()), "结果历史关系不重建也不删除");
    }

    @Test
    @DisplayName("SQLite 真实事务：跨部门归属失效顺延到任务部门负责人并保留固定归属/请求/关联")
    void departureCrossDepartmentSuccessionUsesDepartmentLeader() {
        long versionsBefore = taskVersionCount(openTask.getId());
        long relation = taskUsers.save(TaskUser.create(openTask.getId(), employeeB.getId())).getId();
        long revisionBefore = openTask.getNotificationRevision();
        long requestBefore = openTask.getActiveRequestNotificationId();

        new TransactionTemplate(tx).executeWithoutResult(s -> {
            jdbc.update("update app_user set department_id=?, team_id=null where user_id=?", deptB.getDeptId(), employeeA.getId());
            em.clear(); correction.userFactChanged(employeeA.getId(), founder.getId());
        });

        Task succeeded = tasks.findById(openTask.getId()).orElseThrow();
        assertEquals(deptHeadA.getId(), succeeded.getResponsibleUserId(), "跨部门失效后顺延到任务部门负责人");
        assertEquals(deptA.getDeptId(), succeeded.getDepartmentId(), "任务所属部门固定不变");
        assertEquals(employeeA.getId(), succeeded.getCreatorId(), "任务创建人固定不变");
        assertEquals(TaskStatus.PENDING_REVIEW, succeeded.getStatus(), "状态不变");
        assertEquals(requestBefore, succeeded.getActiveRequestNotificationId(), "现有请求轮次不变");
        assertEquals(revisionBefore, succeeded.getNotificationRevision(), "通知轮次不变");
        assertEquals(versionsBefore + 1, taskVersionCount(openTask.getId()), "每次实际顺延只追加一条版本");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from task_user where id=? and disabled=0", Integer.class, relation),
                "原普通关联保留");
        assertTrue(relationExists(openRequest.getId(), founder.getId()), "当前唯一审核人收到开放请求");
        assertTrue(relationExists(openRequest.getId(), teamLeadA.getId()),
                "旧组长历史关系仍在库内，仅读取时退出");
        assertEquals(1, notifications.page(founder.getId(), 0, 20, InboxFilter.ALL, EventCategory.REVIEW).total());
        assertEquals(0, notifications.page(teamLeadA.getId(), 0, 20, InboxFilter.ALL, EventCategory.REVIEW).total());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notifications.detail(employeeA.getId(), openRequest.getId())).getCode(),
                "旧负责人读取退出");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notifications.detail(teamLeadA.getId(), openRequest.getId())).getCode(),
                "旧审核人读取退出");
        assertTrue(taskVersionCount(closedTask.getId()) == 0, "已完成任务不参与顺延");
    }

    @Test
    @DisplayName("SQLite 真实事务：回池失效且部门负责人空缺时顺延创始人兜底")
    void poolInvalidationFallsBackToFounderWhenDepartmentLeaderVacant() {
        personnel.clearDepartmentLeader(founderFact(), deptA.getDeptId());
        long versionsBefore = taskVersionCount(openTask.getId());

        new TransactionTemplate(tx).executeWithoutResult(s -> {
            jdbc.update("update app_user set department_id=null, team_id=null where user_id=?", employeeA.getId());
            em.clear(); correction.userFactChanged(employeeA.getId(), founder.getId());
        });

        Task succeeded = tasks.findById(openTask.getId()).orElseThrow();
        assertEquals(founder.getId(), succeeded.getResponsibleUserId(), "部门负责人空缺时创始人兜底");
        assertEquals(deptA.getDeptId(), succeeded.getDepartmentId(), "任务所属部门固定不变");
        assertEquals(employeeA.getId(), succeeded.getCreatorId(), "任务创建人固定不变");
        assertEquals(TaskStatus.PENDING_REVIEW, succeeded.getStatus(), "状态不变");
        assertEquals(versionsBefore + 1, taskVersionCount(openTask.getId()), "只追加一条顺延版本");
        assertEquals(1, notifications.page(founder.getId(), 0, 20, InboxFilter.ALL, EventCategory.REVIEW).total());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notifications.detail(employeeA.getId(), openRequest.getId())).getCode(),
                "回池旧负责人读取退出");
    }

    @Test
    @DisplayName("SQLite 真实事务：离职复职回池、团队删除与已完成任务边界")
    void departureRestorePoolTeamDisableAndCompletedBoundary() {
        new TransactionTemplate(tx).executeWithoutResult(s -> {
            jdbc.update("update app_user set status='DISABLED' where user_id=?", employeeA.getId());
            em.clear(); correction.userDeparted(employeeA.getId(), admin.getId());
        });
        long versionAfterDeparture = taskVersionCount(openTask.getId());
        personnel.restore(adminFact(), employeeA.getId());

        User restored = users.findById(employeeA.getId()).orElseThrow();
        assertTrue(restored.isActive());
        assertNull(restored.getDepartmentId(), "复职回员工池");
        assertEquals(versionAfterDeparture, taskVersionCount(openTask.getId()),
                "复职不重复顺延已完成事实");

        personnel.disableTeam(founderFact(), teamA.getTeamId());
        assertEquals(RecordStatus.DISABLED, teams.findByTeamId(teamA.getTeamId()).orElseThrow().getStatus());
        assertEquals(versionAfterDeparture, taskVersionCount(openTask.getId()),
                "团队删除不改变已完成顺延结果");
        assertEquals(0, taskVersionCount(closedTask.getId()), "已完成任务始终不追加版本");
    }

    @Test
    @DisplayName("SQLite 真实事务：部门归档在组织锁内清个人顺序且不补投通知")
    void departmentArchiveClearsOrdersWithoutNotificationRefresh() {
        long relation = taskUsers.save(TaskUser.create(openTask.getId(), teamLeadA.getId())).getId();
        jdbc.update("update task_user set display_order=1 where id=?", relation);
        long eventsBefore = jdbc.queryForObject("select count(*) from notification", Long.class);
        long inboxBefore = jdbc.queryForObject("select count(*) from notification_user", Long.class);

        personnel.archiveDepartment(founderFact(), deptA.getDeptId());

        assertEquals(RecordStatus.DISABLED, departments.findByDeptId(deptA.getDeptId()).orElseThrow().getStatus());
        assertNull(jdbc.queryForObject("select display_order from task_user where id=?", Integer.class, relation),
                "归档清空个人顺序");
        assertEquals(eventsBefore, jdbc.queryForObject("select count(*) from notification", Long.class));
        assertEquals(inboxBefore, jdbc.queryForObject("select count(*) from notification_user", Long.class),
                "归档不新建、不改写通知关系");
        assertEquals(0, notifications.page(teamLeadA.getId(), 0, 20, InboxFilter.ALL, EventCategory.ALL).total(),
                "归档任务退出普通通知读取");
    }

    @Test
    @DisplayName("SQLite 真实事务：修正失败整体回滚；重复命令幂等；只读零写入")
    void correctionFailureRollsBackAndReadsAreSideEffectFree() {
        User newLead = user("newLead2", "新组长2", Position.STAFF, deptA.getDeptId(), teamA.getTeamId(),
                AccountStatus.ENABLED);
        Team newTeam = teams.save(new Team("新组2", deptA.getDeptId(), null));
        personnel.assignTeam(founderFact(), employeeA.getId(), newTeam.getTeamId());
        Task failTask = task("待刷新任务", deptA.getDeptId(), employeeA.getId(), TaskStatus.PENDING_REVIEW);
        Notification failRequest = events.save(new Notification(NotificationEventType.TASK_REVIEW_REQUESTED,
                failTask, employeeA.getId(), "A员工", NOW, null));
        failTask.setActiveRequestNotificationId(failRequest.getId());
        tasks.save(failTask);
        inbox.saveAll(List.of(new NotificationUser(failRequest.getId(), deptHeadA.getId(), NOW)));
        jdbc.execute("create trigger fail_inbox before insert on notification_user "
                + "begin select raise(abort, 'forced inbox failure'); end");
        try {
            assertThrows(RuntimeException.class,
                    () -> personnel.appointTeamLeader(founderFact(), newTeam.getTeamId(), newLead.getId()));
        } finally {
            jdbc.execute("drop trigger if exists fail_inbox");
        }
        assertNull(teams.findByTeamId(newTeam.getTeamId()).orElseThrow().getLeaderId(),
                "关系刷新失败必须回滚任命");
        assertEquals(Position.STAFF, users.findById(newLead.getId()).orElseThrow().getPosition());

        long eventsBefore = jdbc.queryForObject("select count(*) from notification", Long.class);
        long inboxBefore = jdbc.queryForObject("select count(*) from notification_user", Long.class);
        long versionsBefore = taskVersionCount(openTask.getId());
        notifications.page(founder.getId(), 0, 20, InboxFilter.ALL, EventCategory.ALL);
        notifications.unread(founder.getId());
        assertEquals(eventsBefore, jdbc.queryForObject("select count(*) from notification", Long.class));
        assertEquals(inboxBefore, jdbc.queryForObject("select count(*) from notification_user", Long.class));
        assertEquals(versionsBefore, taskVersionCount(openTask.getId()), "读取不追加任务版本");

        // 幂等：同一有效归属命令再次执行不产生新的关系或版本。
        personnel.assignTeam(founderFact(), employeeA.getId(), teamA.getTeamId());
        long afterFirst = jdbc.queryForObject("select count(*) from notification_user", Long.class);
        personnel.assignTeam(founderFact(), employeeA.getId(), teamA.getTeamId());
        assertEquals(afterFirst, jdbc.queryForObject("select count(*) from notification_user", Long.class));
    }

    @Test
    @DisplayName("SQLite 真实 SQL：原评论不可用时列表/count/未读/详情一致剔除")
    void unavailableOriginalCommentIsExcludedFromPagedInboxAndUnread() {
        Comment comment = new TransactionTemplate(tx).execute(status ->
                comments.save(new Comment("评论", TargetType.TASK, resultTask.getId(),
                        teamLeadA.getId(), NOW)));
        assertNotNull(comment);
        Notification commentEvent = events.save(new Notification(
                NotificationEventType.TASK_COMMENT_CREATED, "TASK", resultTask.getId(),
                resultTask.getName(), resultTask.getNotificationRevision(), teamLeadA.getId(),
                "A组长", NOW, comment.getId(), "评论摘要"));
        inbox.saveAll(List.of(new NotificationUser(commentEvent.getId(), employeeA.getId(), NOW)));
        long unreadBeforeComment = notifications.unread(employeeA.getId()).unreadCount() - 1;

        assertEquals(1, notifications.page(employeeA.getId(), 0, 20, InboxFilter.ALL,
                EventCategory.COMMENT).total());
        assertEquals(unreadBeforeComment + 1, notifications.unread(employeeA.getId()).unreadCount());
        assertNotNull(notifications.detail(employeeA.getId(), commentEvent.getId()));

        jdbc.update("update comment set disabled=1 where comment_id=?", comment.getId());

        assertEquals(0, notifications.page(employeeA.getId(), 0, 20, InboxFilter.ALL,
                EventCategory.COMMENT).total(), "原评论不可用后列表与 count 同源剔除");
        assertEquals(unreadBeforeComment, notifications.unread(employeeA.getId()).unreadCount(),
                "未读统计与列表同源剔除");
        assertThrows(ApiException.class, () -> notifications.detail(employeeA.getId(), commentEvent.getId()),
                "详情与列表同源拒绝");
    }

    @Test
    @DisplayName("SQLite 真实 SQL：同数值 id 的日志评论不能冒充任务评论可用")
    void sameNumericIdCommentOnJournalDoesNotSatisfyTaskCommentAvailability() {
        jdbc.update("insert into journal(id,content,creator_id,business_date,disabled,created_at) "
                        + "values(?,?,?,?,0,?)",
                resultTask.getId(), "同号日志", employeeA.getId(),
                java.sql.Date.valueOf("2026-11-23"), java.sql.Timestamp.from(NOW));
        jdbc.update("insert into comment(comment,target_type,target_id,creator_id,created_at,disabled) "
                        + "values(?,?,?,?,?,0)",
                "日志评论", "JOURNAL", resultTask.getId(), employeeA.getId(),
                java.sql.Timestamp.from(NOW));
        long journalCommentId = jdbc.queryForObject("select max(comment_id) from comment", Long.class);
        Notification mismatched = events.save(new Notification(
                NotificationEventType.TASK_COMMENT_CREATED, "TASK", resultTask.getId(),
                resultTask.getName(), resultTask.getNotificationRevision(), teamLeadA.getId(),
                "A组长", NOW, journalCommentId, "跨类型评论"));
        inbox.saveAll(List.of(new NotificationUser(mismatched.getId(), employeeA.getId(), NOW)));
        long unreadBefore = notifications.unread(employeeA.getId()).unreadCount();

        assertEquals(0, notifications.page(employeeA.getId(), 0, 20, InboxFilter.ALL,
                EventCategory.COMMENT).total(), "targetType 不匹配的评论不得进入任务通知集合");
        assertEquals(unreadBefore, notifications.unread(employeeA.getId()).unreadCount(),
                "未读统计同样按 targetType 匹配");
        assertThrows(ApiException.class, () -> notifications.detail(employeeA.getId(), mismatched.getId()));
    }

    private User user(String username, String realName, Position position, Integer departmentId,
                      Integer teamId, AccountStatus status) {
        User user = new User(username, realName, position);
        user.setPasswordHash("x");
        user.setDepartmentId(departmentId);
        user.setTeamId(teamId);
        user.setStatus(status);
        return users.save(user);
    }

    private Task task(String name, int departmentId, long responsible, TaskStatus status) {
        Task task = Task.create(name, "详情", responsible, departmentId, responsible,
                NOW, NOW.plusSeconds(3600), status, NOW);
        return tasks.save(task);
    }

    private UserFact founderFact() {
        return new UserFact(founder.getId(), Role.FOUNDER);
    }

    private UserFact adminFact() {
        return new UserFact(admin.getId(), Role.ADMIN);
    }

    private long taskVersionCount(long taskId) {
        return jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId);
    }

    private boolean relationExists(long notificationId, long userId) {
        return jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Long.class, notificationId, userId) > 0;
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class Beans {
        @Bean BusinessTime businessTime() {
            return new BusinessTime(Clock.fixed(NOW, ZoneOffset.UTC), ZoneOffset.ofHours(8));
        }

        @Bean BusinessDate businessDate() {
            return new BusinessDate(Clock.fixed(NOW, ZoneOffset.UTC), ZoneOffset.ofHours(8));
        }

        @Bean TaskOrganizationFacts taskOrganizationFacts(JdbcTemplate jdbc) {
            return new TaskOrganizationJdbcAdapter(jdbc);
        }

        @Bean OrganizationHierarchy organizationHierarchy(TaskOrganizationFacts facts) {
            return new OrganizationHierarchy(facts);
        }

        @Bean TaskReviewerResolver taskReviewerResolver(TaskOrganizationFacts facts,
                                                        OrganizationHierarchy hierarchy) {
            return new TaskReviewerResolver(facts, hierarchy);
        }

        @Bean TaskPermission taskPermission(TaskOrganizationFacts facts,
                                            OrganizationHierarchy hierarchy,
                                            TaskReviewerResolver reviewers,
                                            TaskUserRepository relations,
                                            TaskRepository tasks) {
            return new TaskPermission(facts, hierarchy, reviewers, relations,
                    FakePermissionCriteria.authoritativeMatrix(), tasks);
        }

        @Bean UserFactsPort userFactsPort(UserRepository users, EntityManager em,
                                          OrganizationHierarchy hierarchy) {
            return new UserFactsAdapter(users, em, hierarchy);
        }

        @Bean UserLifecycleLockAdapter userLifecycleLock(UserRepository users, EntityManager em) {
            return new UserLifecycleLockAdapter(users, em);
        }

        @Bean SessionRevocation sessionRevocation() {
            return ignored -> {
            };
        }

        @Bean TaskTopOrderService taskTopOrderCleaner(TaskUserRepository relations) {
            return new TaskTopOrderService(relations);
        }

        @Bean TaskWriteDepartmentLock taskWriteDepartmentLock(TaskRepository tasks,
                                                              DepartmentRepository departments) {
            return new TaskWriteDepartmentLock(tasks, departments);
        }

        @Bean TaskVersionRepository taskVersionRepository(EntityManager em, JdbcTemplate jdbc) {
            return new TaskVersionRepository(em, jdbc);
        }

        @Bean TaskVersionRecorder taskVersionRecorder(JdbcTemplate jdbc, EntityManager em,
                                                      BusinessTime time,
                                                      AuditActorFactsPort actors,
                                                      TaskRepository tasks,
                                                      TaskVersionRepository versions,
                                                      TaskWriteDepartmentLock writeLock) {
            return new TaskVersionRecorder(new com.pandora.server.repositories.shared.PersistenceContextRepository(em), time, actors, tasks, versions, writeLock);
        }

        @Bean AuditActorFactsPort auditActorFacts() {
            return id -> Optional.of(new AuditActorFactsPort.Snapshot(id, "操作者", "管理员"));
        }

        @Bean TaskResponsibleSuccession taskResponsibleSuccession(TaskRepository tasks,
                                                                  TaskOrganizationFacts facts,
                                                                  OrganizationHierarchy hierarchy,
                                                                  TaskVersionRecorder versions,
                                                                  TaskWriteDepartmentLock writeLock) {
            return new TaskResponsibleSuccessionService(tasks, facts, hierarchy, versions, writeLock);
        }

        @Bean JournalRepository journalRepository(EntityManager em) {
            return new JournalRepository(em);
        }

        @Bean CommentRepository commentRepository(EntityManager em) {
            return new CommentRepository(em);
        }

        @Bean JournalAccess journalAccess() {
            JournalAccess access = mock(JournalAccess.class);
            when(access.scope(any())).thenReturn(new JournalRepository.Scope(1L, true, Set.of()));
            return access;
        }

        @Bean TargetAccess targetAccess(EntityManager em, TaskRepository tasks,
                                        TaskPermission permission, JournalAccess journals,
                                        UserFactsPort facts, BusinessDate dates,
                                        TaskWriteDepartmentLock writeLock) {
            return new TargetAccess(new com.pandora.server.repositories.JournalRepository.JournalRepository(em), tasks, permission, journals, facts, dates, writeLock);
        }

        @Bean NotificationDeliveryRules notificationDeliveryRules(UserFactsPort facts,
                                                                  TaskPermission permission,
                                                                  TargetAccess access,
                                                                  TaskRepository tasks,
                                                                  TaskUserRepository associations,
                                                                  JournalRepository journals,
                                                                  CommentRepository comments) {
            return new NotificationDeliveryRules(facts, permission, access, tasks, associations,
                    journals, comments);
        }

        @Bean NotificationDeliveryCorrectionService notificationDeliveryCorrectionService(
                NotificationUserRepository inbox, NotificationRepository events,
                TaskRepository tasks, UserFactsPort facts, BusinessTime time,
                NotificationDeliveryRules rules) {
            return new NotificationDeliveryCorrectionService(inbox, events, tasks, facts, time, rules);
        }

        @Bean OrganizationFactCorrectionService organizationFactCorrectionService(
                NotificationDeliveryCorrectionService notifications,
                TaskResponsibleSuccession succession, TaskRepository tasks) {
            return new OrganizationFactCorrectionService(notifications, succession, tasks);
        }

        @Bean OrganizationPersonnelOperations organizationPersonnelOperations(
                UserRepository users, DepartmentRepository departments, TeamRepository teams,
                UserLifecycleLockAdapter locks, EntityManager em,
                OrganizationFactCorrectionService repair, SessionRevocation sessions,
                TaskTopOrderService cleaner) {
            OrganizationWriteGuardRepository guard = mock(OrganizationWriteGuardRepository.class);
            when(guard.lock()).thenReturn(1);
            return new OrganizationPersonnelOperations(users, departments, teams, guard, locks, new com.pandora.server.repositories.shared.PersistenceContextRepository(em),
                    new OrganizationCommandPermission(), repair, sessions,
                    AdminAuditRecorder.NOOP, cleaner);
        }

        @Bean
        OrganizationPersonnelService organizationPersonnelService(OrganizationPersonnelOperations operations) {
            return new OrganizationPersonnelService(operations);
        }

        @Bean com.pandora.server.services.NotificationModule.NotificationOperations notificationOperations(
                NotificationRepository events, NotificationUserRepository inbox,
                TaskRepository tasks, TaskUserRepository associations, UserRepository users,
                UserFactsPort facts, TaskPermission permission, BusinessTime time,
                JournalRepository journals, TargetAccess access, CommentRepository comments,
                NotificationDeliveryRules rules, JournalAccess journalAccess) {
            return new com.pandora.server.services.NotificationModule.NotificationOperations(
                    events, inbox, tasks, associations, users, facts,
                    permission, time, journals, access, comments, rules, journalAccess,
                    new com.pandora.server.services.NotificationModule.NotificationPushScheduler(message -> {}));
        }

        @Bean TaskNotificationService taskNotificationService(
                com.pandora.server.services.NotificationModule.NotificationOperations operations) {
            return new TaskNotificationService(operations);
        }
    }
}
