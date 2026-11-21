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

class InformationalNotificationTest {
    final NotificationRepository events = mock(NotificationRepository.class);
    final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    final TaskRepository tasks = mock(TaskRepository.class);
    final TaskUserRepository associations = mock(TaskUserRepository.class);
    final UserRepository users = mock(UserRepository.class);
    final UserFactsPort facts = mock(UserFactsPort.class);
    final TaskPermission permission = mock(TaskPermission.class);
    final JournalRepository journals = mock(JournalRepository.class);
    final TargetAccess access = mock(TargetAccess.class);
    final CommentRepository comments = mock(CommentRepository.class);
    final Instant now = Instant.parse("2026-11-03T01:00:00Z");
    final TaskNotificationService service = new TaskNotificationService(events, inbox, tasks,
            associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            journals, access, comments);

    Task task() {
        Task t = Task.create("task", "body", 5L, now, now.plusSeconds(3600), TaskStatus.PENDING_REVIEW, now);
        ReflectionTestUtils.setField(t, "id", 71L);
        t.setActiveRequestNotificationId(88L);
        when(tasks.findByIdAndDisabledFalse(71L)).thenReturn(Optional.of(t));
        when(events.save(any())).thenAnswer(i -> {
            Notification n = i.getArgument(0);
            ReflectionTestUtils.setField(n, "id", 101L);
            return n;
        });
        return t;
    }
    void active(long id) {
        when(facts.findFresh(id)).thenReturn(Optional.of(new UserFact(id, Role.EMPLOYEE)));
    }
    Set<Long> recipients() {
        ArgumentCaptor<Iterable<NotificationUser>> c = ArgumentCaptor.forClass(Iterable.class);
        verify(inbox).saveAll(c.capture());
        Set<Long> ids = new HashSet<>();
        c.getValue().forEach(r -> ids.add(r.getUserId()));
        return ids;
    }
    Notification saved() {
        ArgumentCaptor<Notification> c = ArgumentCaptor.forClass(Notification.class);
        verify(events).save(c.capture());
        return c.getValue();
    }
    @Test void taskCommentDeduplicatesParticipantsAndFiltersActorInactiveAndInvisible() {
        Task t = task();
        when(comments.participantIds(TargetType.TASK, 71)).thenReturn(new LinkedHashSet<>(List.of(5L,6L,7L,8L,9L)));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L))
                .thenReturn(List.of(TaskUser.create(71,5), TaskUser.create(71,10)));
        for (long id : new long[]{5,6,7,8,10}) active(id);
        for (long id : new long[]{5,6,7,10}) when(access.canView(new UserFact(id,Role.EMPLOYEE),TargetType.TASK,71)).thenReturn(true);
        Comment c = new Comment("😀".repeat(170), TargetType.TASK,71,7,now);
        ReflectionTestUtils.setField(c,"id",201L);
        service.commentCreated(c);
        assertEquals(Set.of(5L,6L,10L),recipients());
        assertEquals(0,t.getNotificationRevision());
        assertEquals(88L,t.getActiveRequestNotificationId());
        Notification n = saved();
        assertEquals(201L,n.getCommentId());
        assertEquals(NotificationResolution.NOT_REQUIRED,n.getResolutionState());
        assertTrue(n.getBodySummary().endsWith("😀…"));
        assertEquals(160,n.getBodySummary().codePoints().filter(cp -> cp==0x1F600).count());
    }
    @Test void viewingRightAloneDoesNotCreateCommentDelivery() {
        Task t = task();
        when(comments.participantIds(TargetType.TASK, 71)).thenReturn(new LinkedHashSet<>(List.of(5L,6L)));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L))
                .thenReturn(List.of(TaskUser.create(71,5)));
        for (long id : new long[]{5,6,9}) active(id);
        for (long id : new long[]{5,6,9}) when(access.canView(new UserFact(id,Role.EMPLOYEE),TargetType.TASK,71)).thenReturn(true);
        Comment c = new Comment("comment",TargetType.TASK,71,7,now);
        ReflectionTestUtils.setField(c,"id",201L);
        service.commentCreated(c);
        // 用户 9 有目标查看权但既非创建者、非有效关联人也非历史评论作者：交集之外不投递。
        assertEquals(Set.of(5L,6L),recipients());
    }
    @Test void journalCommentUsesJournalPermissionsAndNeverTaskAssociations() {
        task();
        Journal j = new Journal("journal",5,LocalDate.of(2026,11,3));
        when(journals.find(72)).thenReturn(Optional.of(j));
        when(comments.participantIds(TargetType.JOURNAL,72)).thenReturn(new LinkedHashSet<>(List.of(6L,7L,8L)));
        for(long id : new long[]{5,6,7,8}) active(id);
        when(access.canView(any(),eq(TargetType.JOURNAL),eq(72L))).thenAnswer(i -> ((UserFact)i.getArgument(0)).id()!=8);
        Comment c = new Comment("comment",TargetType.JOURNAL,72,7,now);
        ReflectionTestUtils.setField(c,"id",202L);
        service.commentCreated(c);
        assertEquals(Set.of(5L,6L),recipients());
        assertEquals("JOURNAL",saved().getTargetType());
        verifyNoInteractions(associations,permission);
    }
    @Test void replayDoesNotRecomputeCommentRecipients() {
        Comment c = new Comment("comment",TargetType.TASK,71,7,now);
        ReflectionTestUtils.setField(c,"id",201L);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",71,201,NotificationEventType.TASK_COMMENT_CREATED))
                .thenReturn(Optional.of(mock(Notification.class)));
        service.commentCreated(c);
        verifyNoInteractions(comments,inbox,tasks,facts);
    }
    @Test void assignmentOnlyNotifiesAddedVisiblePeopleAndPreservesRequest() {
        Task t = task();
        for(long id : new long[]{5,6,7}) active(id);
        when(access.canView(new UserFact(6,Role.EMPLOYEE),TargetType.TASK,71)).thenReturn(true);
        service.assigned(71,5,List.of(5L,6L,6L,7L,8L));
        assertEquals(Set.of(6L),recipients());
        assertEquals(88L,t.getActiveRequestNotificationId());
        assertEquals(NotificationEventType.TASK_ASSIGNED,saved().getEventType());
    }
    @Test void historicalContentUpdateRemainsReadableWithoutProcessing() {
        task();
        Notification n = new Notification(NotificationEventType.TASK_CONTENT_UPDATED, TargetType.TASK.name(), 71L,
                "historical task", 7L, 7L, "editor", now, null, "old content update");
        ReflectionTestUtils.setField(n, "id", 101L);
        when(events.findById(101L)).thenReturn(Optional.of(n));
        when(inbox.findByNotificationIdAndUserId(101,6)).thenReturn(Optional.of(new NotificationUser(101,6,now)));
        active(6);
        when(access.canView(new UserFact(6,Role.EMPLOYEE),TargetType.TASK,71)).thenReturn(true);
        var detail = service.detail(6,101);
        assertEquals(NotificationEventType.TASK_CONTENT_UPDATED,detail.eventType());
        assertEquals("old content update",detail.summary());
        assertFalse(detail.canProcess());
        assertNull(detail.processedBy());
        assertNull(detail.processedAt());
        assertEquals(NotificationResolution.NOT_REQUIRED,detail.resolutionState());
    }
}
