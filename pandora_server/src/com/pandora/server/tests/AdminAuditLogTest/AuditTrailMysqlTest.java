package com.pandora.server.tests.AdminAuditLogTest;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalWriteService;
import com.pandora.server.requests.GoalWrite;
import com.pandora.server.requests.TaskEditRequest;
import java.time.OffsetDateTime;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.tests.UserTest.TestIdCards;

import com.pandora.server.tests.TaskTest.TaskFixture;

import com.pandora.server.repositories.TagRepository.TagRepository;

import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.GoalService;
import com.pandora.server.services.InsightRetryService;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.UserService;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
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
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskTest.TaskFixture.editRequest;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.services.TagService;
import com.pandora.server.schema.Tag;

/**
 * 系统日志写入覆盖：真实服务、Flyway 权限矩阵、真实事务和只追加表。
 *
 * <p>本类使用固定 UTC 毫秒时钟；操作者由测试身份端口提供，真实 app_user 行只在
 * 快照用例中显式落库。所有断言按动作/目标过滤，不依赖测试执行顺序。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AuditTrailMysqlTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditTrailMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock auditTrailFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-22T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired BusinessDate dates;
    @Autowired UserService userService;
    @Autowired DepartmentService departmentService;
    @Autowired TeamService teamService;
    @Autowired com.pandora.server.services.OrganizationPersonnelService personnel;
    @Autowired GoalService goalService;
    @Autowired TaskService taskService;
    @Autowired TaskUserService taskUserService;
    @Autowired JournalWriteService journalWriter;
    @Autowired JournalService journalReader;
    @Autowired CommentService commentService;
    @Autowired com.pandora.server.services.TagService tagService;
    @Autowired AuthService authService;
    @Autowired InsightRetryService insightRetryService;
    @Autowired com.pandora.server.services.AuditLogService auditLogService;
    @MockitoSpyBean com.pandora.server.repositories.TagRepository.TagRepository tagRepository;
    @MockitoBean EmployeeContractAttachments attachments;

    private final AtomicLong unique = new AtomicLong(System.nanoTime());
    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    @AfterEach
    void clearActorAndFixture() {
        users.clearActor();
        cleanupFixtureUsers();
    }

    private PermissionEvaluator.UserFact user(Role role) {
        var user = users.create(role);
        persistUser(user.id(), role);
        return user;
    }

    /**
     * 测试身份必须落真实 app_user：V26 的 task_user 用户端是物理外键；
     * 同时这让审计 actor 快照走真实列而不是测试 fallback。
     */
    private void persistUser(long id, Role role) {
        TestDatabaseFixtures.upsertUser(jdbc, id,
                "audit-" + id + "-" + UUID.randomUUID().toString().substring(0, 8),
                "审计测试" + id, positionLabel(role));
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

    private void cleanupFixtureUsers() {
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
        jdbc.update("delete from journal where creator_id in (" + placeholders + ")", ids);
        jdbc.update("delete from employee_contract where user_id in (" + placeholders + ")", ids);
        jdbc.update("delete from business_audit_log where actor_user_id in (" + placeholders + ")", ids);
        jdbc.update("delete from app_user where user_id in (" + placeholders + ")", ids);
        fixtureUsers.clear();
    }

    private long totalRows() {
        return jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
    }

    private long failureRows() {
        return jdbc.queryForObject("select count(*) from business_audit_log where success=false",
                Long.class);
    }

    private Map<String, Object> event(AuditAction action, Long targetId) {
        return jdbc.queryForMap("select * from business_audit_log where action_code=? "
                + "and target_id=? and success=true order by id desc limit 1",
                action.name(), targetId);
    }

    private void assertEvent(AuditAction action, long targetId, Long actorId) {
        Map<String, Object> row = event(action, targetId);
        assertEquals(actorId, ((Number) row.get("actor_user_id")).longValue(),
                action + " 的操作者");
        assertEquals(Boolean.TRUE, row.get("success"), action + " 的成功标志");
        assertNotNull(row.get("before_json"), action + " 的操作前快照");
        boolean trigger = action == AuditAction.OWN_PASSWORD_CHANGE
                || action == AuditAction.USER_PASSWORD_RESET;
        if (trigger) {
            // 口令没有可读的新状态：after_json 为空表示触发式操作。
            assertNull(row.get("after_json"), action + " 的触发式空后态");
        } else {
            assertNotNull(row.get("after_json"), action + " 的操作后快照");
        }
    }

    private long count(AuditAction action, Long targetId) {
        if (targetId == null) {
            return jdbc.queryForObject("select count(*) from business_audit_log "
                    + "where action_code=? and target_id is null", Long.class, action.name());
        }
        return jdbc.queryForObject("select count(*) from business_audit_log "
                + "where action_code=? and target_id=?", Long.class, action.name(), targetId);
    }

    @Test void concurrentMemberRetriesRecordOneJoinAndOneReplayThenDisabledRestore() throws Exception {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);
        users.actAs(admin);
        var dept = departmentService.createDepartment(
                new CreateDepartmentRequest("重试审计部-" + unique.incrementAndGet()));
        personnel.assignDepartment(admin, employee.id(), dept.deptId());
        var team = teamService.createTeam(new CreateTeamRequest("重试审计队-" + unique.incrementAndGet(), dept.deptId()));
        var ready = new java.util.concurrent.CountDownLatch(2);
        var start = new java.util.concurrent.CountDownLatch(1);
        var pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            java.util.concurrent.Callable<Void> retry = () -> {
                ready.countDown();
                assertTrue(start.await(10, java.util.concurrent.TimeUnit.SECONDS));
                personnel.assignTeam(admin, employee.id(), team.teamId());
                return null;
            };
            var first = pool.submit(retry);
            var second = pool.submit(retry);
            assertTrue(ready.await(10, java.util.concurrent.TimeUnit.SECONDS));
            start.countDown();
            first.get(20, java.util.concurrent.TimeUnit.SECONDS);
            second.get(20, java.util.concurrent.TimeUnit.SECONDS);
            assertEquals(1,jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_UPDATE' and target_id=? and JSON_EXTRACT(after_json,'$.teamId')=?",Integer.class,employee.id(),team.teamId()));
            personnel.clearTeam(admin,employee.id());
            personnel.assignTeam(admin,employee.id(),team.teamId());
            assertEquals(2,jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_UPDATE' and target_id=? and JSON_EXTRACT(after_json,'$.teamId')=?",Integer.class,employee.id(),team.teamId()));
        } finally {
            start.countDown();
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(10, java.util.concurrent.TimeUnit.SECONDS));
            personnel.clearTeam(admin, employee.id());
            teamService.deleteTeam(team.teamId());
            personnel.clearDepartment(admin, employee.id());
            departmentService.deleteDepartment(dept.deptId());
        }
    }

    @Test void auditReadDoesNotUseStdout() {
        var admin = user(Role.ADMIN);
        var founder = user(Role.FOUNDER);
        var tag = tagService.create(founder, new TagWrite("stdout-" + unique.incrementAndGet(), "#123456"));
        System.out.println("stdout-content-" + unique.incrementAndGet());
        var page = auditLogService.page(admin, null, null, null, null, null, 0, 100);
        assertTrue(page.items().stream().anyMatch(item ->
                item.action() == AuditAction.TAG_CREATE && item.targetId().equals(tag.tagId())),
                "查询只读 business_audit_log，不读 stdout");
    }

    @Test void mixedRolesAndChannelsAppendOneEach() {
        var admin = user(Role.ADMIN);
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);

        var tag = tagService.create(founder, new TagWrite("审计标签-" + unique.incrementAndGet(), "#112233"));
        long journal = journalWriter.save(employee, employee.id(), dates.today(), "审计原文").id();
        var created = userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                "audit-user-" + unique.incrementAndGet(), "审计用户", TestIdCards.next(), null, null, null));
        long contractId = jdbc.queryForObject(
                "select contract_id from employee_contract where user_id=?", Long.class, created.userId());

        assertEvent(AuditAction.TAG_CREATE, tag.tagId(), founder.id());
        assertEvent(AuditAction.JOURNAL_CREATE, journal, employee.id());
        assertEvent(AuditAction.USER_CREATE, created.userId(), admin.id());
        assertEvent(AuditAction.EMPLOYEE_CONTRACT_CREATE, contractId, admin.id());
        assertEquals(1, count(AuditAction.TAG_CREATE, tag.tagId()));
        assertEquals(1, count(AuditAction.JOURNAL_CREATE, journal));
        assertEquals(1, count(AuditAction.USER_CREATE, created.userId()));
        assertEquals(1, count(AuditAction.EMPLOYEE_CONTRACT_CREATE, contractId));
    }

    @Test void actorSnapshotAndOccurredAtRemainHistorical() {
        var founder = user(Role.FOUNDER);
        jdbc.update("update app_user set real_name='快照甲', position_name='创始人' where user_id=?",
                founder.id());
        var tag = tagService.create(founder, new TagWrite("快照标签-" + unique.incrementAndGet(), "#334455"));
        Map<String, Object> row = event(AuditAction.TAG_CREATE, tag.tagId());
        assertEquals("快照甲", row.get("actor_name"));
        assertEquals("创始人", row.get("actor_position"));
        java.time.LocalDateTime occurred = jdbc.queryForObject(
                "select occurred_at from business_audit_log where action_code='TAG_CREATE' "
                        + "and target_id=?", java.time.LocalDateTime.class, tag.tagId());
        assertEquals(java.time.LocalDateTime.ofInstant(
                Instant.parse("2026-10-22T02:00:00Z"), ZoneOffset.UTC), occurred);

        jdbc.update("update app_user set real_name='快照乙', position_name='员工' where user_id=?",
                founder.id());
        Map<String, Object> historical = event(AuditAction.TAG_CREATE, tag.tagId());
        assertEquals("快照甲", historical.get("actor_name"));
        assertEquals("创始人", historical.get("actor_position"));
    }

    @Test void readsDoNotAppend() {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);
        users.actAs(admin);
        long journal = journalWriter.save(employee, employee.id(), dates.today(), "只读测试").id();
        long before = totalRows();

        tagService.page(0, 20);
        userService.list(admin, 0, 20, "ENABLED");
        taskService.list(employee.id(), null, null, null, null, false, 0, 20);
        journalReader.page(employee, employee.id(), dates.today(), dates.today(), 0, 20);
        journalReader.get(employee, journal);
        commentService.page(employee, TargetType.JOURNAL, journal, 0, 20);
        goalService.page(admin, null, 0, 20);
        departmentService.readDepartments(null, 0, 20);
        teamService.readTeams(null, 0, 20);
        auditLogService.page(admin, null, null, null, null, null, 0, 20);

        assertEquals(before, totalRows(), "读取不产生系统日志");
    }

    @Test void loginFailureAndAiRetryDoNotAppend() {
        var employee = user(Role.EMPLOYEE);
        long before = totalRows();
        assertThrows(RuntimeException.class,
                () -> authService.login("missing-" + unique.incrementAndGet(), "bad", "audit-test"));
        authService.logout("Bearer missing-session");
        assertThrows(RuntimeException.class, () -> insightRetryService.retry(employee));
        assertEquals(before, totalRows(), "登录/登出与 AI 重试不产生系统日志");
    }

    @Test void profileOrganizationGoalActionsUseFixedCodes() {
        var admin = user(Role.ADMIN);
        var deptHead = user(Role.DEPARTMENT_HEAD);
        var employee = user(Role.EMPLOYEE);
        users.actAs(admin);

        var created = userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                "audit-profile-" + unique.incrementAndGet(), "资料用户", TestIdCards.next(), null, null, null));
        userService.update(admin, created.userId(), new UserDtos.UpdateRequest("资料用户二", null, null, null, null));
        var reset = userService.resetPassword(admin, created.userId());
        var target = new PermissionEvaluator.UserFact(created.userId(), Role.EMPLOYEE);
        userService.changeOwnPassword(target, reset.initialPassword(), "NewPassw0rd!");
        userService.updateSelf(target, new UserDtos.SelfUpdateRequest(null, "13800000000", null));
        userService.disable(admin, created.userId());
        assertEvent(AuditAction.USER_CREATE, created.userId(), admin.id());
        assertEvent(AuditAction.USER_UPDATE, created.userId(), admin.id());
        assertEvent(AuditAction.USER_PASSWORD_RESET, created.userId(), admin.id());
        assertEvent(AuditAction.OWN_PASSWORD_CHANGE, created.userId(), created.userId());
        assertEvent(AuditAction.PROFILE_UPDATE, created.userId(), created.userId());
        assertEvent(AuditAction.USER_DISABLE, created.userId(), admin.id());

        var dept = departmentService.createDepartment(
                new CreateDepartmentRequest("审计部-" + unique.incrementAndGet()));
        departmentService.updateDepartment(dept.deptId(),
                new UpdateDepartmentRequest("审计部改-" + unique.incrementAndGet()));
        personnel.assignDepartment(admin, employee.id(), dept.deptId());
        var team = teamService.createTeam(new CreateTeamRequest("审计队-" + unique.incrementAndGet(), dept.deptId()));
        teamService.updateTeam(team.teamId(), new UpdateTeamRequest("审计队改-" + unique.incrementAndGet()));
        personnel.assignTeam(admin, employee.id(), team.teamId());
        personnel.clearTeam(admin, employee.id());
        teamService.deleteTeam(team.teamId());
        personnel.clearDepartment(admin, employee.id());
        departmentService.deleteDepartment(dept.deptId());

        assertEvent(AuditAction.DEPARTMENT_CREATE, dept.deptId(), admin.id());
        assertEvent(AuditAction.DEPARTMENT_UPDATE, dept.deptId(), admin.id());
        assertEvent(AuditAction.USER_UPDATE, employee.id(), admin.id());

        assertEvent(AuditAction.DEPARTMENT_DISABLE, dept.deptId(), admin.id());
        assertEvent(AuditAction.TEAM_CREATE, team.teamId(), admin.id());
        assertEvent(AuditAction.TEAM_UPDATE, team.teamId(), admin.id());

        assertEvent(AuditAction.TEAM_DISABLE, team.teamId(), admin.id());
        Map<String, Object> member = event(AuditAction.USER_UPDATE, employee.id());
        assertEquals(employee.id(), ((Number) member.get("target_id")).longValue());
        assertTrue(jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_UPDATE' and target_id=? and JSON_EXTRACT(after_json,'$.departmentId')=?", Long.class, employee.id(), dept.deptId()) > 0);
        assertTrue(jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_UPDATE' and target_id=? and JSON_EXTRACT(after_json,'$.teamId')=?", Long.class, employee.id(), team.teamId()) > 0);

        var first = goalService.create(admin, "目标一-" + unique.incrementAndGet());
        goalService.edit(admin, first.id(), "目标一改-" + unique.incrementAndGet());
        long revision = goalService.home(admin).revision();
        goalService.configure(admin, revision, List.of(first.id()));
        goalService.archive(admin, first.id(), goalService.home(admin).revision());
        var second = goalService.create(admin, "目标二-" + unique.incrementAndGet());
        goalService.configure(admin, goalService.home(admin).revision(), List.of(second.id()));
        goalService.disable(admin, second.id(), goalService.home(admin).revision());
        assertEvent(AuditAction.GOAL_CREATE, first.id(), admin.id());
        assertEvent(AuditAction.GOAL_UPDATE, first.id(), admin.id());
        assertEvent(AuditAction.GOAL_ARCHIVE, first.id(), admin.id());
        assertEvent(AuditAction.GOAL_DISABLE, second.id(), admin.id());
        assertEquals(2, jdbc.queryForObject("select count(*) from business_audit_log "
                + "where action_code='GOAL_HOME_UPDATE' and actor_user_id=?", Long.class, admin.id()));
    }

    @Test void taskAndPersonalPreferenceActions() {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);
        var head = user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);

        var task = taskService.create(admin.id(), users.inDepartment(admin.id(), createRequest("审计任务", "详情", at(1), at(5),
                List.of()))).task();
        taskService.edit(admin.id(), task.id(), editRequest("审计任务改", at(1), at(6)));
        taskService.replaceAssignees(admin.id(), task.id(), List.of(employee.id()));

        var pending = taskService.create(employee.id(), users.inDepartment(employee.id(), createRequest("待审任务", "详情", at(1), at(5),
                List.of(employee.id())))).task();
        taskService.review(head.id(), pending.id(), TaskReviewRequest.ReviewDecision.ACCEPT);
        taskService.terminate(employee.id(), pending.id());
        taskService.review(head.id(), pending.id(), TaskReviewRequest.ReviewDecision.ACCEPT);

        var rejected = taskService.create(employee.id(), users.inDepartment(employee.id(), createRequest("驳回任务", "详情", at(1), at(5),
                List.of(employee.id())))).task();
        taskService.review(head.id(), rejected.id(), TaskReviewRequest.ReviewDecision.REJECT);
        taskService.resubmit(employee.id(), rejected.id(), editRequest("驳回后重提", at(2), at(6)));

        taskUserService.replacePersonalTop(employee.id(),
                List.of(new PersonalTopTasksRequest.Entry(rejected.id(), 1)));

        assertEvent(AuditAction.TASK_CREATE, task.id(), admin.id());
        assertEvent(AuditAction.TASK_UPDATE, task.id(), admin.id());
        assertEvent(AuditAction.TASK_ASSIGNEES_REPLACE, task.id(), admin.id());
        assertEvent(AuditAction.TASK_TERMINATE, pending.id(), employee.id());
        assertEvent(AuditAction.TASK_REVIEW, pending.id(), head.id());
        assertEvent(AuditAction.TASK_REVIEW, rejected.id(), head.id());
        assertEvent(AuditAction.TASK_RESUBMIT, rejected.id(), employee.id());
        assertEvent(AuditAction.PERSONAL_TOP_TASKS_UPDATE, employee.id(), employee.id());
        String snapshot = event(AuditAction.TASK_CREATE, task.id()).get("after_json").toString();
        assertTrue(snapshot.contains("审计任务"));
        assertFalse(snapshot.contains("详情"));
        assertFalse(snapshot.contains("assigneeIds"));
        assertTrue(snapshot.length() <= 8192);
    }

    @Test void journalActionsUseCreateUpdateBackfill() {
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);
        var tag = tagService.create(founder, new TagWrite("日志标签-" + unique.incrementAndGet(), "#445566"));
        LocalDate today = dates.today();

        long created = journalWriter.save(employee, employee.id(), today, "今天原文",
                List.of(tag.tagId(), tag.tagId())).id();
        journalWriter.save(employee, employee.id(), today, "今天更新");
        long yesterday = journalWriter.save(employee, employee.id(), today.minusDays(1), "补写昨天",
                List.of(tag.tagId())).id();
        long beforeYesterday = journalWriter.save(employee, employee.id(), today.minusDays(2), "补写前天").id();

        assertEvent(AuditAction.JOURNAL_CREATE, created, employee.id());
        assertEvent(AuditAction.JOURNAL_UPDATE, created, employee.id());
        assertEvent(AuditAction.JOURNAL_BACKFILL, yesterday, employee.id());
        assertEvent(AuditAction.JOURNAL_BACKFILL, beforeYesterday, employee.id());
        assertEquals(0, count(AuditAction.TAG_TARGET_ADD, created),
                "初始标签不额外拆成标签关系事件");
        String journalSnapshot = event(AuditAction.JOURNAL_CREATE, created).get("after_json").toString();
        assertTrue(journalSnapshot.contains(today.toString()));
        assertTrue(journalSnapshot.contains("contentSummary"));
        assertFalse(journalSnapshot.contains("今天原文"));
        assertTrue(journalSnapshot.length() <= 8192);
    }

    @Test void tagAndCommentActionsUseRelatedTargets() {
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);
        var tag = tagService.create(founder, new TagWrite("关系标签-" + unique.incrementAndGet(), "#778899"));
        tagService.edit(founder, tag.tagId(), new TagWrite("关系标签改-" + unique.incrementAndGet(), "#8899AA"));
        long journal = journalWriter.save(employee, employee.id(), dates.today(), "评论原文").id();
        tagService.mark(employee, TargetType.JOURNAL, journal, tag.tagId(), true);
        tagService.mark(employee, TargetType.JOURNAL, journal, tag.tagId(), false);
        var comment = commentService.create(employee,
                new CommentWrite(TargetType.JOURNAL, journal, "评论正文"));
        tagService.delete(founder, tag.tagId());

        assertEvent(AuditAction.TAG_CREATE, tag.tagId(), founder.id());
        assertEvent(AuditAction.TAG_UPDATE, tag.tagId(), founder.id());
        assertEvent(AuditAction.TAG_TARGET_ADD, journal, employee.id());
        assertEvent(AuditAction.TAG_TARGET_REMOVE, journal, employee.id());
        assertEvent(AuditAction.TAG_DISABLE, tag.tagId(), founder.id());
        assertEvent(AuditAction.COMMENT_CREATE, comment.commentId(), employee.id());
        Map<String, Object> add = jdbc.queryForMap("select * from business_audit_log "
                + "where action_code='TAG_TARGET_ADD' and target_id=? order by id desc limit 1", journal);
        assertEquals("TAG", add.get("related_type"));
        assertEquals(tag.tagId(), ((Number) add.get("related_id")).longValue());
        Map<String, Object> commentCreate = jdbc.queryForMap("select * from business_audit_log "
                + "where action_code='COMMENT_CREATE' and target_id=? order by id desc limit 1",
                comment.commentId());
        assertEquals("JOURNAL", commentCreate.get("related_type"));
        assertEquals(journal, ((Number) commentCreate.get("related_id")).longValue());
        String tagSnapshot = event(AuditAction.TAG_CREATE, tag.tagId()).get("after_json").toString();
        assertTrue(tagSnapshot.contains("关系标签"));
        assertTrue(tagSnapshot.length() <= 8192);
        String commentSnapshot = commentCreate.get("after_json").toString();
        assertTrue(commentSnapshot.contains("contentSummary"));
        assertFalse(commentSnapshot.contains("评论正文"));
        assertTrue(commentSnapshot.length() <= 8192);
    }

    // 方法名保留已审 test-plan 的 locator；断言语义已按新合同改为“失败必须落库”。
    @Test void validationAndBusiness500FailuresDoNotAppend() {
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        long before = failureRows();

        assertThrows(RuntimeException.class,
                () -> tagService.create(founder, new TagWrite("", "#000000")));
        journalWriter.save(employee, employee.id(), dates.today(), "失败边界");
        assertThrows(RuntimeException.class,
                () -> journalWriter.save(peer, employee.id(), dates.today(), "无权"));
        journalWriter.save(employee, employee.id(), dates.today().minusDays(1), "昨天");
        long historical = jdbc.queryForObject("select id from journal where creator_id=? and business_date=?",
                Long.class, employee.id(), dates.today().minusDays(1));
        // 可编辑窗口按创建时刻判定：把这一行推出 24 小时窗口后再改写即 409。
        jdbc.update("update journal set created_at = utc_timestamp(3) - interval 30 hour where id=?",
                historical);
        assertThrows(RuntimeException.class,
                () -> journalWriter.save(employee, employee.id(), dates.today().minusDays(1), "超出窗口的改写"));

        doThrow(new IllegalStateException("tag store down"))
                .when(tagRepository).save(any(com.pandora.server.schema.Tag.class));
        try {
            assertThrows(org.springframework.dao.InvalidDataAccessApiUsageException.class,
                    () -> tagService.create(founder,
                            new TagWrite("500-" + unique.incrementAndGet(), "#000000")));
        } finally {
            org.mockito.Mockito.doCallRealMethod()
                    .when(tagRepository).save(any(com.pandora.server.schema.Tag.class));
        }

        assertEquals(before + 4, failureRows(),
                "400/403/409 与业务 500 各产生一条失败审计");
        assertTrue(count(AuditAction.JOURNAL_UPDATE, historical) > 0);
        Map<String, Object> conflict = jdbc.queryForMap("select * from business_audit_log "
                + "where action_code='JOURNAL_UPDATE' and target_id=? and success=false "
                + "order by id desc limit 1", historical);
        assertEquals("STATE_CONFLICT", conflict.get("error_code"));
        assertTrue(before < failureRows(), "失败记录已追加");
    }
}
