package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import java.time.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** Recipient, redaction and round contracts. Transaction/locking belongs to NotificationMysqlTest. */
class TaskNotificationServiceTest {
    final NotificationRepository events = mock(NotificationRepository.class);
    final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    final TaskRepository tasks = mock(TaskRepository.class);
    final TaskUserRepository associations = mock(TaskUserRepository.class);
    final UserRepository users = mock(UserRepository.class);
    final UserFactsPort facts = mock(UserFactsPort.class);
    final TaskPermission permission = mock(TaskPermission.class);
    final TargetAccess targetAccess = mock(TargetAccess.class);
    final Instant now = Instant.parse("2026-11-03T01:00:00Z");
    final TaskNotificationService service = new TaskNotificationService(events, inbox, tasks,
            associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            mock(JournalRepository.class),targetAccess,mock(CommentRepository.class));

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
        when(facts.idsWithRoles(any())).thenReturn(Set.of(1L, 2L, 3L, 4L));
        active(1); active(2); active(3);
        // Candidate enumeration must not hard-code which roles may ever review.
        when(permission.canReview(eq(1L), any(Task.class))).thenReturn(true);
        when(permission.canReview(eq(2L), any(Task.class))).thenReturn(false);
        when(permission.canReview(eq(3L), any(Task.class))).thenReturn(false);
        when(permission.canReview(eq(4L), any(Task.class))).thenReturn(false);
        service.publishTaskEvent(t, NotificationEventType.TASK_REVIEW_REQUESTED, 5, null);
        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(capture.capture());
        List<Long> ids = new ArrayList<>();
        capture.getValue().forEach(r -> ids.add(r.getUserId()));
        assertEquals(List.of(1L), ids);
        verify(facts).idsWithRoles(EnumSet.allOf(Role.class));
    }
    @Test void replayDoesNotRecomputeOrBackfillRecipients() {
        Task t = task(); Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",71,1,n.getEventType()))
                .thenReturn(Optional.of(n));
        assertSame(n, service.publishTaskEvent(t,n.getEventType(),5,null));
        verifyNoInteractions(inbox, facts, permission);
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
    @Test void historicalRelationPersistsButAllTargetAndPeopleFieldsAreMasked() {
        Task t = task(); Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        n.resolve(NotificationResolution.APPROVED,1L,"sensitive handler",now,"approved");
        when(events.findById(101L)).thenReturn(Optional.of(n));
        when(inbox.findByNotificationIdAndUserId(101,2)).thenReturn(Optional.of(new NotificationUser(101,2,now)));
        when(tasks.findById(71L)).thenReturn(Optional.of(t));
        var d = service.detail(2,101);
        assertEquals("FORBIDDEN",d.targetAvailability());
        assertEquals("相关内容已无权查看",d.title());
        assertEquals("相关内容已无权查看",d.summary());
        assertNull(d.targetId()); assertNull(d.targetType()); assertNull(d.targetName());
        assertNull(d.processorName()); assertNull(d.processedBy()); assertNull(d.processedAt());
        assertNull(d.resolutionReason()); assertNull(d.requestNotificationId());
        assertNull(d.readAt()); assertFalse(d.canVisitTarget()); assertFalse(d.canProcess());
        assertEquals(NotificationResolution.APPROVED,d.resolutionState());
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
