package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.*;
import com.pandora.server.requests.NotificationDtos.EventCategory;
import com.pandora.server.requests.NotificationDtos.InboxFilter;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.dao.DataAccessResourceFailureException;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.*;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** 通知分页、详情、未读与读/删状态的核心输入分区。 */
class TaskNotificationInboxContractTest {

    private final NotificationRepository events = mock(NotificationRepository.class);
    private final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    private final TaskRepository tasks = mock(TaskRepository.class);
    private final TaskUserRepository associations = mock(TaskUserRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final UserFactsPort facts = mock(UserFactsPort.class);
    private final TaskPermission permission = mock(TaskPermission.class);
    private final TargetAccess targetAccess = mock(TargetAccess.class);
    private final JournalRepository journals = mock(JournalRepository.class);
    private final CommentRepository comments = mock(CommentRepository.class);
    private final Instant now = Instant.parse("2026-11-03T01:00:00Z");
    private final TaskNotificationService service = new TaskNotificationService(events, inbox, tasks,
            associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            journals, targetAccess, comments);

    private Task task(long id) {
        Task task = Task.create("任务" + id, "详情", 5L, 100, 5L, now, now.plusSeconds(3600),
                TaskStatus.PENDING_REVIEW, now);
        ReflectionTestUtils.setField(task, "id", id);
        task.nextNotificationRevision();
        return task;
    }

    private Notification event(long id, Task task, NotificationEventType type) {
        Notification notification = new Notification(type, task, 5, "创建者", now, null);
        ReflectionTestUtils.setField(notification, "id", id);
        return notification;
    }

    private NotificationUser relation(long notificationId, long userId, Instant readAt) {
        NotificationUser relation = new NotificationUser(notificationId, userId, now);
        if (readAt != null) ReflectionTestUtils.setField(relation, "readAt", readAt);
        return relation;
    }

    @Test void pageWithoutFilterDelegatesToRepositoryAndRendersSummary() {
        Task task = task(71L);
        Notification notification = event(101L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 2L);
        when(events.filteredInbox(eq(2L), eq(false), eq(false), anyCollection(),
                anyCollection(), eq(false), anyCollection(), anyCollection(), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(notification), PageRequest.of(0, 20), 1));

        var page = service.page(2L, 0, 20);

        assertEquals(1, page.total());
        assertEquals(101L, page.items().get(0).id());
        assertEquals("AVAILABLE", page.items().get(0).targetAvailability());
        assertTrue(page.last());
    }

    @Test void pagePendingShortCircuitsWithoutReviewersEvenIfEventsExist() {
        when(permission.viewScope(2L)).thenReturn(TaskPermission.TaskViewScope.none());

        var page = service.page(2L, 0, 20, InboxFilter.PENDING, EventCategory.REVIEW);

        assertEquals(0, page.total());
        assertTrue(page.items().isEmpty());
        verifyNoInteractions(events);
    }

    @Test void pagePendingUsesCurrentReviewerCandidateSet() {
        Task task = task(73L);
        Notification notification = event(103L, task, NotificationEventType.TASK_REVIEW_REQUESTED);
        stubVisible(task, notification, 2L);
        when(tasks.findReviewCandidates(List.of(
                TaskStatus.PENDING_REVIEW, TaskStatus.TO_BE_CLOSED))).thenReturn(List.of(task));
        when(permission.canReview(2L, task)).thenReturn(true);
        when(events.filteredInboxForReviewTaskIds(eq(2L), eq(false), anyCollection(),
                eq(List.of(73L)), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(notification), PageRequest.of(0, 20), 1));

        var result = service.page(2L, 0, 20, InboxFilter.PENDING, EventCategory.REVIEW);

        assertEquals(1, result.total());
        assertEquals(103L, result.items().get(0).id());
        verify(events).filteredInboxForReviewTaskIds(eq(2L), eq(false), anyCollection(),
                eq(List.of(73L)), any(Pageable.class));
    }

    @Test void pageRejectsInvalidPagingAndRendersUnreadFilter() {
        assertThrows(ApiException.class, () -> service.page(2L, -1, 20));
        assertThrows(ApiException.class, () -> service.page(2L, 0, 0));

        Task task = task(72L);
        Notification notification = event(102L, task, NotificationEventType.TASK_ASSIGNED);
        stubVisible(task, notification, 2L);
        when(events.filteredInbox(eq(2L), eq(true), eq(false), anyCollection(),
                anyCollection(), eq(false), anyCollection(), anyCollection(), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(notification), PageRequest.of(0, 20), 1));

        var page = service.page(2L, 0, 20, InboxFilter.UNREAD, EventCategory.UPDATE);
        assertEquals(1, page.total());
        assertEquals(NotificationEventType.TASK_ASSIGNED, page.items().get(0).eventType());
    }

    @Test void detailRendersVisibleTargetAndRejectsMissingOrUnrelatedRecipient() {
        Task task = task(73L);
        Notification notification = event(103L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 2L);

        var detail = service.detail(2L, 103L);
        assertEquals(103L, detail.id());
        assertEquals("AVAILABLE", detail.targetAvailability());
        assertTrue(detail.canVisitTarget());
        assertFalse(detail.canProcess());

        when(events.findById(999L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.detail(2L, 999L)).getCode());

        when(inbox.findByNotificationIdAndUserId(103L, 3L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.detail(3L, 103L)).getCode());
    }

    @Test void publishTaskEventRejectsViewingOnlyEventTypes() {
        Task task = task(77L);
        for (NotificationEventType type : List.of(NotificationEventType.TASK_COMMENT_CREATED,
                NotificationEventType.JOURNAL_COMMENT_CREATED, NotificationEventType.TASK_ASSIGNED,
                NotificationEventType.TASK_CONTENT_UPDATED)) {
            assertThrows(IllegalArgumentException.class,
                    () -> service.publishTaskEvent(task, type, 5L, null));
        }
        verifyNoInteractions(events, inbox);
    }

    @Test void approveImmediatelySupersedesActiveRequestBoundary() {
        Task task = task(78L);
        task.setActiveRequestNotificationId(200L);
        Notification open = new Notification(NotificationEventType.TASK_REVIEW_REQUESTED,
                task, 5L, "创建者", now, null);
        ReflectionTestUtils.setField(open, "id", 200L);
        when(tasks.findById(78L)).thenReturn(Optional.of(task));
        when(events.findById(200L)).thenReturn(Optional.of(open));
        when(tasks.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(events.save(any())).thenAnswer(invocation -> {
            Notification notification = invocation.getArgument(0);
            ReflectionTestUtils.setField(notification, "id", 201L);
            return notification;
        });
        when(facts.findFresh(5L)).thenReturn(Optional.of(new UserFact(5L, Role.EMPLOYEE)));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(78L)))
                .thenReturn(true);

        Notification result = service.approveImmediately(78L, 9L);

        assertEquals(NotificationResolution.SUPERSEDED, open.getResolutionState());
        assertEquals(NotificationEventType.TASK_REVIEW_APPROVED, result.getEventType());
        assertNull(task.getActiveRequestNotificationId());
    }

