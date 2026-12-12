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
import com.pandora.server.services.NotificationModule.NotificationOperations;

import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import java.time.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** Recipient, redaction and round contracts. Transaction/locking belongs to NotificationMysqlTest. */
public class TaskNotificationServiceTest {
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
    final NotificationDeliveryRules rules =
            new NotificationDeliveryRules(facts, permission, targetAccess, tasks, associations, journals, comments);
    final TaskNotificationService service = new TaskNotificationService(new NotificationOperations(events, inbox, tasks,
            associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            journals, targetAccess, comments, rules, journalAccess,
            new NotificationPushScheduler(message -> {})));

    Task task() {
        Task task = Task.create("private task", "body", 5L, 100, 5L, now, now.plusSeconds(3600),
                TaskStatus.PENDING_REVIEW, now);
        ReflectionTestUtils.setField(task, "id", 71L);
        task.nextNotificationRevision();
        return task;
    }
    Notification event(Task task, NotificationEventType type) {
        Notification event = new Notification(type, task, 5, "creator", now, null);
        ReflectionTestUtils.setField(event, "id", 101L);
        return event;
    }
    void active(long id) {
        when(facts.findFresh(id)).thenReturn(Optional.of(new UserFact(id, Role.TEAM_LEAD)));
    }
    void saveEvents() {
        when(events.save(any())).thenAnswer(invocation -> {
            Notification n = invocation.getArgument(0);
            ReflectionTestUtils.setField(n, "id", 101L);
            return n;
        });
    }
    @Test void requestRequiresActiveProcessingAndViewingRights() {
        Task t = task(); saveEvents();
        active(1); active(2); active(3);
        // 请求只投当前唯一审核人；不再枚举角色或按 creatorId 猜测审核资格。
        when(permission.currentReviewer(t)).thenReturn(Optional.of(1L));
        when(targetAccess.canView(new UserFact(1L,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);
        service.publishTaskEvent(t, NotificationEventType.TASK_REVIEW_REQUESTED, 5, null);
        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(capture.capture());
        List<Long> ids = new ArrayList<>();
        capture.getValue().forEach(r -> ids.add(r.getUserId()));
        assertEquals(List.of(1L), ids);
    }
    @Test void replayBackfillsNewlyEligibleRecipientsWithoutRewritingExistingRows() {
        Task t = task(); Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",71,1,n.getEventType()))
                .thenReturn(Optional.of(n));
        // 幂等重放：按当前规则为当前新合格者补齐缺失关系（insert-if-absent）；
        // 已有关系与读态、个人删除、处理结果不改写，不再合格者由请求时资格派生退出。
        active(1); active(2);
        when(permission.currentReviewer(t)).thenReturn(Optional.of(2L));
        when(targetAccess.canView(new UserFact(2L,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(101L, 2L)).thenReturn(Optional.empty());
        assertSame(n, service.publishTaskEvent(t,n.getEventType(),5,null));
        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(capture.capture());
        List<Long> ids = new ArrayList<>();
        capture.getValue().forEach(r -> ids.add(r.getUserId()));
        assertEquals(List.of(2L), ids);
    }

    @Test void replayOfAssignedEventDoesNotBackfillOrRebuildRelations() {
        Task t = task();
        Notification n = new Notification(NotificationEventType.TASK_ASSIGNED, "TASK", 71L, "task", 2L,
                5L, "creator", now, null, "summary");
        ReflectionTestUtils.setField(n, "id", 102L);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",71,2,n.getEventType()))
                .thenReturn(Optional.of(n));
        when(tasks.findById(71L)).thenReturn(Optional.of(t));
        service.assigned(71L,5L,List.of(7L));
        // 已存在的 ASSIGNED 重放只返回原事件，不按当前身份补建任何收件关系。
        verify(inbox, never()).saveAll(any());
        verify(events, never()).save(any());
    }

    @Test void resolvedRequestReplayDoesNotBackfillRelations() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        n.resolve(NotificationResolution.APPROVED, 1L, "审核人", now, "同意");
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",71,1,n.getEventType()))
                .thenReturn(Optional.of(n));
        service.publishTaskEvent(t, n.getEventType(), 5, null);
        // 只有仍开放的请求允许重放补齐；已处理请求不再补建关系。
        verify(inbox, never()).saveAll(any());
    }

    @Test void resultReplayDoesNotBackfillRelations() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_APPROVED);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",71,1,n.getEventType()))
                .thenReturn(Optional.of(n));
        service.publishTaskEvent(t, n.getEventType(), 5, null);
        verify(inbox, never()).saveAll(any());
    }
    @Test void resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates() {
        Task t = task(); saveEvents();
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of(
                TaskUser.create(71,5), TaskUser.create(71,6), TaskUser.create(71,7)));
        for (long id : new long[]{5,6,7}) active(id);
        when(targetAccess.canView(new UserFact(5,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);
        when(targetAccess.canView(new UserFact(6,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);
        service.publishTaskEvent(t, NotificationEventType.TASK_REVIEW_APPROVED,1,101L);
        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(capture.capture());
        List<Long> ids = new ArrayList<>();
        capture.getValue().forEach(r -> ids.add(r.getUserId()));
        assertEquals(List.of(5L,6L), ids);
    }
    @Test void historicalCreatorWithoutCurrentRelationIsNotResultRecipient() {
        Task t = task();
        ReflectionTestUtils.setField(t, "responsibleUserId", 9L);
        saveEvents();
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of(
                TaskUser.create(71, 6)));
        active(9); active(6); active(5);
        when(targetAccess.canView(new UserFact(5,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);
        when(targetAccess.canView(new UserFact(9,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);
        when(targetAccess.canView(new UserFact(6,Role.TEAM_LEAD),TargetType.TASK,71)).thenReturn(true);

        service.publishTaskEvent(t, NotificationEventType.TASK_REVIEW_APPROVED, 9, 101L);

        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(capture.capture());
        List<Long> ids = new ArrayList<>();
        capture.getValue().forEach(r -> ids.add(r.getUserId()));
        assertEquals(List.of(9L, 6L), ids);
        assertFalse(ids.contains(5L), "历史创建人不是结果收件人");
    }

    @Test void historicalRelationPersistsButIneligibleRecipientsAreDenied() {
        Task t = task(); Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        n.resolve(NotificationResolution.APPROVED,1L,"sensitive handler",now,"approved");
        when(events.findById(101L)).thenReturn(Optional.of(n));
        when(inbox.findByNotificationIdAndUserId(101,2)).thenReturn(Optional.of(new NotificationUser(101,2,now)));
        when(tasks.findById(71L)).thenReturn(Optional.of(t));
        // 收件关系仍在，但收件人不在职（事实缺失）：资格派生拒绝而非脱敏放行，读态不改写。
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.detail(2,101)).getCode());
        verify(inbox,never()).markRead(anyLong(),anyLong(),any());
    }
    @Test void targetRightsNeverReplaceRecipientRelationship() {
        Task t = task(); Notification n = event(t,NotificationEventType.TASK_REVIEW_REQUESTED);
        when(events.findById(101L)).thenReturn(Optional.of(n));
        assertEquals(ErrorCode.FORBIDDEN,assertThrows(ApiException.class,()->service.detail(1,101)).getCode());
        verifyNoInteractions(permission);
    }
    @Test void oldRoundCannotBecomeValidWhenTaskIsPendingAgain() {
        Task t = task(); t.setActiveRequestNotificationId(202L);
        assertEquals(ErrorCode.STATE_CONFLICT,assertThrows(ApiException.class,
                ()->service.requireCurrentRequest(t,101L)).getCode());
        verifyNoInteractions(events);
    }
}
