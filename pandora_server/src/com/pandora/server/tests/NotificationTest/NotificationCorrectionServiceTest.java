package com.pandora.server.tests.NotificationTest;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;

import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationResolution;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.NotificationDeliveryCorrectionService;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Task;

/**
 * 修正编排统一入口的契约（C SPEC 收窄版）：只为开放审核/验收请求补建关系，
 * 结果、评论与历史关联事件不重建；补齐幂等、不复活个人删除、离职与归档跳过。
 */
public class NotificationCorrectionServiceTest {

    private final NotificationUserRepository inbox = mock(NotificationUserRepository.class);
    private final NotificationRepository events = mock(NotificationRepository.class);
    private final TaskRepository tasks = mock(TaskRepository.class);
    private final UserFactsPort facts = mock(UserFactsPort.class);
    private final Instant now = Instant.parse("2026-11-21T01:00:00Z");
    private final Instant earlier = Instant.parse("2026-11-20T01:00:00Z");
    private final BusinessTime clock = mock(BusinessTime.class);
    private final NotificationDeliveryRules rules = mock(NotificationDeliveryRules.class);
    private final NotificationDeliveryCorrectionService service =
            new NotificationDeliveryCorrectionService(inbox, events, tasks, facts, clock, rules);

    private Notification event(long id) {
        Notification notification = mock(Notification.class);
        when(notification.getId()).thenReturn(id);
        return notification;
    }

