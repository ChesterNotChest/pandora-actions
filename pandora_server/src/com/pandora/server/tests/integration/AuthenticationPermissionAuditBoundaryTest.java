package com.pandora.server.tests.integration;
import com.pandora.server.tests.UserTest.InMemoryAuthSessionRepository;
import com.pandora.server.tests.UserTest.InMemoryUserRepository;
import com.pandora.server.tests.shared.MutableClock;




import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.AuditStatsResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import com.pandora.server.services.AdminAuditLogModule.AuditAppender;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AuditFailureService;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.EmployeeContractExpiryReminderService;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.AdminAuditLogModule.JpaAdminAuditRecorder;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;
import com.pandora.server.schema.PermissionCriterion;

/**
 * B1 认证/权限/审计的剩余输入分区：正常、边界与异常。
 *
 * <p>被测服务是真实实现；只有存储、身份事实和外部端口用受控替身。
 * 本类补的是既有大型领域测试未单独命名的边界，不替代那些测试。
 */
public class AuthenticationPermissionAuditBoundaryTest {

    private static final Clock FIXED_CLOCK =
            Clock.fixed(Instant.parse("2026-11-17T00:00:00Z"), ZoneOffset.UTC);
    private static final String SOURCE = "203.0.113.50";
    private static final String PASSWORD = "correct-horse";

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final InMemoryAuthSessionRepository sessionRepository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-11-17T00:00:00Z");