    @Test void requestPublishesCloseRequestAndRejectsMissingTask() {
        Task task = task(79L);
        when(tasks.findById(79L)).thenReturn(Optional.of(task));
        when(tasks.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(facts.idsWithRoles(any())).thenReturn(Set.of());
        when(events.save(any())).thenAnswer(invocation -> {
            Notification notification = invocation.getArgument(0);
            ReflectionTestUtils.setField(notification, "id", 202L);
            return notification;
        });

        service.request(79L, 9L, true);

        ArgumentCaptor<Notification> saved = ArgumentCaptor.forClass(Notification.class);
        verify(events).save(saved.capture());
        assertEquals(NotificationEventType.TASK_CLOSE_REQUESTED, saved.getValue().getEventType());
        assertEquals(202L, task.getActiveRequestNotificationId());

        when(tasks.findById(999L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.request(999L, 9L, false)).getCode());
    }

    @Test void assignedEmptyAddedIsNoOpAndMissingTaskRejected() {
        service.assigned(80L, 9L, List.of());
        verifyNoInteractions(tasks, events, inbox);

        when(tasks.findById(999L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.assigned(999L, 9L, List.of(5L))).getCode());
    }

    @Test void requireCurrentRequestNullIsNoOp() {
        Task task = task(81L);
        assertDoesNotThrow(() -> service.requireCurrentRequest(task, null));
        verifyNoInteractions(events);
    }

    @Test void commentCreatedRejectsMissingTaskOrJournalTarget() {
        when(comments.participantIds(any(), anyLong())).thenReturn(Set.of());
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                anyString(), anyLong(), anyLong(), any())).thenReturn(Optional.empty());
        when(tasks.findById(999L)).thenReturn(Optional.empty());
        when(journals.find(999L)).thenReturn(Optional.empty());

