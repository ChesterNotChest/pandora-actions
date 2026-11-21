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

/** 收件修正入口的判定与历史状态保留契约；真实事务与触发链路由 Mysql/Sqlite 测试覆盖。 */
class NotificationCorrectionServiceTest {
    final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    final NotificationRepository events = mock(NotificationRepository.class);
    final TaskRepository tasks = mock(TaskRepository.class);
    final TaskUserRepository associations = mock(TaskUserRepository.class);
    final JournalRepository journals = mock(JournalRepository.class);
    final CommentRepository comments = mock(CommentRepository.class);
    final UserFactsPort facts = mock(UserFactsPort.class);
    final TaskPermission permission = mock(TaskPermission.class);
    final TargetAccess targetAccess = mock(TargetAccess.class);
    final Instant now = Instant.parse("2026-11-21T01:00:00Z");
    final NotificationDeliveryCorrectionService service = new NotificationDeliveryCorrectionService(
            inbox, events, tasks, associations, journals, comments, facts, permission, targetAccess);

    Task task() {
        Task task = Task.create("correction task", "body", 5L, now, now.plusSeconds(3600),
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

    Notification journalEvent(long journalId, long creator) {
        Notification event = new Notification(NotificationEventType.JOURNAL_COMMENT_CREATED,
                TargetType.JOURNAL.name(), journalId, "creator 2026-11-21 日志", 900L,
                8L, "commenter", now, 900L, "commenter：正文");
        ReflectionTestUtils.setField(event, "id", 202L);
        return event;
    }

    Notification assignedEvent(Task task) {
        Notification event = new Notification(NotificationEventType.TASK_ASSIGNED,
                TargetType.TASK.name(), task.getId(), task.getName(), task.getNotificationRevision(),
                5L, "creator", now, null, "creator将你加入了任务「" + task.getName() + "」");
        ReflectionTestUtils.setField(event, "id", 301L);
        return event;
    }

    NotificationUser relation(long notification, long user) {
        return new NotificationUser(notification, user, now);
    }

    List<Long> flipped() {
        ArgumentCaptor<Iterable<NotificationUser>> capture = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox, atLeastOnce()).saveAll(capture.capture());
        List<Long> users = new ArrayList<>();
        capture.getAllValues().forEach(saved -> saved.forEach(r -> users.add(r.getUserId())));
        return users;
    }

    void active(long id, Role role) {
        when(facts.findFresh(id)).thenReturn(Optional.of(new UserFact(id, role)));
    }

    @Test void refreshMarksInactiveWhenOwnerDeparted() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        NotificationUser r = relation(101, 2);
        when(inbox.findByUserId(2)).thenReturn(List.of(r));
        when(events.findById(101L)).thenReturn(Optional.of(n));
        when(facts.findFresh(2)).thenReturn(Optional.empty());

        service.refreshForUser(2);

        assertEquals(List.of(2L), flipped());
        assertFalse(r.isDeliveryActive());
        assertNull(r.getReadAt());
        assertNull(r.getDeletedAt());
    }

