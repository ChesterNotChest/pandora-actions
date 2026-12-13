package com.pandora.server.tests.NotificationTest;

import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Liaison;
import com.pandora.server.schema.LiaisonStatus;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationResolution;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.CustomerLiaisonService;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.NotificationModule.NotificationPushMessage;
import com.pandora.server.services.NotificationModule.NotificationPushScheduler;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 客户对接通知的请求/结果工厂、详情渲染、作者撤权、个人删除与目标失权合同。
 *
 * <p>真实 MySQL 的收件关系与 CHECK 由迁移测试覆盖；本类只锁定通知领域纯逻辑和
 * after-commit 接线，保证不会用任务轮次或静态角色名单替代当前客户事实。
 */
public class CustomerLiaisonReviewNotificationTest {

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
    private final JournalAccess journalAccess = mock(JournalAccess.class);
    private final CustomerLiaisonRepository liaisons = mock(CustomerLiaisonRepository.class);
    private final CustomerOperations customers = mock(CustomerOperations.class);
    private final AdminAuditRecorder audit = mock(AdminAuditRecorder.class);
    private final Instant now = Instant.parse("2026-12-13T01:00:00Z");
    private final List<NotificationPushMessage> pushed =
            Collections.synchronizedList(new ArrayList<>());
    private final NotificationDeliveryRules rules = new NotificationDeliveryRules(
            facts, permission, targetAccess, tasks, associations, journals, comments,
            liaisons, customers);
    private final NotificationOperations operations = new NotificationOperations(events, inbox,
            tasks, associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            journals, targetAccess, comments, rules, journalAccess,
            new NotificationPushScheduler(pushed::add, Runnable::run), liaisons, customers);
    private final UserFact founder = new UserFact(13L, Role.FOUNDER);
    private final UserFact author = new UserFact(7L, Role.EMPLOYEE);