    private AuthService auth() {
        AuthSessionService sessions = new AuthSessionService(sessionRepository, clock, 3600);
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 10, 50, 900, 300, 600);
        return new AuthService(users, sessions, guard, new AuthMetrics(), clock,
                mock(EmployeeContractExpiryReminderService.class));
    }

    private User givenUser(String username) {
        return users.saveWithPassword(
                new User(username, username + "-姓名", Position.STAFF), PASSWORD);
    }

    @Test
    @DisplayName("logout 对非法/空头是幂等空操作，但每次调用都记录退出事件")
    void logoutMalformedHeaderIsIdempotentButCounted() {
        AuthMetrics metrics = new AuthMetrics();
        AuthSessionService sessions = new AuthSessionService(sessionRepository, clock, 3600);
        AuthService service = new AuthService(users, sessions,
                new LoginAttemptGuard(clock, 10, 50, 900, 300, 600), metrics, clock,
                mock(EmployeeContractExpiryReminderService.class));
        givenUser("logout-gap");
        var login = service.login("logout-gap", PASSWORD, SOURCE);
        String valid = "Bearer " + login.token();

        service.logout("Basic " + login.token());
        service.logout(null);
        service.logout("");

        assertEquals(3L, metrics.snapshot().get("LOGOUT"));
        assertTrue(sessions.resolve(valid).isPresent(),
                "非法头不应误撤销仍然有效的凭据");
        service.logout(valid);
        assertTrue(sessions.resolve(valid).isEmpty());
    }

    @Test
    @DisplayName("会话有效期必须为正：0 与负数都在构造时拒绝")
    void issueRejectsNonPositiveTtlBoundary() {
        assertThrows(IllegalArgumentException.class,
                () -> new AuthSessionService(sessionRepository, clock, 0));
        assertThrows(IllegalArgumentException.class,
                () -> new AuthSessionService(sessionRepository, clock, -1));
    }

    @Test
    @DisplayName("SHA-256 摘要固定向量：空串、abc 与末字符不同的边界")
    void digestMatchesKnownVectorsAndSeparatesLastCharacter() {
        assertEquals("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
                AuthSessionService.digest(""));
        assertEquals("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
                AuthSessionService.digest("abc"));
        String token = "a".repeat(43);
        String nearToken = "a".repeat(42) + "b";
        assertFalse(AuthSessionService.digest(token)
                .equals(AuthSessionService.digest(nearToken)));
        // 非空是调用方的显式前置；null 不能返回一个固定摘要。
        assertThrows(NullPointerException.class, () -> AuthSessionService.digest(null));
    }

    @Test
    @DisplayName("被防护拒绝的尝试继续计入失败：阈值 1 首次触发，到期恢复")
    void rejectedAttemptKeepsGuardClosedUntilExpiry() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 1, 10, 60, 10, 30);

        assertFalse(guard.recordFailure(null, " "), "空账号/空来源不产生计数");
        guard.recordRejected("alice", "source");
        assertTrue(guard.guardFor("alice", "source").isPresent());
        assertTrue(guard.guardFor("alice", "source").orElseThrow().toSeconds() > 0);

        clock.advance(Duration.ofSeconds(11));
        assertTrue(guard.guardFor("alice", "source").isEmpty());
    }

    @Test
    @DisplayName("权限配置：合法规则写入一次；非法规则与冲突分别拒绝且不误写")
    void configureNormalInvalidAndConflict() {
        RolePermissionRepository repository = mock(RolePermissionRepository.class);
        PermissionService permissions = new PermissionService(repository,
                mock(CurrentActorPort.class), mock(UserFactsPort.class));

        RolePermission stored = mock(RolePermission.class);
        when(stored.getPermissionEntityName()).thenReturn("mng:view:task");
        when(repository.findActive(Role.ADMIN, "view", "task"))
                .thenReturn(Optional.of(stored));
        permissions.configure(Role.ADMIN, "mng:view:task");
        verify(repository).insertIfAbsent("ADMIN", "mng:view:task", "view", "task");

        BusinessException invalid = assertThrows(BusinessException.class,
                () -> permissions.configure(Role.ADMIN, "MNG:view:task"));
        assertEquals("VALIDATION_FAILED", invalid.code());
        assertTrue(invalid.fields().containsKey("permissionEntityName"));
        verify(repository, never()).insertIfAbsent("ADMIN", "MNG:view:task", "view", "task");

        RolePermission different = mock(RolePermission.class);
        when(different.getPermissionEntityName()).thenReturn("stp:view:task");
        when(repository.findActive(Role.EMPLOYEE, "view", "task"))
                .thenReturn(Optional.of(different));
        BusinessException conflict = assertThrows(BusinessException.class,
                () -> permissions.configure(Role.EMPLOYEE, "mng:view:task"));
        assertEquals("STATE_CONFLICT", conflict.code());
    }

    @Test
    @DisplayName("权限评估的显式边界：空关联不越权，null 输入与越级审批拒绝")
    void evaluatorNullAndUnassociatedBoundaries() {
        UserFact employee = new UserFact(1L, Role.EMPLOYEE);
        UserFact lead = new UserFact(2L, Role.TEAM_LEAD);
        UserFact peer = new UserFact(3L, Role.EMPLOYEE);
        ResourceFacts emptyAssociated = new ResourceFacts(employee, List.of());

        assertFalse(PermissionEvaluator.allows(employee, PermissionCustom.STP,
                ResourceFacts.ownedBy(peer)));
        assertTrue(PermissionEvaluator.allows(employee, PermissionCustom.SLF,
                emptyAssociated));
        assertFalse(PermissionEvaluator.allows(employee, PermissionCustom.SLF,
                ResourceFacts.ownedBy(peer)));
        assertFalse(PermissionEvaluator.allows(employee, PermissionCustom.HIE,
                ResourceFacts.ownedBy(peer)));
        assertTrue(PermissionEvaluator.allows(lead, PermissionCustom.HIE,
                ResourceFacts.ownedBy(employee), (actor, target) -> true));
        assertThrows(NullPointerException.class,
                () -> PermissionEvaluator.allows(null, PermissionCustom.STP,
                        ResourceFacts.ownedBy(employee)));
        assertThrows(NullPointerException.class,
                () -> PermissionEvaluator.allows(lead, PermissionCustom.HIE,
                        ResourceFacts.ownedBy(employee), null));
        assertThrows(NullPointerException.class,
                () -> PermissionEvaluator.canEnterAdmin(null));
        assertThrows(NullPointerException.class,
                () -> PermissionEvaluator.strictlyHigher(null, Role.EMPLOYEE));
        assertFalse(PermissionEvaluator.canAudit(employee, peer,
                (actor, target) -> true));
    }

    /** 便于在测试里显式选择评估准则。 */
    private static final class PermissionCustom {
        private static final com.pandora.server.schema.PermissionCriterion STP =
                com.pandora.server.schema.PermissionCriterion.stp;
        private static final com.pandora.server.schema.PermissionCriterion SLF =
                com.pandora.server.schema.PermissionCriterion.slf;
        private static final com.pandora.server.schema.PermissionCriterion HIE =
                com.pandora.server.schema.PermissionCriterion.hie;
    }

    @Test
    @DisplayName("审计成功追加：快照脱敏后写入，动作/目标/关联严格校验")
    void appendSuccessNormalAndValidationFailure() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditActorFactsPort actors = mock(AuditActorFactsPort.class);
        when(actors.find(7L)).thenReturn(Optional.of(
                new AuditActorFactsPort.Snapshot(7L, "管理员", "管理员")));
        when(logs.save(any(BusinessAuditLog.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));
        AuditAppender appender = new AuditAppender(logs, actors,
                new BusinessTime(FIXED_CLOCK, ZoneId.of("+08:00")));

        BusinessAuditLog appended = appender.appendSuccess(7L, AuditAction.USER_UPDATE,
                AuditTargetType.USER, 9L, null, null,
                AuditSnapshot.of("realName", "旧姓名"),
                AuditSnapshot.of("realName", "新姓名"));

        assertTrue(appended.isSuccess());
        assertEquals(AuditAction.USER_UPDATE, appended.getAction());
        assertEquals("管理员", appended.getActorName());
        assertNotNull(appended.getBeforeJson());
        assertNotNull(appended.getAfterJson());

        assertThrows(IllegalArgumentException.class,
                () -> appender.appendSuccess(7L, AuditAction.DEPARTMENT_MEMBER_ADD,
                        AuditTargetType.DEPARTMENT, null, null, null,
                        AuditSnapshot.empty(), AuditSnapshot.empty()),
                "DEPARTMENT_MEMBER_ADD 成功路径必须带目标标识");
        assertThrows(IllegalArgumentException.class,
                () -> appender.appendSuccess(7L, AuditAction.TEAM_MEMBER_ADD,
                        AuditTargetType.TEAM, 9L, null, null,
                        AuditSnapshot.empty(), AuditSnapshot.empty()),
                "声明了关联类型的动作不能省略关联");
    }

    @Test
    @DisplayName("审计失败追加：没有后态，错误码与安全原因原样落库")
    void appendFailureNormalAndMissingErrorBoundary() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditActorFactsPort actors = mock(AuditActorFactsPort.class);
        when(actors.find(7L)).thenReturn(Optional.of(
                new AuditActorFactsPort.Snapshot(7L, "管理员", "管理员")));
        when(logs.save(any(BusinessAuditLog.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));
        AuditAppender appender = new AuditAppender(logs, actors,
                new BusinessTime(FIXED_CLOCK, ZoneId.of("+08:00")));
        AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.of("realName", "旧姓名"))
                .withError("FORBIDDEN", "无权限执行此操作");

        BusinessAuditLog appended = appender.appendFailure(event);

        assertFalse(appended.isSuccess());
        assertEquals("FORBIDDEN", appended.getErrorCode());
        assertEquals("无权限执行此操作", appended.getErrorReason());
        assertNull(appended.getAfterJson());

        AuditEvent unsafe = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.empty());
        assertThrows(IllegalArgumentException.class,
                () -> appender.appendFailure(unsafe),
                "失败审计不得在缺少安全错误码时落库");
    }

    @Test
    @DisplayName("失败审计独立事务入口：直接委托 appendFailure")
    void failureWriterDelegatesToAppender() {
        AuditAppender appender = mock(AuditAppender.class);
        BusinessAuditLog row = mock(BusinessAuditLog.class);
        AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.empty()).withError("FORBIDDEN", "无权限执行此操作");
        when(appender.appendFailure(event)).thenReturn(row);

        assertEquals(row, new AuditFailureService(appender).write(event));
        verify(appender).appendFailure(event);
    }

    @Test
    @DisplayName("JPA 审计记录器：成功委托 appender；未认证不伪造，未知异常收敛 INTERNAL_ERROR")
    void jpaRecorderSuccessAndFailureMapping() {
        TransactionSynchronizationManager.setActualTransactionActive(true);
        try {
            AuditAppender appender = mock(AuditAppender.class);
            AuditFailureService writer = mock(AuditFailureService.class);
            JpaAdminAuditRecorder recorder = new JpaAdminAuditRecorder(appender, writer);

            recorder.record(7L, AuditAction.USER_UPDATE, AuditTargetType.USER, 9L,
                    null, null, AuditSnapshot.empty(), AuditSnapshot.of("realName", "新"));
            verify(appender).appendSuccess(anyLong(), any(), any(), anyLong(), any(), any(),
                    any(AuditSnapshot.class), any(AuditSnapshot.class));

            TransactionSynchronizationManager.setActualTransactionActive(false);
            AuditEvent unauth = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                    AuditSnapshot.empty());
            recorder.failure(unauth, new BusinessException("UNAUTHENTICATED", 401, "未认证"));
            verify(writer, never()).write(any());

            AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                    AuditSnapshot.empty());
            recorder.failure(event, new IllegalStateException("database down"));
            verify(writer).write(any(AuditEvent.class));
        } finally {
            TransactionSynchronizationManager.setActualTransactionActive(false);
        }
    }

    @Test
    @DisplayName("JPA 审计记录器：TASK 目标有 id 写版本；无 id 只追加审计不写版本")
    void jpaRecorderTaskTargetVersionBoundary() {
        TransactionSynchronizationManager.setActualTransactionActive(true);
        try {
            AuditAppender appender = mock(AuditAppender.class);
            AuditFailureService writer = mock(AuditFailureService.class);
            TaskVersionRecorder versions = mock(TaskVersionRecorder.class);
            JpaAdminAuditRecorder recorder = new JpaAdminAuditRecorder(appender, writer);
            ReflectionTestUtils.setField(recorder, "versions", versions);
            AuditSnapshot before = AuditSnapshot.empty();
            AuditSnapshot after = AuditSnapshot.of("status", "IN_PROGRESS");

            recorder.record(7L, AuditAction.TASK_CREATE, AuditTargetType.TASK, 9L,
                    null, null, before, after);

            verify(appender).appendSuccess(7L, AuditAction.TASK_CREATE, AuditTargetType.TASK,
                    9L, null, null, before, after);
            verify(versions).record(7L, AuditAction.TASK_CREATE, 9L, null);

            clearInvocations(appender, versions);
            recorder.record(7L, AuditAction.TASK_CREATE, AuditTargetType.TASK, null,
                    null, null, before, after);

            verify(appender).appendSuccess(7L, AuditAction.TASK_CREATE, AuditTargetType.TASK,
                    null, null, null, before, after);
            verifyNoInteractions(versions);
        } finally {
            TransactionSynchronizationManager.setActualTransactionActive(false);
        }
    }

    @Test
    @DisplayName("JPA 审计记录器：成功追加异常直接冒泡，业务事务可随之回滚")
    void jpaRecorderSuccessExceptionPropagates() {
        TransactionSynchronizationManager.setActualTransactionActive(true);
        try {
            AuditAppender appender = mock(AuditAppender.class);
            AuditFailureService writer = mock(AuditFailureService.class);
            JpaAdminAuditRecorder recorder = new JpaAdminAuditRecorder(appender, writer);
            IllegalStateException down = new IllegalStateException("audit append down");
            doThrow(down).when(appender).appendSuccess(anyLong(), any(), any(), any(), any(),
                    any(), any(AuditSnapshot.class), any(AuditSnapshot.class));

            assertSame(down, assertThrows(IllegalStateException.class,
                    () -> recorder.record(7L, AuditAction.USER_UPDATE, AuditTargetType.USER,
                            9L, null, null, AuditSnapshot.empty(), AuditSnapshot.empty())));
            verifyNoInteractions(writer);
        } finally {
            TransactionSynchronizationManager.setActualTransactionActive(false);
        }
    }

    @Test
    @DisplayName("JPA 审计失败：同一事务只登记一次，提交不写，回滚后写一条")
    void jpaRecorderFailureTransactionCompletionBoundary() {
        AuditAppender appender = mock(AuditAppender.class);
        AuditFailureService writer = mock(AuditFailureService.class);
        JpaAdminAuditRecorder recorder = new JpaAdminAuditRecorder(appender, writer);
        AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.empty());

        TransactionSynchronizationManager.initSynchronization();
        try {
            recorder.failure(event, new IllegalStateException("business down"));
            recorder.failure(event, new IllegalStateException("business down"));

            verify(writer, never()).write(any());
            assertEquals(1, TransactionSynchronizationManager.getSynchronizations().size());
            TransactionSynchronizationManager.getSynchronizations()
                    .forEach(s -> s.afterCompletion(TransactionSynchronization.STATUS_COMMITTED));
            verify(writer, never()).write(any());
        } finally {
            TransactionSynchronizationManager.clear();
        }

        TransactionSynchronizationManager.initSynchronization();
        try {
            recorder.failure(event, new IllegalStateException("business down"));
            TransactionSynchronizationManager.getSynchronizations()
                    .forEach(s -> s.afterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK));

            verify(writer).write(any(AuditEvent.class));
        } finally {
            TransactionSynchronizationManager.clear();
        }
    }

    @Test
    @DisplayName("JPA 审计失败：null 事件或 null 原因不登记、不写审计")
    void jpaRecorderFailureNullInputBoundary() {
        AuditAppender appender = mock(AuditAppender.class);
        AuditFailureService writer = mock(AuditFailureService.class);
        JpaAdminAuditRecorder recorder = new JpaAdminAuditRecorder(appender, writer);
        AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.empty());

        assertDoesNotThrow(() -> recorder.failure(null, new IllegalStateException("down")));
        assertDoesNotThrow(() -> recorder.failure(event, null));

        verifyNoInteractions(writer);
    }

    @Test
    @DisplayName("审计列表：31 天边界可读，半区间/32 天/非法日期拒绝；权限先于参数校验")
    void auditPageRangeAndPermissionPrecedence() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService allowed = auditService(logs, true);
        when(logs.count(any(), any(), any(), any(), any(), any())).thenReturn(0L);

        var page = allowed.page(new UserFact(1L, Role.ADMIN),
                "2026-10-18", "2026-11-17", "  ", null, null, 0, 20);
        assertEquals(0L, page.total());
        assertEquals(0, page.items().size());
        verify(logs, times(1)).count(any(), any(), any(), any(), any(), any());
        clearInvocations(logs);

        for (String[] range : new String[][]{
                {"2026-10-18", null}, {null, "2026-11-17"},
                {"2026-10-17", "2026-11-17"}, {"2026-13-01", "2026-11-17"}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> allowed.page(new UserFact(1L, Role.ADMIN),
                            range[0], range[1], null, null, null, 0, 20));
            assertEquals("VALIDATION_FAILED", failure.code());
        }

        AuditLogService denied = auditService(logs, false);
        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> denied.page(new UserFact(1L, Role.EMPLOYEE),
                        "not-a-date", null, null, null, null, 0, 20));
        assertEquals("FORBIDDEN", forbidden.code());
        verify(logs, never()).count(any(), any(), any(), any(), any(), any());
    }

    @Test
    @DisplayName("审计统计：固定 364 天窗口，未来日期清零，总量按分日求和")
    void auditStatsFillsWindowAndSumsDays() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService service = auditService(logs, true);
        LocalDate today = LocalDate.of(2026, 11, 17);
        when(logs.countDailyByBusinessDate(any(), any(), any()))
                .thenReturn(List.<Object[]>of(new Object[]{today, 2L, 1L},
                        new Object[]{today.plusDays(1), 99L, 99L}));

        AuditStatsResponse stats = service.stats(new UserFact(1L, Role.ADMIN));

        assertEquals(LocalDate.of(2025, 11, 24), stats.windowStart());
        assertEquals(LocalDate.of(2026, 11, 22), stats.windowEnd());
        assertEquals(364, stats.days().size());
        assertEquals(3L, stats.total());
        assertEquals(2L, stats.succeeded());
        assertEquals(1L, stats.failed());
        var todayRow = stats.days().get(stats.days().size() - 6);
        assertEquals(today, todayRow.date());
        assertEquals(3L, todayRow.total());
        assertTrue(stats.days().stream().anyMatch(AuditStatsResponse.AuditDayStat::future));
        var futureRow = stats.days().stream()
                .filter(day -> day.date().equals(today.plusDays(1))).findFirst().orElseThrow();
        assertTrue(futureRow.future());
        assertEquals(0L, futureRow.success());
        assertEquals(0L, futureRow.failed());
        assertEquals(0L, futureRow.total());
    }

    @Test
    @DisplayName("审计列表：关键词/动作/结果/分页共用同一过滤集合")
    void auditPageUsesSameFilterSetForCountAndPage() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService service = auditService(logs, true);
        BusinessAuditLog row = auditRow();
        when(logs.count(any(), any(), any(), any(), any(), any())).thenReturn(5L);
        when(logs.page(any(), any(), any(), any(), any(), any(), anyInt(), anyInt()))
                .thenReturn(List.of(row));

        PageResult<AuditLogItem> page = service.page(new UserFact(1L, Role.ADMIN),
                "2026-11-10", "2026-11-17", " alice ", "TAG_CREATE", "TAG",
                true, 1, 2);

        assertEquals(5L, page.total());
        assertEquals(1, page.items().size());
        assertEquals(1, page.page());
        assertEquals(2, page.size());
        assertFalse(page.last());
        assertEquals(11L, page.items().get(0).id());
        Instant from = Instant.parse("2026-11-09T16:00:00Z");
        Instant to = Instant.parse("2026-11-17T16:00:00Z");
        verify(logs).count(from, to, "alice", AuditAction.TAG_CREATE,
                AuditTargetType.TAG, true);
        verify(logs).page(from, to, "alice", AuditAction.TAG_CREATE,
                AuditTargetType.TAG, true, 2, 2);
    }

    @Test
    @DisplayName("审计列表：成功与失败结果筛选各自返回对应记录")
    void auditPageSeparatesSucceededAndFailedRows() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService service = auditService(logs, true);
        BusinessAuditLog succeeded = auditRow();
        BusinessAuditLog failed = auditRow();
        when(failed.isSuccess()).thenReturn(false);
        when(logs.count(any(), any(), any(), any(), any(), any())).thenReturn(1L);
        when(logs.page(any(), any(), any(), any(), any(), any(), anyInt(), anyInt()))
                .thenReturn(List.of(succeeded), List.of(failed));

        PageResult<AuditLogItem> successPage = service.page(new UserFact(1L, Role.ADMIN),
                null, null, null, null, null, true, 0, 20);
        PageResult<AuditLogItem> failurePage = service.page(new UserFact(1L, Role.ADMIN),
                null, null, null, null, null, false, 0, 20);

        assertTrue(successPage.items().get(0).success());
        assertFalse(failurePage.items().get(0).success());
        verify(logs).count(any(), any(), any(), any(), any(), eq(true));
        verify(logs).page(any(), any(), any(), any(), any(), eq(true), eq(0), eq(20));
        verify(logs).count(any(), any(), any(), any(), any(), eq(false));
        verify(logs).page(any(), any(), any(), any(), any(), eq(false), eq(0), eq(20));
    }

    @Test
    @DisplayName("审计列表：非管理员在读取任何记录前返回 FORBIDDEN")
    void auditPageRejectsNonAdminBeforeReadingRows() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService service = auditService(logs, false);

        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.page(new UserFact(1L, Role.EMPLOYEE),
                        "2026-11-10", "2026-11-17", "alice", "TAG_CREATE", "TAG",
                        true, 0, 20));

        assertEquals("FORBIDDEN", forbidden.code());
        verifyNoInteractions(logs);
    }

    @Test
    @DisplayName("审计统计：固定窗口不继承列表筛选与分页条件")
    void auditStatsIgnoreListFilters() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService service = auditService(logs, true);
        BusinessAuditLog row = auditRow();
        when(logs.count(any(), any(), any(), any(), any(), any())).thenReturn(1L);
        when(logs.page(any(), any(), any(), any(), any(), any(), anyInt(), anyInt()))
                .thenReturn(List.of(row));

        service.page(new UserFact(1L, Role.ADMIN), "2026-11-10", "2026-11-17",
                "alice", "TAG_CREATE", "TAG", true, 0, 1);
        clearInvocations(logs);
        LocalDate today = LocalDate.of(2026, 11, 17);
        when(logs.countDailyByBusinessDate(any(), any(), any()))
                .thenReturn(List.<Object[]>of(new Object[]{today, 2L, 1L}));

        AuditStatsResponse stats = service.stats(new UserFact(1L, Role.ADMIN));

        assertEquals(3L, stats.total());
        verify(logs, times(1)).countDailyByBusinessDate(any(), any(), any());
        verifyNoMoreInteractions(logs);
    }

    @Test
    @DisplayName("审计统计：聚合查询失败原样冒泡，不伪装成全零")
    void auditStatsPropagatesQueryFailure() {
        BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
        AuditLogService service = auditService(logs, true);
        when(logs.countDailyByBusinessDate(any(), any(), any()))
                .thenThrow(new IllegalStateException("audit stats unavailable"));

        IllegalStateException failure = assertThrows(IllegalStateException.class,
                () -> service.stats(new UserFact(1L, Role.ADMIN)));

        assertEquals("audit stats unavailable", failure.getMessage());
    }

    @Test
    @DisplayName("失败审计写入自身异常不覆盖原始业务错误")
    void failureAuditWriteErrorDoesNotOverwriteOriginalBusinessError() {
        AuditAppender appender = mock(AuditAppender.class);
        AuditFailureService writer = mock(AuditFailureService.class);
        doThrow(new IllegalStateException("audit storage down")).when(writer).write(any());
        JpaAdminAuditRecorder recorder = new JpaAdminAuditRecorder(appender, writer);
        AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.empty());

        assertDoesNotThrow(() -> recorder.failure(event,
                new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败")));
        verify(writer).write(any(AuditEvent.class));
    }

    @Test
    @DisplayName("失败审计独立事务入口把写入异常交回调用方，由调用方吞掉")
    void failureWriterPropagatesAppenderFailureToCaller() {
        AuditAppender appender = mock(AuditAppender.class);
        AuditFailureService writer = new AuditFailureService(appender);
        AuditEvent event = AuditEvent.failure(7L, AuditAction.USER_UPDATE, 9L,
                AuditSnapshot.empty()).withError("FORBIDDEN", "无权限执行此操作");
        IllegalStateException down = new IllegalStateException("append failed");
        when(appender.appendFailure(event)).thenThrow(down);

        assertSame(down, assertThrows(IllegalStateException.class, () -> writer.write(event)));
    }

    private static BusinessAuditLog auditRow() {
        BusinessAuditLog row = mock(BusinessAuditLog.class);
        when(row.getId()).thenReturn(11L);
        when(row.getOccurredAt()).thenReturn(Instant.parse("2026-11-17T01:02:03Z"));
        when(row.getActorUserId()).thenReturn(7L);
        when(row.getActorName()).thenReturn("alice");
        when(row.getActorPosition()).thenReturn("员工");
        when(row.getAction()).thenReturn(AuditAction.TAG_CREATE);
        when(row.getTargetType()).thenReturn(AuditTargetType.TAG);
        when(row.getTargetId()).thenReturn(9L);
        when(row.isSuccess()).thenReturn(true);
        when(row.getBeforeJson()).thenReturn("{}");
        when(row.getAfterJson()).thenReturn("{}");
        return row;
    }

    private AuditLogService auditService(BusinessAuditLogRepository logs, boolean allow) {
        RolePermissionRepository matrix = mock(RolePermissionRepository.class);
        RolePermission row = mock(RolePermission.class);
        when(row.getPermissionEntityName()).thenReturn("mng:view:audt");
        when(matrix.findActive(any(), any(), any())).thenReturn(
                allow ? Optional.of(row) : Optional.empty());
        UserFactsPort facts = mock(UserFactsPort.class);
        PermissionService permissions = new PermissionService(matrix,
                mock(CurrentActorPort.class), facts);
        BusinessDate dates = new BusinessDate(FIXED_CLOCK, "+08:00");
        BusinessTime times = new BusinessTime(FIXED_CLOCK, ZoneId.of("+08:00"));
        return new AuditLogService(logs, permissions, dates, times);
    }
}