    @Test void refreshRestoresActiveWhenRightsReturn() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_APPROVED);
        NotificationUser r = relation(101, 6);
        r.setDeliveryActive(false);
        when(inbox.findByUserId(6)).thenReturn(List.of(r));
        when(events.findById(101L)).thenReturn(Optional.of(n));
        active(6, Role.TEAM_LEAD);
        when(targetAccess.canView(new UserFact(6, Role.TEAM_LEAD), TargetType.TASK, 71)).thenReturn(true);
        when(tasks.findByIdAndDisabledFalse(71L)).thenReturn(Optional.of(t));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of(TaskUser.create(71, 6)));

        service.refreshForUser(6);

        assertTrue(r.isDeliveryActive());
        assertNull(r.getReadAt());
    }

    @Test void refreshExcludesLostCandidates() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_APPROVED);
        NotificationUser r = relation(101, 6);
        when(inbox.findByUserId(6)).thenReturn(List.of(r));
        when(events.findById(101L)).thenReturn(Optional.of(n));
        active(6, Role.TEAM_LEAD);
        when(targetAccess.canView(new UserFact(6, Role.TEAM_LEAD), TargetType.TASK, 71)).thenReturn(true);
        when(tasks.findByIdAndDisabledFalse(71L)).thenReturn(Optional.of(t));
        // 用户 6 已不在创建者或有效关联人中（关联被置失效）。
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of(TaskUser.create(71, 7)));

        service.refreshForUser(6);

        assertEquals(List.of(6L), flipped());
        assertFalse(r.isDeliveryActive());
    }

    @Test void requestRefreshRequiresReviewRight() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        NotificationUser r = relation(101, 2);
        when(inbox.findByUserId(2)).thenReturn(List.of(r));
        when(events.findById(101L)).thenReturn(Optional.of(n));
        active(2, Role.TEAM_LEAD);
        when(targetAccess.canView(new UserFact(2, Role.TEAM_LEAD), TargetType.TASK, 71)).thenReturn(true);
        when(tasks.findByIdAndDisabledFalse(71L)).thenReturn(Optional.of(t));
        when(permission.canReview(2, 5L)).thenReturn(false);

        service.refreshForUser(2);

        assertEquals(List.of(2L), flipped());
        assertFalse(r.isDeliveryActive());

        when(permission.canReview(2, 5L)).thenReturn(true);
        service.refreshForUser(2);
        assertTrue(r.isDeliveryActive());
        assertEquals(List.of(2L, 2L), flipped());
    }

    @Test void refreshMarksJournalTargetUnavailableInactive() {
        Notification n = journalEvent(31, 5);
        NotificationUser r = relation(202, 6);
        when(inbox.findByUserId(6)).thenReturn(List.of(r));
        when(events.findById(202L)).thenReturn(Optional.of(n));
        active(6, Role.TEAM_LEAD);
        when(targetAccess.canView(new UserFact(6, Role.TEAM_LEAD), TargetType.JOURNAL, 31)).thenReturn(false);

        service.refreshForUser(6);

        assertEquals(List.of(6L), flipped());
        assertFalse(r.isDeliveryActive());
    }

    @Test void journalCommentRefreshUsesCreatorAndParticipants() {
        Notification n = journalEvent(31, 5);
        NotificationUser member = relation(202, 6);
        NotificationUser participant = relation(202, 8);
        when(inbox.findByUserId(6)).thenReturn(List.of(member));
        when(inbox.findByUserId(8)).thenReturn(List.of(participant));
        when(events.findById(202L)).thenReturn(Optional.of(n));
        active(6, Role.TEAM_LEAD);
        active(8, Role.EMPLOYEE);
        when(targetAccess.canView(new UserFact(6, Role.TEAM_LEAD), TargetType.JOURNAL, 31)).thenReturn(true);
        when(targetAccess.canView(new UserFact(8, Role.EMPLOYEE), TargetType.JOURNAL, 31)).thenReturn(true);
        when(journals.find(31L)).thenReturn(Optional.of(new Journal("正文", 5L, LocalDate.of(2026, 11, 21))));
        when(comments.participantIds(TargetType.JOURNAL, 31)).thenReturn(Set.of(8L));

        service.refreshForUser(6);
        service.refreshForUser(8);

        assertFalse(member.isDeliveryActive(), "非创建者且非历史评论作者不收日志评论");
        assertTrue(participant.isDeliveryActive(), "历史评论作者且可查看者保留收件");
    }

    @Test void assignedEventKeepsHistoricalCandidateIdentity() {
        Task t = task();
        Notification n = assignedEvent(t);
        NotificationUser r = relation(301, 6);
        when(inbox.findByUserId(6)).thenReturn(List.of(r));
        when(events.findById(301L)).thenReturn(Optional.of(n));
        active(6, Role.EMPLOYEE);
        when(targetAccess.canView(new UserFact(6, Role.EMPLOYEE), TargetType.TASK, 71)).thenReturn(true);
        when(tasks.findByIdAndDisabledFalse(71L)).thenReturn(Optional.of(t));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of());

        service.refreshForUser(6);

        assertTrue(r.isDeliveryActive(), "新增关联的历史候选身份不因后续关联变化撤销");
        verify(inbox, never()).saveAll(any());
    }

    @Test void deletedRelationIsNeverTouched() {
        NotificationUser deleted = relation(101, 2);
        ReflectionTestUtils.setField(deleted, "deletedAt", now);
        when(inbox.findByUserId(2)).thenReturn(List.of(deleted));

        service.refreshForUser(2);

        assertTrue(deleted.isDeliveryActive());
        verify(inbox, never()).saveAll(any());
        verifyNoInteractions(events);
    }

    @Test void refreshIsIdempotentAndPreservesHistory() {
        Task t = task();
        Notification n = event(t, NotificationEventType.TASK_REVIEW_REQUESTED);
        NotificationUser r = relation(101, 2);
        r.setDeliveryActive(false);
        when(inbox.findByUserId(2)).thenReturn(List.of(r));
        when(events.findById(101L)).thenReturn(Optional.of(n));
        when(facts.findFresh(2)).thenReturn(Optional.empty());

        service.refreshForUser(2);
        service.refreshForUser(2);

        // 第一次翻转写库，第二次值不变不再写。
        assertEquals(List.of(2L), flipped());
        assertFalse(r.isDeliveryActive());
    }

    @Test void invalidUserIdAndEmptyBatchAreRejectedOrNoop() {
        assertThrows(IllegalArgumentException.class, () -> service.refreshForUser(0));
        service.refreshForUsers(List.of());
        service.refreshForUsers(null);
        verifyNoInteractions(inbox, events);
    }
}