    @BeforeEach
    void openTransaction() {
        TransactionSynchronizationManager.setActualTransactionActive(true);
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.initSynchronization();
        }
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        when(facts.findFresh(7L)).thenReturn(Optional.of(author));
        when(customers.viewAll(founder)).thenReturn(true);
        when(customers.canManage(founder)).thenReturn(true);
        when(customers.canView(founder, 9L)).thenReturn(true);
        when(customers.canView(author, 9L)).thenReturn(true);
        when(targetAccess.canView(any(UserFact.class), any(TargetType.class), anyLong()))
                .thenReturn(true);
        when(events.save(any())).thenAnswer(invocation -> {
            Notification event = invocation.getArgument(0);
            if (event.getId() == null) ReflectionTestUtils.setField(event, "id", 501L);
            return event;
        });
        when(liaisons.save(any())).thenAnswer(invocation -> {
            Liaison liaison = invocation.getArgument(0);
            if (liaison.getId() == null) ReflectionTestUtils.setField(liaison, "id", 301L);
            return liaison;
        });
        when(liaisons.findAuthorName(anyLong())).thenReturn("王敏");
        pushed.clear();
    }

    @AfterEach
    void closeTransaction() {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.clearSynchronization();
        }
        TransactionSynchronizationManager.setActualTransactionActive(false);
    }

    private Liaison liaison(long id, LiaisonStatus status) {
        Liaison value = status == LiaisonStatus.PENDING
                ? Liaison.pending(9L, 7L, now.minusSeconds(60), "待审正文")
                : status == LiaisonStatus.APPROVED
                ? Liaison.approvedByFounder(9L, 7L, now.minusSeconds(60), "正文", now)
                : Liaison.pending(9L, 7L, now.minusSeconds(60), "待审正文");
        if (status == LiaisonStatus.REJECTED) {
            value.review(13L, now, false, "驳回");
        }
        ReflectionTestUtils.setField(value, "id", id);
        return value;
    }

    private Notification request(long id, long liaisonId) {
        Notification value = Notification.customerLiaisonRequest(liaisonId, "客户对接记录",
                7L, "员工", now.minusSeconds(60), "客户对接请求");
        ReflectionTestUtils.setField(value, "id", id);
        return value;
    }

    private Notification result(long id, long requestId, long liaisonId,
                                NotificationEventType type) {
        Notification value = Notification.customerLiaisonResult(type, liaisonId,
                "客户对接记录", 13L, "创始人", now, requestId, "审核结果");
        ReflectionTestUtils.setField(value, "id", id);
        value.recordProcessor(13L, "创始人", now,
                type == NotificationEventType.CUSTOMER_LIAISON_APPROVED ? "同意" : "驳回");
        return value;
    }

    private NotificationUser relation(long notificationId, long userId) {
        return new NotificationUser(notificationId, userId, now);
    }

    private void visibleFor(Notification notification, long userId) {
        when(events.findById(notification.getId())).thenReturn(Optional.of(notification));
        when(inbox.findByNotificationIdAndUserId(notification.getId(), userId))
                .thenReturn(Optional.of(relation(notification.getId(), userId)));
    }

    private void visible(Notification notification) {
        visibleFor(notification, 13L);
    }

    private void commit() {
        for (TransactionSynchronization synchronization :
                TransactionSynchronizationManager.getSynchronizations()) {
            synchronization.afterCommit();
        }
        TransactionSynchronizationManager.clearSynchronization();
    }

    @Test
    @DisplayName("liaisonRequestResultPairing")
    void liaisonRequestResultPairing() {
        Notification request = request(501L, 301L);
        Notification approved = result(502L, 501L, 301L,
                NotificationEventType.CUSTOMER_LIAISON_APPROVED);
        Notification rejected = result(503L, 501L, 301L,
                NotificationEventType.CUSTOMER_LIAISON_REJECTED);

        assertEquals(NotificationResolution.OPEN, request.getResolutionState());
        assertNull(request.getRequestNotificationId());
        assertEquals(NotificationResolution.NOT_REQUIRED, approved.getResolutionState());
        assertEquals(501L, approved.getRequestNotificationId());
        assertEquals(NotificationResolution.NOT_REQUIRED, rejected.getResolutionState());
        assertEquals(501L, rejected.getRequestNotificationId());

        request.resolve(NotificationResolution.APPROVED, 13L, "创始人", now, "同意");
        assertEquals(NotificationResolution.APPROVED, request.getResolutionState());
        assertEquals(NotificationResolution.NOT_REQUIRED, approved.getResolutionState());
    }

    @Test
    @DisplayName("liaisonRequestFactoryStateAndResultProcessor")
    void liaisonRequestFactoryStateAndResultProcessor() {
        Notification request = request(501L, 301L);
        Notification result = result(502L, 501L, 301L,
                NotificationEventType.CUSTOMER_LIAISON_APPROVED);

        assertNull(request.getProcessedBy());
        assertEquals(13L, result.getProcessedBy());
        assertEquals("创始人", result.getProcessorNameSnapshot());
        assertEquals(now, result.getProcessedAt());
        assertEquals("同意", result.getResolutionReason());
        assertFalse(java.util.Arrays.stream(Notification.class.getMethods())
                .anyMatch(method -> method.getName().equals("setRequestNotificationId")));
    }

    @Test
    @DisplayName("liaisonResultNeedsNoProcessing")
    void liaisonResultNeedsNoProcessing() {
        Liaison liaison = liaison(301L, LiaisonStatus.APPROVED);
        Notification result = result(502L, 501L, 301L,
                NotificationEventType.CUSTOMER_LIAISON_APPROVED);
        when(liaisons.findById(301L)).thenReturn(Optional.of(liaison));
        visibleFor(result, 7L);

        var detail = operations.detail(7L, 502L);
        assertTrue(detail.canVisitTarget());
        assertFalse(detail.canProcess());
        assertEquals(9L, detail.customerId());
        assertEquals(301L, detail.targetId());
    }

    @Test
    @DisplayName("founderSelfReviewNoRequestOrResultNotification")
    void founderSelfReviewNoRequestOrResultNotification() {
        CustomerLiaisonService service = new CustomerLiaisonService(customers, liaisons, audit,
                operations);
        when(customers.canManage(founder)).thenReturn(true);

        var created = service.create(founder, 9L, new CustomerDtos.CustomerLiaisonCreateRequest(
                now.minusSeconds(60), "创始人正文"));

        assertEquals(LiaisonStatus.APPROVED, created.status());
        assertEquals(13L, created.reviewerUserId());
        assertTrue(created.reviewedAt() != null);
        verify(inbox, never()).saveAll(any());
        assertTrue(pushed.isEmpty());
    }

    @Test
    @DisplayName("authorRevokedReceivesNoResult")
    void authorRevokedReceivesNoResult() {
        Liaison liaison = liaison(301L, LiaisonStatus.APPROVED);
        Notification request = request(501L, 301L);
        Notification result = result(502L, 501L, 301L,
                NotificationEventType.CUSTOMER_LIAISON_APPROVED);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "CUSTOMER_LIAISON", 301L, 0L,
                NotificationEventType.CUSTOMER_LIAISON_REQUESTED)).thenReturn(Optional.of(request));
        when(liaisons.findById(301L)).thenReturn(Optional.of(liaison));
        when(customers.canView(author, 9L)).thenReturn(false);

        operations.customerLiaisonReviewed(liaison, 13L, true, null);
        commit();

        assertTrue(pushed.isEmpty());
        verify(inbox).saveAll(List.of());
    }

    @Test
    @DisplayName("processedRequestStillVisibleButNotProcessable")
    void processedRequestStillVisibleButNotProcessable() {
        Liaison liaison = liaison(301L, LiaisonStatus.PENDING);
        Notification request = request(501L, 301L);
        when(liaisons.findById(301L)).thenReturn(Optional.of(liaison));
        visible(request);

        assertTrue(operations.detail(13L, 501L).canProcess());
        request.resolve(NotificationResolution.APPROVED, 13L, "创始人", now, "同意");
        liaison.review(13L, now, true, null);

        var processed = operations.detail(13L, 501L);
        assertTrue(processed.canVisitTarget());
        assertFalse(processed.canProcess());
    }

    @Test
    @DisplayName("liaisonDetailExposesCustomerIdAndTargetId")
    void liaisonDetailExposesCustomerIdAndTargetId() {
        Liaison liaison = liaison(301L, LiaisonStatus.PENDING);
        Notification request = request(501L, 301L);
        when(liaisons.findById(301L)).thenReturn(Optional.of(liaison));
        visible(request);

        var detail = operations.detail(13L, 501L);
        assertEquals(9L, detail.customerId());
        assertEquals(301L, detail.targetId());
        assertEquals("CUSTOMER_LIAISON", detail.targetType());
    }

    @Test
    @DisplayName("targetCustomerUnauthorizedExcluded")
    void targetCustomerUnauthorizedExcluded() {
        Notification request = request(501L, 301L);
        visible(request);
        when(targetAccess.canView(any(UserFact.class), any(TargetType.class), anyLong()))
                .thenReturn(false);

        assertThrows(ApiException.class, () -> operations.detail(13L, 501L));
    }
}