        Comment taskComment = new Comment("任务评论", TargetType.TASK, 999L, 5L, now);
        ReflectionTestUtils.setField(taskComment, "id", 500L);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.commentCreated(taskComment)).getCode());

        Comment journalComment = new Comment("日志评论", TargetType.JOURNAL, 999L, 5L, now);
        ReflectionTestUtils.setField(journalComment, "id", 501L);
        assertEquals("NOT_FOUND", assertThrows(BusinessException.class,
                () -> service.commentCreated(journalComment)).code());
    }

    @Test void unreadCountIncludesZeroBoundary() {
        when(inbox.countByUserIdAndReadAtIsNull(2L)).thenReturn(0L);
        assertEquals(0, service.unread(2L).unreadCount());
        when(inbox.countByUserIdAndReadAtIsNull(2L)).thenReturn(3L);
        assertEquals(3, service.unread(2L).unreadCount());
    }

    @Test void unreadRepositoryFailurePropagatesInsteadOfReturningZero() {
        DataAccessResourceFailureException failure =
                new DataAccessResourceFailureException("unread count database unavailable");
        when(inbox.countByUserIdAndReadAtIsNull(2L)).thenThrow(failure);

        DataAccessResourceFailureException thrown = assertThrows(
                DataAccessResourceFailureException.class, () -> service.unread(2L));
        assertSame(failure, thrown);
    }

    @Test void completeImmediatelyPublishesClosedResultWithoutRequest() {
        Task task = task(76L);
        when(tasks.findById(76L)).thenReturn(Optional.of(task));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(76L)).thenReturn(List.of());
        when(tasks.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(events.save(any())).thenAnswer(invocation -> {
            Notification notification = invocation.getArgument(0);
            ReflectionTestUtils.setField(notification, "id", 106L);
            return notification;
        });
        when(facts.findFresh(5L)).thenReturn(Optional.of(new UserFact(5L, Role.EMPLOYEE)));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(76L)))
                .thenReturn(true);

        Notification result = service.completeImmediately(76L, 9L);

        assertEquals(NotificationEventType.TASK_CLOSED, result.getEventType());
        assertTrue(result.isAutomaticApproval());
        assertNull(result.getRequestNotificationId());

        Task activeRequestTask = task(82L);
        activeRequestTask.setActiveRequestNotificationId(300L);
        Notification open = new Notification(NotificationEventType.TASK_CLOSE_REQUESTED,
                activeRequestTask, 5L, "创建者", now, null);
        ReflectionTestUtils.setField(open, "id", 300L);
        when(tasks.findById(82L)).thenReturn(Optional.of(activeRequestTask));
        when(events.findById(300L)).thenReturn(Optional.of(open));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(82L)))
                .thenReturn(true);
        Notification closed = service.completeImmediately(82L, 9L);
        assertEquals(NotificationResolution.SUPERSEDED, open.getResolutionState());
        assertEquals(NotificationEventType.TASK_CLOSED, closed.getEventType());
        assertNull(activeRequestTask.getActiveRequestNotificationId());

        when(tasks.findById(999L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.completeImmediately(999L, 9L)).getCode());
    }

    @Test void readReturnsExistingReadAtAndCurrentUnreadCount() {
        Task task = task(74L);
        Notification notification = event(104L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        when(events.existsById(104L)).thenReturn(true);
        NotificationUser relation = relation(104L, 2L, now);
        when(inbox.findByNotificationIdAndUserId(104L, 2L)).thenReturn(Optional.of(relation));
        when(inbox.countByUserIdAndReadAtIsNull(2L)).thenReturn(4L);

        var read = service.read(2L, 104L);

        assertEquals(now, read.readAt());
        assertEquals(4, read.unreadCount());
        verify(inbox).markRead(104L, 2L, now);
    }

    @Test void readRejectsMissingNotificationAndNonRecipientWithoutUpdate() {
        when(events.existsById(999L)).thenReturn(false);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.read(2L, 999L)).getCode());

        when(events.existsById(104L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(104L, 2L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.read(2L, 104L)).getCode());
        verify(inbox, never()).markRead(anyLong(), anyLong(), any());
    }

    @Test void markUnreadAndDeleteApplyOnlyToCurrentRecipient() {
        Task task = task(75L);
        Notification notification = event(105L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        when(events.existsById(105L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(105L, 2L))
                .thenReturn(Optional.of(relation(105L, 2L, now)));
        when(inbox.countByUserIdAndReadAtIsNull(2L)).thenReturn(2L);

        var unread = service.markUnread(2L, 105L);
        assertEquals(2, unread.unreadCount());
        service.markUnread(2L, 105L);
        verify(inbox, times(2)).markUnread(105L, 2L);

        var deleted = service.delete(2L, 105L);
        assertEquals(2, deleted.unreadCount());
        service.delete(2L, 105L);
        verify(inbox, times(2)).hide(105L, 2L, now);
    }

    @Test void deleteRejectsMissingNotificationAndNonRecipientWithoutHide() {
        when(events.existsById(999L)).thenReturn(false);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.delete(2L, 999L)).getCode());

        when(events.existsById(105L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(105L, 2L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.delete(2L, 105L)).getCode());
        verify(inbox, never()).hide(anyLong(), anyLong(), any());
    }

    @Test void markUnreadRejectsMissingNotificationAndNonRecipientWithoutUpdate() {
        when(events.existsById(999L)).thenReturn(false);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.markUnread(2L, 999L)).getCode());

        when(events.existsById(105L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(105L, 2L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.markUnread(2L, 105L)).getCode());
        verify(inbox, never()).markUnread(anyLong(), anyLong());
    }

    private void stubVisible(Task task, Notification notification, long user) {
        when(tasks.findById(task.getId())).thenReturn(Optional.of(task));
        when(events.findById(notification.getId())).thenReturn(Optional.of(notification));
        when(facts.findFresh(user)).thenReturn(Optional.of(new UserFact(user, Role.EMPLOYEE)));
        when(inbox.findByNotificationIdAndUserId(notification.getId(), user))
                .thenReturn(Optional.of(relation(notification.getId(), user, null)));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(task.getId())))
                .thenReturn(true);
    }
}
