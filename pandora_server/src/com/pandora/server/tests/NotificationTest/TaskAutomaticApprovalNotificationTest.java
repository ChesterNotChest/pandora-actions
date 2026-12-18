package com.pandora.server.tests.NotificationTest;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.NotificationModule.NotificationPushScheduler;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;



import com.pandora.server.services.UserModule.UserFactsPort;
import org.springframework.data.domain.PageImpl;
import com.pandora.server.services.NotificationModule.NotificationOperations;

import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import java.time.*;
import java.util.*;
import java.util.concurrent.atomic.AtomicLong;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** Automatic approval shares the result envelope and unified messages with human approval. */
public class TaskAutomaticApprovalNotificationTest {
    @org.junit.jupiter.api.BeforeEach
    void enterPublicationTransactionContext() {
        org.springframework.transaction.support.TransactionSynchronizationManager.setActualTransactionActive(true);
    }

    @org.junit.jupiter.api.AfterEach
    void leavePublicationTransactionContext() {
        org.springframework.transaction.support.TransactionSynchronizationManager.setActualTransactionActive(false);
    }

    final NotificationRepository events = mock(NotificationRepository.class);
    final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    final TaskRepository tasks = mock(TaskRepository.class);
    final TaskUserRepository associations = mock(TaskUserRepository.class);
    final UserRepository users = mock(UserRepository.class);
    final UserFactsPort facts = mock(UserFactsPort.class);
    final TaskPermission permission = mock(TaskPermission.class);
    final TargetAccess targetAccess = mock(TargetAccess.class);
    final Instant now = Instant.parse("2026-11-03T01:00:00Z");
    final JournalRepository journals = mock(JournalRepository.class);
    final CommentRepository comments = mock(CommentRepository.class);
    final JournalAccess journalAccess = mock(JournalAccess.class);
    final NotificationDeliveryRules rules = new NotificationDeliveryRules(
            facts, permission, targetAccess, tasks, associations, journals, comments);
    final TaskNotificationService service = new TaskNotificationService(new NotificationOperations(events, inbox, tasks,
            associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            journals, targetAccess, comments, rules, journalAccess,
            new NotificationPushScheduler(message -> {})));

    Task task(long id, String name, long creator) {
        Task task = Task.create(name, "body", creator, 100, creator, now, now.plusSeconds(3600),
                TaskStatus.IN_PROGRESS, now);
        ReflectionTestUtils.setField(task, "id", id);
        return task;
    }
    void active(long id) {
        when(facts.findFresh(id)).thenReturn(Optional.of(new UserFact(id, Role.EMPLOYEE)));
    }
    void saveEvents() {
        AtomicLong ids = new AtomicLong(100);
        when(events.save(any())).thenAnswer(invocation -> {
            Notification n = invocation.getArgument(0);
            ReflectionTestUtils.setField(n, "id", ids.incrementAndGet());
            return n;
        });
    }
    Set<Long> recipients() {
        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(capture.capture());
        Set<Long> ids = new LinkedHashSet<>();
        capture.getValue().forEach(r -> ids.add(r.getUserId()));
        return ids;
    }

    @Test void automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing() {
        Task task = task(71, "自动通过任务", 5);
        when(tasks.findById(71L)).thenReturn(Optional.of(task));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of(
                TaskUser.create(71, 5), TaskUser.create(71, 6), TaskUser.create(71, 7)));
        for (long id : new long[]{5, 6, 7}) active(id);
        when(targetAccess.canView(new UserFact(5, Role.EMPLOYEE), TargetType.TASK, 71)).thenReturn(true);
        when(targetAccess.canView(new UserFact(6, Role.EMPLOYEE), TargetType.TASK, 71)).thenReturn(true);
        saveEvents();

        Notification event = service.approveImmediately(71, 9);

        assertEquals(NotificationEventType.TASK_REVIEW_APPROVED, event.getEventType());
        assertEquals(NotificationResolution.NOT_REQUIRED, event.getResolutionState());
        assertNull(event.getRequestNotificationId());
        assertNull(event.getProcessedBy());
        assertTrue(event.isAutomaticApproval());
        assertEquals(Notification.AUTOMATIC_APPROVAL_REASON, event.getResolutionReason());
        assertEquals(Set.of(5L, 6L), recipients());