    @Test void backfillsOpenRequestForNewlyEligibleRecipient() {
        Notification request = event(201L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.deliverable(2L, request)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(201L, 2L)).thenReturn(Optional.empty());
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));
        when(clock.now()).thenReturn(now);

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

        service.refreshForUser(2L);

        verify(inbox, never()).saveAll(any());
    }

    @Test void departedUserIsSkippedEntirely() {
        when(facts.findFresh(2L)).thenReturn(Optional.empty());

        service.refreshForUser(2L);

        verifyNoInteractions(events, inbox, tasks);
    }

    @Test void resultAndHistoryEventsAreNeverRebuiltForUsers() {
        // 无开放请求时人事刷新不建立任何关系：结果、评论与历史关联事件不重建。
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of());
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));

        service.refreshForUser(2L);

        verify(inbox, never()).saveAll(any());
        verify(events, never()).findByTarget(any(), anyLong());
    }

    @Test void taskLevelRefreshRebuildsOnlyOpenRequestRelations() {
        // 任务级刷新：开放请求按当前合格候选补齐；结果/评论/关联事件不重建。
        Notification request = event(205L);
        when(request.getEventType()).thenReturn(NotificationEventType.TASK_REVIEW_REQUESTED);
        when(request.getResolutionState()).thenReturn(NotificationResolution.OPEN);
        Notification result = event(202L);
        when(result.getEventType()).thenReturn(NotificationEventType.TASK_REVIEW_APPROVED);
        Notification assigned = event(206L);
        when(assigned.getEventType()).thenReturn(NotificationEventType.TASK_ASSIGNED);
        when(tasks.findById(71L)).thenReturn(Optional.of(mock(com.pandora.server.schema.Task.class)));
        when(events.findByTarget("TASK", 71L)).thenReturn(List.of(request, result, assigned));
        when(rules.requestCandidateIds(request)).thenReturn(java.util.Set.of(2L, 3L));
        when(rules.deliverable(2L, request)).thenReturn(true);
        when(rules.deliverable(3L, request)).thenReturn(false);
        when(inbox.findByNotificationIdAndUserId(205L, 2L)).thenReturn(Optional.empty());
        when(clock.now()).thenReturn(now);

        service.refreshForTask(71L);

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<NotificationUser>> saved = ArgumentCaptor.forClass(List.class);
        verify(inbox).saveAll(saved.capture());
        // 只写入开放请求（205, 2）一行：结果与关联事件即使被扫描也不产生关系。
        assertEquals(1, saved.getValue().size());
        assertEquals(205L, saved.getValue().get(0).getNotificationId());
        assertEquals(2L, saved.getValue().get(0).getUserId());
    }

    @Test void processedRequestsAreNotRebuiltByTaskLevelRefresh() {
        // 任务级刷新只补开放请求；APPROVED/REJECTED/SUPERSEDED 的旧请求不得新增关系。
        Notification approved = event(207L);
        when(approved.getEventType()).thenReturn(NotificationEventType.TASK_REVIEW_REQUESTED);
        when(approved.getResolutionState()).thenReturn(NotificationResolution.APPROVED);
        Notification rejected = event(208L);
        when(rejected.getEventType()).thenReturn(NotificationEventType.TASK_CLOSE_REQUESTED);
        when(rejected.getResolutionState()).thenReturn(NotificationResolution.REJECTED);
        Notification superseded = event(209L);
        when(superseded.getEventType()).thenReturn(NotificationEventType.TASK_REVIEW_REQUESTED);
        when(superseded.getResolutionState()).thenReturn(NotificationResolution.SUPERSEDED);
        when(tasks.findById(71L)).thenReturn(Optional.of(mock(com.pandora.server.schema.Task.class)));
        when(events.findByTarget("TASK", 71L))
                .thenReturn(List.of(approved, rejected, superseded));

        service.refreshForTask(71L);

        verify(inbox, never()).saveAll(any());
        verify(inbox, never()).findByNotificationIdAndUserId(anyLong(), anyLong());
        verify(facts, never()).idsWithRoles(any());
    }

    @Test void archivedTaskIsSkippedByTaskLevelRefresh() {
        when(tasks.findById(71L)).thenReturn(Optional.empty());

        service.refreshForTask(71L);

        verifyNoInteractions(events, inbox);
    }

    @Test void ineligibleRecipientsGetNoRelation() {
        Notification notCandidate = event(203L);
        Notification noViewRight = event(204L);
        when(events.findOpenByEventTypes(anyCollection()))
                .thenReturn(List.of(notCandidate, noViewRight));
        when(rules.deliverable(2L, notCandidate)).thenReturn(false);
        when(rules.deliverable(2L, noViewRight)).thenReturn(false);
        when(facts.findFresh(2L)).thenReturn(Optional.of(new UserFact(2L, Role.EMPLOYEE)));

        service.refreshForUser(2L);

        verify(inbox, never()).saveAll(any());
        verify(inbox, never()).findByNotificationIdAndUserId(anyLong(), anyLong());
    }

    @Test void currentEligibleRefreshEnumeratesOnlyUniqueReviewerCandidate() {
        Notification request = event(210L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.currentRequestReviewer(request)).thenReturn(Optional.of(2L));
        when(rules.deliverable(2L, request)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(210L, 2L)).thenReturn(Optional.empty());
        when(clock.now()).thenReturn(now);

        service.refreshOpenRequestsForCurrentEligible();

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<NotificationUser>> saved = ArgumentCaptor.forClass(List.class);
        verify(inbox).saveAll(saved.capture());
        assertEquals(2L, saved.getValue().get(0).getUserId());
        // 大量无关人员不参与请求资格判断：不得退回全职位用户枚举。
        verify(facts, never()).idsWithRoles(any());
    }

    @Test void emptyAuthoritativeCandidateCreatesNoRelationResultOrRound() {
        Notification request = event(212L);
        when(request.getEventType()).thenReturn(NotificationEventType.TASK_REVIEW_REQUESTED);
        when(request.getResolutionState()).thenReturn(NotificationResolution.OPEN);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.currentRequestReviewer(request)).thenReturn(Optional.empty());

        service.refreshOpenRequestsForCurrentEligible();

        verify(inbox, never()).saveAll(any());
        verify(inbox, never()).findByNotificationIdAndUserId(anyLong(), anyLong());
        verify(events, never()).save(any());
        verify(request, never()).resolve(any(), any(), any(), any(), any());
    }

    @Test void globalRefreshChecksOnlyCurrentReviewerAndPreservesDeletedRows() {
        Notification request = event(301L);
        Notification second = event(302L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request, second));
        when(rules.currentRequestReviewer(request)).thenReturn(Optional.of(9L));
        when(rules.currentRequestReviewer(second)).thenReturn(Optional.of(10L));
        when(rules.deliverable(9L, request)).thenReturn(true);
        when(rules.deliverable(10L, second)).thenReturn(true);
        NotificationUser deleted = new NotificationUser(302L, 10L, earlier);
        ReflectionTestUtils.setField(deleted, "deletedAt", now);
        when(inbox.findByNotificationIdAndUserId(301L, 9L)).thenReturn(Optional.empty());
        when(inbox.findByNotificationIdAndUserId(302L, 10L)).thenReturn(Optional.of(deleted));
        when(clock.now()).thenReturn(now);
        service.refreshOpenRequestsForCurrentEligible();
        verify(rules).deliverable(9L, request);
        verify(rules).deliverable(10L, second);
        verify(facts, never()).idsWithRoles(any());
        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<NotificationUser>> saved = ArgumentCaptor.forClass(List.class);
        verify(inbox).saveAll(saved.capture());
        assertEquals(9L, saved.getValue().get(0).getUserId());
        assertEquals(301L, saved.getValue().get(0).getNotificationId());
    }

    @Test void globalRefreshSkipsMissingOrIneligibleReviewer() {
        Notification missing = event(303L);
        Notification blocked = event(304L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(missing, blocked));
        when(rules.currentRequestReviewer(missing)).thenReturn(Optional.empty());
        when(rules.currentRequestReviewer(blocked)).thenReturn(Optional.of(11L));
        when(rules.deliverable(11L, blocked)).thenReturn(false);
        service.refreshOpenRequestsForCurrentEligible();
        verify(inbox, never()).saveAll(any());
        verify(inbox, never()).findByNotificationIdAndUserId(anyLong(), anyLong());
    }

    @Test void globalRefreshPropagatesEligibilityFailure() {
        Notification request = event(305L);
        when(events.findOpenByEventTypes(anyCollection())).thenReturn(List.of(request));
        when(rules.currentRequestReviewer(request)).thenReturn(Optional.of(9L));
        when(rules.deliverable(9L, request)).thenThrow(new IllegalStateException("eligibility failed"));
        assertThrows(IllegalStateException.class, service::refreshOpenRequestsForCurrentEligible);
        verify(inbox, never()).saveAll(any());
    }

    @Test void customerLiaisonNotInTaskRequestRefreshScope() throws Exception {
        java.lang.reflect.Field field = NotificationDeliveryCorrectionService.class
                .getDeclaredField("REQUEST_TYPES");
        field.setAccessible(true);
        @SuppressWarnings("unchecked")
        java.util.Set<NotificationEventType> types =
                (java.util.Set<NotificationEventType>) field.get(null);
        assertTrue(types.contains(NotificationEventType.TASK_REVIEW_REQUESTED));
        assertTrue(types.contains(NotificationEventType.TASK_CLOSE_REQUESTED));
        assertTrue(types.contains(NotificationEventType.TASK_HANDOVER_REQUESTED));
        assertFalse(types.contains(NotificationEventType.CUSTOMER_LIAISON_REQUESTED));
        assertFalse(types.contains(NotificationEventType.CUSTOMER_LIAISON_APPROVED));
        assertFalse(types.contains(NotificationEventType.CUSTOMER_LIAISON_REJECTED));
    }

    @Test void invalidUserIdentifierIsRejected() {
        assertThrows(IllegalArgumentException.class, () -> service.refreshForUser(0L));
        assertThrows(IllegalArgumentException.class, () -> service.refreshForUser(-1L));
        service.refreshForUsers(List.of());
        service.refreshForUsers(null);
        verifyNoInteractions(events, inbox, tasks);
    }
}
