package com.pandora.server.tests.AdminAuditLogTest;
import com.pandora.server.services.JournalWriteService;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.tests.UserTest.TestIdCards;

import com.pandora.server.tests.TaskTest.TaskFixture;

import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AdminAuditLogModule.AuditAppender;
import com.pandora.server.services.AuditFailureService;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.GoalService;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;
import com.pandora.server.services.TagService;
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
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doCallRealMethod;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doThrow;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Tag;

/**
 * 已认证业务写失败的审计落库：原业务回滚、失败独立事务、原错误保留、单终态与
 * 稳定安全码。成功审计失败仍回滚业务，且失败记录不伪造创建目标 id。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AuditFailureMysqlTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditFailureMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock failureFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-22T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired UserService userService;
    @Autowired DepartmentService departmentService;
    @Autowired TeamService teamService;
    @Autowired GoalService goalService;
    @Autowired TaskService taskService;
    @Autowired TagService tagService;
    @Autowired JournalWriteService journalWriter;
    @Autowired CommentService commentService;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;

    @MockitoSpyBean TagRepository tagRepository;
    @MockitoSpyBean JournalRepository journalRepository;
    @MockitoSpyBean AuditAppender auditAppender;
    @MockitoSpyBean AuditFailureService failureWriter;
    @MockitoSpyBean TaskUserOperations taskUserServiceSpy;
    @MockitoBean EmployeeContractAttachments attachments;

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();

    private com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact user(Role role) {
        var user = users.create(role);
        TestDatabaseFixtures.upsertUser(jdbc, user.id(),
                "failure-" + user.id() + "-" + UUID.randomUUID().toString().substring(0, 8),
                "失败测试" + user.id(), positionLabel(role));
        fixtureUsers.add(user.id());
        return user;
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

    @Test
    void duplicateTagEditAuditsActualOldValueAndUnauthorizedEditHasNoSnapshot() {
        var founder = user(Role.FOUNDER);
        String oldName = "old-" + UUID.randomUUID().toString().substring(0, 8);
        String attemptedName = "other-" + UUID.randomUUID().toString().substring(0, 8);
        long tagId = tagService.create(founder, new TagWrite(oldName, "#123456")).tagId();
        tagService.create(founder, new TagWrite(attemptedName, "#654321"));
        assertThrows(RuntimeException.class, () -> tagService.edit(founder, tagId,
                new TagWrite(attemptedName, "#654321")));
        assertEquals(oldName, jdbc.queryForObject("select JSON_UNQUOTE(JSON_EXTRACT(before_json,'$.name')) "
                + "from business_audit_log where action_code='TAG_UPDATE' and target_id=? and success=false order by id desc limit 1",
                String.class, tagId));
        assertEquals(oldName, jdbc.queryForObject("select content from tag where tag_id=?", String.class, tagId));
        var employee = user(Role.EMPLOYEE);
        assertThrows(RuntimeException.class, () -> tagService.edit(employee, tagId,
                new TagWrite(attemptedName, "#654321")));
        assertEquals("{}", jdbc.queryForObject("select before_json from business_audit_log "
                + "where action_code='TAG_UPDATE' and target_id=? and success=false order by id desc limit 1",
                String.class, tagId));
    }

    @AfterEach
    void cleanup() {
        users.clearActor();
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

    private long count(AuditAction action, boolean success) {
        return jdbc.queryForObject("select count(*) from business_audit_log "
                + "where action_code=? and success=?", Long.class, action.name(), success);
    }

    private Map<String, Object> row(AuditAction action) {
        return jdbc.queryForMap("select * from business_audit_log "
                + "where action_code=? and success=false order by id desc limit 1", action.name());
    }

    private Map<String, Object> failureRow(AuditAction action, long targetId) {
        return jdbc.queryForMap("select * from business_audit_log where action_code=? "
                + "and target_id=? and success=false order by id desc limit 1",
                action.name(), targetId);
    }

    @Test void permissionValidationConflictAndServerFailuresAppendAfterRollback() {
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        long tagFailuresBefore = count(AuditAction.TAG_CREATE, false);

        assertThrows(RuntimeException.class,
                () -> journalWriter.save(peer, employee.id(), dates.today(), "无权写入"));
        Map<String, Object> forbidden = row(AuditAction.JOURNAL_CREATE);
        assertEquals("FORBIDDEN", forbidden.get("error_code"));
        assertNull(forbidden.get("target_id"), "创建失败不伪造目标 id");

        assertThrows(RuntimeException.class,
                () -> tagService.create(founder, new TagWrite("失败标签", "#000")));
        Map<String, Object> validation = row(AuditAction.TAG_CREATE);
        assertEquals("VALIDATION_FAILED", validation.get("error_code"));

        String duplicate = "重复标签-" + UUID.randomUUID();
        tagService.create(founder, new TagWrite(duplicate, "#123456"));
        assertThrows(RuntimeException.class,
                () -> tagService.create(founder, new TagWrite(duplicate, "#123456")));
        assertEquals("STATE_CONFLICT", row(AuditAction.TAG_CREATE).get("error_code"));

        doThrow(new IllegalStateException("tag store down"))
                .when(tagRepository).save(any(com.pandora.server.schema.Tag.class));
        try {
            assertThrows(RuntimeException.class,
                    () -> tagService.create(founder,
                            new TagWrite("服务失败-" + UUID.randomUUID(), "#654321")));
        } finally {
            doCallRealMethod().when(tagRepository)
                    .save(any(com.pandora.server.schema.Tag.class));
        }
        Map<String, Object> server = row(AuditAction.TAG_CREATE);
        assertEquals("INTERNAL_ERROR", server.get("error_code"));
        assertFalse(String.valueOf(server.get("error_reason")).contains("tag store down"));
        assertFalse(String.valueOf(server.get("error_reason")).contains("Exception"));
        assertEquals(tagFailuresBefore + 3, count(AuditAction.TAG_CREATE, false));
    }

    @Test void unauthenticatedRequestsDoNotForgeActor() {
        var employee = user(Role.EMPLOYEE);
        long before = count(AuditAction.OWN_PASSWORD_CHANGE, false);
        assertThrows(RuntimeException.class,
                () -> userService.changeOwnPassword(employee, "wrong", "NewPassw0rd!"));
        assertEquals(before, count(AuditAction.OWN_PASSWORD_CHANGE, false),
                "401 不是已认证业务写失败，不产生失败审计");
    }

    @Test void failureReasonsAreStableAndSafe() {
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);

        assertThrows(RuntimeException.class,
                () -> journalWriter.save(peer, employee.id(), dates.today(), "无权写入"));
        Map<String, Object> forbidden = row(AuditAction.JOURNAL_CREATE);
        assertEquals("FORBIDDEN", forbidden.get("error_code"));
        assertEquals("无权限执行此操作", forbidden.get("error_reason"));
        assertFalse(String.valueOf(forbidden.get("error_reason")).contains("Exception"));
        assertFalse(String.valueOf(forbidden.get("error_reason")).contains("SQL"));

        assertThrows(RuntimeException.class,
                () -> tagService.create(founder, new TagWrite("失败标签", "#000")));
        Map<String, Object> validation = row(AuditAction.TAG_CREATE);
        assertEquals("VALIDATION_FAILED", validation.get("error_code"));
        assertEquals("请求参数校验失败", validation.get("error_reason"));
    }

    @Test void failedCreateUsesNullTargetIdWithoutFabrication() {
        var admin = user(Role.ADMIN);
        var existing = userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                "failure-user-" + UUID.randomUUID(), "失败用户", TestIdCards.next(), null, null, null));
        fixtureUsers.add(existing.userId());
        long before = count(AuditAction.USER_CREATE, false);
        assertThrows(RuntimeException.class,
                () -> userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                        existing.username(), "重复", TestIdCards.next(), null, null, null)));
        assertEquals(before + 1, count(AuditAction.USER_CREATE, false));
        assertNull(row(AuditAction.USER_CREATE).get("target_id"),
                "生成 id 前失败的目标为空");

        assertThrows(RuntimeException.class,
                () -> userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                        "", "无效", TestIdCards.next(), null, null, null)));
        assertEquals(before + 2, count(AuditAction.USER_CREATE, false));
        assertNull(row(AuditAction.USER_CREATE).get("target_id"));
    }

    @Test void failureAuditUsesIndependentTransactionAfterRollback() {
        var founder = user(Role.FOUNDER);
        String name = "审计失败回滚-" + UUID.randomUUID();
        doThrow(new IllegalStateException("success audit down"))
                .when(auditAppender).appendSuccess(anyLong(), eq(AuditAction.TAG_CREATE),
                        any(), any(), any(), any(), any(), any());
        try {
            assertThrows(RuntimeException.class,
                    () -> tagService.create(founder, new TagWrite(name, "#112233")));
        } finally {
            doCallRealMethod().when(auditAppender).appendSuccess(anyLong(), eq(AuditAction.TAG_CREATE),
                    any(), any(), any(), any(), any(), any());
        }
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from tag where content=?", Long.class, name));
        Map<String, Object> failure = jdbc.queryForMap("select * from business_audit_log "
                + "where action_code='TAG_CREATE' and success=false order by id desc limit 1");
        assertNull(failure.get("target_id"), "已生成 id 后回滚不得伪造目标 id");
        assertEquals("INTERNAL_ERROR", failure.get("error_code"));
    }

    @Test void rewriteExistingJournalFailureCarriesUpdateIdentityForTodayAndHistory() {
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        var today = dates.today();
        long todayJournal = journalWriter.save(employee, employee.id(), today, "今日正文").id();
        long historyJournal = journalWriter.save(employee, employee.id(), today.minusDays(1),
                "历史正文").id();

        var todayFailure = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> journalWriter.rewrite(peer, todayJournal, "越权今日"));
        assertEquals(403, todayFailure.status());
        assertFalse(todayFailure.getMessage().contains("今日正文"));
        Map<String, Object> todayRow = failureRow(AuditAction.JOURNAL_UPDATE, todayJournal);
        assertEquals("FORBIDDEN", todayRow.get("error_code"));
        assertEquals(todayJournal, ((Number) todayRow.get("target_id")).longValue());

        var historyFailure = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> journalWriter.rewrite(peer, historyJournal, "越权历史"));
        assertEquals(403, historyFailure.status());
        assertFalse(historyFailure.getMessage().contains("历史正文"));
        Map<String, Object> historyRow = failureRow(AuditAction.JOURNAL_UPDATE, historyJournal);
        assertEquals("FORBIDDEN", historyRow.get("error_code"));
        assertEquals(historyJournal, ((Number) historyRow.get("target_id")).longValue());
    }

    @Test void rewriteMissingInitialLookupPersistsOneUpdateFailure() {
        var employee = user(Role.EMPLOYEE);
        long missingId = jdbc.queryForObject("select coalesce(max(id), 0) + 1000000 from journal", Long.class);

        var error = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> journalWriter.rewrite(employee, missingId, "不存在的日志更新"));

        assertEquals(404, error.status());
        assertEquals(1L, jdbc.queryForObject("select count(*) from business_audit_log "
                        + "where actor_user_id=? and action_code='JOURNAL_UPDATE' and target_id=?",
                Long.class, employee.id(), missingId));
        Map<String, Object> row = failureRow(AuditAction.JOURNAL_UPDATE, missingId);
        assertEquals("NOT_FOUND", row.get("error_code"));
        assertEquals(Boolean.FALSE, row.get("success"));
        assertEquals(0L, jdbc.queryForObject("select count(*) from journal where id=?", Long.class, missingId));
    }

    @Test void rewriteInitialLookupErrorRollsBackBeforeOneIndependentFailure() {
        var employee = user(Role.EMPLOYEE);
        long id = journalWriter.save(employee, employee.id(), dates.today(), "原始正文").id();
        RuntimeException original = new IllegalStateException("private database diagnosis");
        doAnswer(invocation -> {
            // 在真实 rewrite 事务内写入哨兵，再模拟首查异常；审计必须在该写入回滚后仍可见。
            jdbc.update("update journal set content=? where id=?", "应回滚的正文", id);
            throw original;
        }).when(journalRepository).find(id);
        try {
            RuntimeException propagated = assertThrows(RuntimeException.class,
                    () -> journalWriter.rewrite(employee, id, "请求更新"));
            // @Repository 事务代理会包装仓储实现抛出的运行时异常；这里核对包装仍原样
            // 携带首查异常，避免把审计写入失败或其他新错误误当成原业务错误。
            assertSame(original, propagated.getCause());
            assertEquals(original.getMessage(), propagated.getMessage());
        } finally {
            doCallRealMethod().when(journalRepository).find(id);
        }

        assertEquals("原始正文", jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertEquals(1L, jdbc.queryForObject("select count(*) from business_audit_log "
                        + "where actor_user_id=? and action_code='JOURNAL_UPDATE' and target_id=?",
                Long.class, employee.id(), id));
        Map<String, Object> row = failureRow(AuditAction.JOURNAL_UPDATE, id);
        assertEquals("INTERNAL_ERROR", row.get("error_code"));
        assertEquals(Boolean.FALSE, row.get("success"));
        assertFalse(String.valueOf(row.get("error_reason")).contains("private database diagnosis"));
    }

    @Test void dailyExistingFailureUsesUpdateButMissingCreateKeepsNullTarget() {
        var employee = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        var newcomer = user(Role.EMPLOYEE);
        long existing = journalWriter.save(employee, employee.id(), dates.today(), "已有正文").id();

        var forbidden = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> journalWriter.save(peer, employee.id(), dates.today(), "无权"));
        assertEquals(403, forbidden.status());
        assertFalse(forbidden.getMessage().contains("已有正文"));
        Map<String, Object> updateRow = failureRow(AuditAction.JOURNAL_UPDATE, existing);
        assertEquals("FORBIDDEN", updateRow.get("error_code"));
        assertEquals(existing, ((Number) updateRow.get("target_id")).longValue());

        var invalid = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> journalWriter.save(employee, employee.id(), dates.today(), "   "));
        assertEquals(400, invalid.status());
        Map<String, Object> invalidRow = failureRow(AuditAction.JOURNAL_UPDATE, existing);
        assertEquals("VALIDATION_FAILED", invalidRow.get("error_code"));
        assertEquals(existing, ((Number) invalidRow.get("target_id")).longValue());

        assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> journalWriter.save(peer, newcomer.id(), dates.today(), "无权创建"));
        Map<String, Object> createRow = row(AuditAction.JOURNAL_CREATE);
        assertEquals("FORBIDDEN", createRow.get("error_code"));
        assertNull(createRow.get("target_id"));
    }

    @Test void failureAuditFailurePreservesOriginalHttpError() {
        var founder = user(Role.FOUNDER);
        doThrow(new IllegalStateException("failure audit down"))
                .when(failureWriter).write(any());
        try {
            RuntimeException failure = assertThrows(RuntimeException.class,
                    () -> tagService.create(founder, new TagWrite("", "#000000")));
            assertEquals(400, ((com.pandora.server.services.shared.BusinessException) failure).status());
        } finally {
            doCallRealMethod().when(failureWriter).write(any());
        }
    }

    @Test void oneRequestHasSingleTerminalAudit() {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);
        long successBefore = count(AuditAction.TASK_CREATE, true);
        long failureBefore = count(AuditAction.TASK_CREATE, false);
        doThrow(new IllegalStateException("assignee write down"))
                .when(taskUserServiceSpy).assignForNewTask(anyLong(), any());
        try {
            assertThrows(RuntimeException.class,
                    () -> taskService.create(admin.id(),
                            users.inDepartment(admin.id(), createRequest("单终态-" + UUID.randomUUID(), "详情", at(1), at(5),
                                    List.of(employee.id())))));
        } finally {
            doCallRealMethod().when(taskUserServiceSpy).assignForNewTask(anyLong(), any());
        }
        assertEquals(successBefore, count(AuditAction.TASK_CREATE, true));
        assertEquals(failureBefore + 1, count(AuditAction.TASK_CREATE, false));
        assertNull(row(AuditAction.TASK_CREATE).get("target_id"));
    }

    @Test void failureActionsUseStableCodesAcrossFamilies() {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);
        users.actAs(employee);

        assertThrows(RuntimeException.class,
                () -> userService.update(employee, admin.id(),
                        new UserDtos.UpdateRequest(null, null, null, null, null)));
        assertThrows(RuntimeException.class,
                () -> departmentService.createDepartment(new CreateDepartmentRequest("失败部门-" + UUID.randomUUID())));
        assertThrows(RuntimeException.class,
                () -> teamService.createTeam(new com.pandora.server.requests.CreateTeamRequest("失败团队-" + UUID.randomUUID(), 1)));
        assertThrows(RuntimeException.class,
                () -> goalService.create(employee, "失败目标"));
        assertThrows(RuntimeException.class,
                () -> tagService.create(employee, new TagWrite("失败标签", "#123456")));
        assertThrows(RuntimeException.class,
                () -> journalWriter.save(employee, admin.id(), dates.today(), "越权日志"));
        long journal = journalWriter.save(admin, admin.id(), dates.today(), "评论目标").id();
        assertThrows(RuntimeException.class,
                () -> commentService.create(employee,
                        new CommentWrite(TargetType.JOURNAL, journal, "越权评论")));
        assertThrows(RuntimeException.class,
                () -> taskService.create(employee.id(), users.inDepartment(employee.id(), createRequest(
                        "失败任务", "详情", at(1), at(5), List.of(Long.MAX_VALUE)))));

        for (AuditAction action : List.of(
                AuditAction.USER_UPDATE, AuditAction.DEPARTMENT_CREATE, AuditAction.TEAM_CREATE,
                AuditAction.GOAL_CREATE, AuditAction.TAG_CREATE, AuditAction.JOURNAL_CREATE,
                AuditAction.COMMENT_CREATE, AuditAction.TASK_CREATE)) {
            Map<String, Object> row = row(action);
            assertNotNull(row.get("error_code"), action + " 必须有稳定错误码");
            assertNotNull(row.get("before_json"), action + " 必须有可用的操作前快照");
            assertNull(row.get("after_json"), action + " 失败时没有操作后状态");
        }
        assertEquals("FORBIDDEN", row(AuditAction.USER_UPDATE).get("error_code"));
        assertEquals("FORBIDDEN", row(AuditAction.TAG_CREATE).get("error_code"));
        assertEquals("FORBIDDEN", row(AuditAction.GOAL_CREATE).get("error_code"));
        assertEquals("FORBIDDEN", row(AuditAction.COMMENT_CREATE).get("error_code"));
    }
}