        when(events.findById(event.getId())).thenReturn(Optional.of(event));
        when(inbox.findByNotificationIdAndUserId(event.getId(), 6)).thenReturn(
                Optional.of(new NotificationUser(event.getId(), 6, now)));
        var detail = service.detail(6, event.getId());
        assertEquals(NotificationResolution.NOT_REQUIRED, detail.resolutionState());
        assertFalse(detail.canProcess());
        assertEquals("AVAILABLE", detail.targetAvailability());
        assertNull(detail.requestNotificationId());
        assertNull(detail.processedBy());
        assertNull(detail.processorName());
        assertNull(detail.processedAt());
        assertEquals(Notification.AUTOMATIC_APPROVAL_REASON, detail.resolutionReason());
    }

    @Test void approvalAndCloseBodiesUseWorkChangeMessages() {
        Task approvalTask = task(71, "甲任务", 5);
        when(tasks.findById(71L)).thenReturn(Optional.of(approvalTask));
        active(5);
        when(targetAccess.canView(new UserFact(5, Role.EMPLOYEE), TargetType.TASK, 71)).thenReturn(true);
        saveEvents();

        Notification approval = service.approveImmediately(71, 9);
        assertEquals("甲任务任务审核通过了，请留意工作变动。", approval.getBodySummary());

        Task closeTask = task(72, "乙任务", 5);
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(72L)).thenReturn(List.of());
        when(targetAccess.canView(new UserFact(5, Role.EMPLOYEE), TargetType.TASK, 72)).thenReturn(true);
        Notification closed = service.publishTaskEvent(closeTask, NotificationEventType.TASK_CLOSED, 9, null);
        assertEquals("乙任务任务已完成，请留意工作动向。", closed.getBodySummary());
    }

    @Test void historicalResultBodiesUseUnifiedMessagesAndLosingViewRightDeniesReading() {
        Task task = task(71, "当前任务名", 5);
        when(tasks.findById(71L)).thenReturn(Optional.of(task));
        Notification approved = new Notification(NotificationEventType.TASK_REVIEW_APPROVED, TargetType.TASK.name(),
                71L, "历史审核任务", 7L, 5L, "old actor", now, null, "旧审核正文");
        Notification closed = new Notification(NotificationEventType.TASK_CLOSED, TargetType.TASK.name(),
                71L, "历史关闭任务", 8L, 5L, "old actor", now, null, "旧关闭正文");
        ReflectionTestUtils.setField(approved, "id", 101L);
        ReflectionTestUtils.setField(closed, "id", 102L);
        when(events.findById(101L)).thenReturn(Optional.of(approved));
        when(events.findById(102L)).thenReturn(Optional.of(closed));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L))
                .thenReturn(List.of(TaskUser.create(71, 6)));
        when(inbox.findByNotificationIdAndUserId(101L, 6L)).thenReturn(
                Optional.of(new NotificationUser(101L, 6, now)));
        when(inbox.findByNotificationIdAndUserId(102L, 6L)).thenReturn(
                Optional.of(new NotificationUser(102L, 6, now)));
        active(6);
        var visible = new java.util.concurrent.atomic.AtomicBoolean(true);
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(71L)))
                .thenAnswer(invocation -> visible.get());
        when(events.requestTargetIdsForUser(eq(6L), anyCollection())).thenReturn(List.of());
        when(permission.viewScope(6L)).thenReturn(TaskPermission.TaskViewScope.all(6L));
        when(journalAccess.scope(any())).thenReturn(new JournalRepository.Scope(6L, false, Set.of()));
        when(events.countInbox(any())).thenAnswer(invocation -> visible.get() ? 2L : 0L);
        when(events.pageInbox(any(), any(org.springframework.data.domain.Pageable.class)))
                .thenReturn(List.<Object[]>of(new Object[]{approved, null}, new Object[]{closed, null}));

        var visibleList = service.page(6, 0, 20);
        var visibleApproved = service.detail(6, 101L);
        var visibleClosed = service.detail(6, 102L);
        String approvedBody = "历史审核任务任务审核通过了，请留意工作变动。";
        String closedBody = "历史关闭任务任务已完成，请留意工作动向。";
        assertEquals(2, visibleList.total());
        assertEquals(approvedBody, visibleList.items().get(0).summary());
        assertEquals(closedBody, visibleList.items().get(1).summary());
        assertEquals(approvedBody, visibleApproved.summary());
        assertEquals(closedBody, visibleClosed.summary());
        assertEquals("AVAILABLE", visibleApproved.targetAvailability());
        assertEquals("AVAILABLE", visibleClosed.targetAvailability());

        // 失去查看权：资格派生剔除历史通知并拒绝详情，不再提供脱敏放行。
        visible.set(false);
        assertEquals(0, service.page(6, 0, 20).total());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.detail(6, 101L)).getCode());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.detail(6, 102L)).getCode());
    }
}
