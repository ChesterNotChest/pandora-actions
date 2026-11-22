package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.CommentRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.NotificationRepository;
import com.pandora.server.repositories.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.NotificationDeliveryCorrectionService;
import com.pandora.server.services.NotificationDeliveryRules;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.atLeastOnce;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/** 修正编排统一入口的补齐、幂等、不复活删除与跳过边界契约。 */
class NotificationCorrectionServiceTest {

    private final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    private final NotificationRepository events = mock(NotificationRepository.class);
    private final TaskRepository tasks = mock(TaskRepository.class);
    private final TaskUserRepository taskUsers = mock(TaskUserRepository.class);
    private final JournalRepository journals = mock(JournalRepository.class);
    private final CommentRepository comments = mock(CommentRepository.class);
    private final UserFactsPort facts = mock(UserFactsPort.class);
    private final Instant now = Instant.parse("2026-11-21T01:00:00Z");
    private final Instant earlier = Instant.parse("2026-11-20T01:00:00Z");
    private final BusinessTime clock = mock(BusinessTime.class);
    private final NotificationDeliveryRules rules = mock(NotificationDeliveryRules.class);
    private final NotificationDeliveryCorrectionService service =
            new NotificationDeliveryCorrectionService(inbox, events, tasks, taskUsers, journals,
                    comments, facts, clock, rules);

    private Notification event(long id) {
        Notification notification = mock(Notification.class);
        when(notification.getId()).thenReturn(id);
        return notification;
    }

    private void stubNoRelatedTargets(long user) {
        when(tasks.findActiveIdsByCreatorId(user)).thenReturn(List.of());
        when(taskUsers.findByUserIdAndDisabledFalseOrderByIdAsc(user)).thenReturn(List.of());
        when(comments.targetIdsByAuthor(TargetType.TASK, user)).thenReturn(List.of());
        when(comments.targetIdsByAuthor(TargetType.JOURNAL, user)).thenReturn(List.of());
        when(journals.activeIdsByCreator(user)).thenReturn(List.of());
    }

    @Test void backfillsOpenRequestForNewlyEligibleRecipient() {
        Notification request = event(201L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.deliverable(2L, request)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(201L, 2L)).thenReturn(Optional.empty());
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        when(clock.now()).thenReturn(now);
        stubNoRelatedTargets(2L);

        service.refreshForUsers(List.of(2L, 2L));

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<NotificationUser>> saved = ArgumentCaptor.forClass(List.class);
        verify(inbox).saveAll(saved.capture());
        NotificationUser row = saved.getValue().get(0);
        assertEquals(201L, row.getNotificationId());
        assertEquals(2L, row.getUserId());
        assertEquals(now, ReflectionTestUtils.getField(row, "deliveredAt"));
        assertNull(row.getReadAt());
        assertNull(row.getDeletedAt());
    }

    @Test void secondRefreshWritesNothingForExistingRelation() {
        Notification request = event(201L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.deliverable(2L, request)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(201L, 2L))
                .thenReturn(Optional.of(new NotificationUser(201L, 2L, earlier)));
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        stubNoRelatedTargets(2L);

        service.refreshForUser(2L);

        verify(inbox, never()).saveAll(any());
    }

    @Test void personallyDeletedRelationIsNotRevived() {
        Notification request = event(201L);
        NotificationUser deleted = new NotificationUser(201L, 2L, earlier);
        ReflectionTestUtils.setField(deleted, "deletedAt", now);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.deliverable(2L, request)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(201L, 2L)).thenReturn(Optional.of(deleted));
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        stubNoRelatedTargets(2L);

        service.refreshForUser(2L);

        verify(inbox, never()).saveAll(any());
    }

    @Test void departedUserIsSkippedEntirely() {
        when(facts.findFresh(2L)).thenReturn(Optional.empty());

        service.refreshForUser(2L);

        verifyNoInteractions(events, inbox, tasks, taskUsers, comments, journals);
    }

    @Test void relatedTargetHistoryIsBackfilledForNewAssociate() {
        Notification result = event(202L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of());
        TaskUser associate = TaskUser.create(71L, 2L);
        when(taskUsers.findByUserIdAndDisabledFalseOrderByIdAsc(2L)).thenReturn(List.of(associate));
        when(events.findByTarget("TASK", 71L)).thenReturn(List.of(result));
        when(rules.deliverable(2L, result)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(202L, 2L)).thenReturn(Optional.empty());
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        when(clock.now()).thenReturn(now);
        when(comments.targetIdsByAuthor(TargetType.TASK, 2L)).thenReturn(List.of());
        when(comments.targetIdsByAuthor(TargetType.JOURNAL, 2L)).thenReturn(List.of());
        when(journals.activeIdsByCreator(2L)).thenReturn(List.of());

        service.refreshForUser(2L);

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<NotificationUser>> saved = ArgumentCaptor.forClass(List.class);
        verify(inbox).saveAll(saved.capture());
        assertEquals(202L, saved.getValue().get(0).getNotificationId());
    }

    @Test void timePointEventsAreNeverBackfilled() {
        Notification assigned = event(206L);
        when(assigned.getEventType()).thenReturn(NotificationEventType.TASK_ASSIGNED);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of());
        TaskUser associate = TaskUser.create(71L, 2L);
        when(taskUsers.findByUserIdAndDisabledFalseOrderByIdAsc(2L)).thenReturn(List.of(associate));
        when(events.findByTarget("TASK", 71L)).thenReturn(List.of(assigned));
        // 即便资格派生成立，时点型历史事件也不补投：只保留既有关系。
        when(rules.deliverable(2L, assigned)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(206L, 2L)).thenReturn(Optional.empty());
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        // 只保留任务 71 的关联定位；其余目标侧定位为空，确保历史事件确实被扫描后跳过。
        when(tasks.findActiveIdsByCreatorId(2L)).thenReturn(List.of());
        when(comments.targetIdsByAuthor(TargetType.TASK, 2L)).thenReturn(List.of());
        when(comments.targetIdsByAuthor(TargetType.JOURNAL, 2L)).thenReturn(List.of());
        when(journals.activeIdsByCreator(2L)).thenReturn(List.of());

        service.refreshForUser(2L);

        // 事件确被扫描（可触达跳过分支），且因时点型合同未补投任何关系。
        verify(events, atLeastOnce()).findByTarget("TASK", 71L);
        verify(inbox, never()).saveAll(any());
    }

    @Test void ineligibleRecipientsGetNoRelation() {
        Notification notCandidate = event(203L);
        Notification noViewRight = event(204L);
        when(events.findOpenByEventTypes(anyCollection()))
                .thenReturn(List.of(notCandidate, noViewRight));
        when(rules.deliverable(2L, notCandidate)).thenReturn(false);
        when(rules.deliverable(2L, noViewRight)).thenReturn(false);
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        stubNoRelatedTargets(2L);

        service.refreshForUser(2L);

        verify(inbox, never()).saveAll(any());
        verify(inbox, never()).findByNotificationIdAndUserId(anyLong(), anyLong());
    }

    @Test void invalidUserIdentifierIsRejected() {
        assertThrows(IllegalArgumentException.class, () -> service.refreshForUser(0L));
        assertThrows(IllegalArgumentException.class, () -> service.refreshForUser(-1L));
        service.refreshForUsers(List.of());
        service.refreshForUsers(null);
        verifyNoInteractions(events, inbox, tasks, taskUsers, comments, journals);
    }
}
