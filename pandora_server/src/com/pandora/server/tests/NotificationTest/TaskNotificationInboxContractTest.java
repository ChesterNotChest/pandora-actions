package com.pandora.server.tests.NotificationTest;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.NotificationModule.NotificationPushScheduler;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;



import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.NotificationModule.NotificationOperations;

import com.pandora.server.requests.NotificationDtos.EventCategory;
import com.pandora.server.requests.NotificationDtos.InboxFilter;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.dao.DataAccessResourceFailureException;
import org.springframework.test.util.ReflectionTestUtils;

import java.lang.reflect.Method;
import java.time.*;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import com.pandora.server.requests.NotificationDtos;

/** 通知分页、详情、未读与读/删状态的核心输入分区；资格一律派生，失权不脱敏放行。 */
public class TaskNotificationInboxContractTest {
    @org.junit.jupiter.api.BeforeEach
    void enterPublicationTransactionContext() {
        org.springframework.transaction.support.TransactionSynchronizationManager.setActualTransactionActive(true);
    }

    @org.junit.jupiter.api.AfterEach
    void leavePublicationTransactionContext() {
        org.springframework.transaction.support.TransactionSynchronizationManager.setActualTransactionActive(false);
    }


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
    private final CustomerOperations customerAccess = mock(CustomerOperations.class);
    private final Instant now = Instant.parse("2026-11-03T01:00:00Z");
    private final NotificationDeliveryRules rules = new NotificationDeliveryRules(
            facts, permission, targetAccess, tasks, associations, journals, comments,
            liaisons, customerAccess);
    private final NotificationOperations operations = new NotificationOperations(events, inbox, tasks,
            associations, users, facts, permission,
            new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
            journals, targetAccess, comments, rules, journalAccess,
            new NotificationPushScheduler(message -> {}), liaisons, customerAccess);
    private final TaskNotificationService service = new TaskNotificationService(operations);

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

    /** 可见性前置：在职、目标可查看、任务未停用；关系存在与否由各用例单独设置。 */
    private void stubVisible(Task task, Notification notification, long user) {
        when(tasks.findById(task.getId())).thenReturn(Optional.of(task));
        when(events.findById(notification.getId())).thenReturn(Optional.of(notification));
        when(facts.findFresh(user)).thenReturn(Optional.of(new UserFact(user, Role.EMPLOYEE)));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(task.getId())))
                .thenReturn(true);
    }

    /** 结果/评论类事件要求用户属于当前候选：将用户设为任务有效关联人。 */
    private void stubAssociate(Task task, long user) {
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(task.getId()))
                .thenReturn(List.of(TaskUser.create(task.getId(), user)));
    }

    /** 数据库分页替身：count 与取页由同一 service 调用；默认无审核候选、无日志范围。 */
    private void stubInbox(long total, Object[]... rows) {
        when(events.countInbox(any())).thenReturn(total);
        when(events.pageInbox(any(), any(org.springframework.data.domain.Pageable.class)))
                .thenReturn(Arrays.asList(rows));
        when(events.requestTargetIdsForUser(anyLong(), anyCollection())).thenReturn(List.of());
        when(journalAccess.scope(any())).thenReturn(new JournalRepository.Scope(2L, false, Set.of()));
        when(permission.viewScope(anyLong())).thenReturn(TaskPermission.TaskViewScope.all(2L));
    }

    @Test void customerLiaisonPageAndDetailExposeCustomerIdAndProcessingState() {
        UserFact founder = new UserFact(13L, Role.FOUNDER);
        Liaison liaison = Liaison.pending(9L, 2L, now.minusSeconds(60), "待审正文");
        ReflectionTestUtils.setField(liaison, "id", 301L);
        Notification request = Notification.customerLiaisonRequest(301L, "客户对接记录",
                2L, "员工", now.minusSeconds(60), "客户对接请求");
        ReflectionTestUtils.setField(request, "id", 501L);
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        when(customerAccess.viewAll(founder)).thenReturn(true);
        when(customerAccess.canManage(founder)).thenReturn(true);
        when(customerAccess.canView(founder, 9L)).thenReturn(true);
        when(liaisons.findById(301L)).thenReturn(Optional.of(liaison));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.CUSTOMER_LIAISON), eq(301L)))
                .thenReturn(true);
        when(events.findById(501L)).thenReturn(Optional.of(request));
        when(inbox.findByNotificationIdAndUserId(501L, 13L))
                .thenReturn(Optional.of(relation(501L, 13L, null)));
        stubInbox(1, new Object[]{request, null});

        var page = service.page(13L, 0, 20, InboxFilter.ALL, EventCategory.REVIEW);
        assertEquals(1, page.total());
        assertEquals(501L, page.items().get(0).id());

        var detail = service.detail(13L, 501L);
        assertEquals(9L, detail.customerId());
        assertEquals(301L, detail.targetId());
        assertEquals("CUSTOMER_LIAISON", detail.targetType());
        assertTrue(detail.canProcess());
        assertTrue(detail.canVisitTarget());

        request.resolve(NotificationResolution.APPROVED, 13L, "创始人", now, "同意");
        liaison.review(13L, now, true, null);
        var processed = service.detail(13L, 501L);
        assertFalse(processed.canProcess());
        assertTrue(processed.canVisitTarget());
    }

    @Test void customerLiaisonEventsClassifiedAsReviewOnly() throws Exception {
        UserFact founder = new UserFact(13L, Role.FOUNDER);
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        when(customerAccess.viewAll(founder)).thenReturn(true);
        when(customerAccess.canManage(founder)).thenReturn(true);
        when(customerAccess.canView(founder, 9L)).thenReturn(true);
        stubInbox(0);
        when(events.countInbox(any())).thenAnswer(invocation -> {
            Object query = invocation.getArgument(0);
            capturedTypes = readQueryValue(query, "types", Collection.class);
            capturedPending = readQueryValue(query, "pending", Boolean.class);
            capturedViewAllCustomers = readQueryValue(query, "viewAllCustomers", Boolean.class);
            capturedCustEditMng = readQueryValue(query, "custEditMng", Boolean.class);
            return 0L;
        });

        service.page(13L, 0, 20, InboxFilter.ALL, EventCategory.COMMENT);
        assertFalse(capturedTypes.contains(NotificationEventType.CUSTOMER_LIAISON_REQUESTED));
        assertFalse(capturedTypes.contains(NotificationEventType.CUSTOMER_LIAISON_APPROVED));

        service.page(13L, 0, 20, InboxFilter.ALL, EventCategory.UPDATE);
        assertFalse(capturedTypes.contains(NotificationEventType.CUSTOMER_LIAISON_REJECTED));

        service.page(13L, 0, 20, InboxFilter.ALL, EventCategory.REVIEW);
        assertTrue(capturedTypes.contains(NotificationEventType.CUSTOMER_LIAISON_REQUESTED));
        assertTrue(capturedTypes.contains(NotificationEventType.CUSTOMER_LIAISON_APPROVED));
        assertTrue(capturedTypes.contains(NotificationEventType.CUSTOMER_LIAISON_REJECTED));

        service.page(13L, 0, 20, InboxFilter.PENDING, EventCategory.REVIEW);
        assertTrue(capturedPending);
        assertTrue(capturedViewAllCustomers);
        assertTrue(capturedCustEditMng);
    }

    private Collection<?> capturedTypes;
    private boolean capturedPending;
    private boolean capturedViewAllCustomers;
    private boolean capturedCustEditMng;

    @SuppressWarnings("unchecked")
    private static <T> T readQueryValue(Object query, String accessor, Class<T> type)
            throws Exception {
        Method method = query.getClass().getDeclaredMethod(accessor);
        method.setAccessible(true);
        return (T) method.invoke(query);
    }

    @Test void customerLiaisonDetailDeniedWithoutCurrentCustomerView() {
        UserFact founder = new UserFact(13L, Role.FOUNDER);
        Notification request = Notification.customerLiaisonRequest(301L, "客户对接记录",
                2L, "员工", now, "客户对接请求");
        ReflectionTestUtils.setField(request, "id", 501L);
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        when(events.findById(501L)).thenReturn(Optional.of(request));
        when(inbox.findByNotificationIdAndUserId(501L, 13L))
                .thenReturn(Optional.of(relation(501L, 13L, null)));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.CUSTOMER_LIAISON), eq(301L)))
                .thenReturn(false);
        assertThrows(ApiException.class, () -> service.detail(13L, 501L));
    }

    @Test void pageWithoutFilterDerivesEligibilityAndRendersSummary() {
        Task task = task(71L);
        Notification notification = event(101L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 2L);
        stubAssociate(task, 2L);
        stubInbox(1, new Object[]{notification, null});

        var page = service.page(2L, 0, 20);

        assertEquals(1, page.total());
        assertEquals(101L, page.items().get(0).id());
        assertEquals("AVAILABLE", page.items().get(0).targetAvailability());
        assertTrue(page.last());
    }

    @Test void pageExcludesEligibilityLostHistoryWithoutMasking() {
        Task task = task(86L);
        Notification notification = event(108L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 2L);
        // 用户 2 有关系但已不在结果事件候选（创建者 5，无关联人）→ 数据库谓词 total=0。
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(86L)).thenReturn(List.of());
        stubInbox(0);

        var page = service.page(2L, 0, 20);

        assertEquals(0, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
    }

    @Test void pagePendingUsesDerivedProcessingEligibility() {
        Task task = task(83L);
        Notification notification = event(106L, task, NotificationEventType.TASK_REVIEW_REQUESTED);
        ReflectionTestUtils.setField(task, "activeRequestNotificationId", 106L);
        stubVisible(task, notification, 2L);
        stubInbox(1, new Object[]{notification, null});
        when(events.requestTargetIdsForUser(eq(2L), anyCollection())).thenReturn(List.of(83L));
        when(permission.currentReviewer(task)).thenReturn(Optional.of(2L));
        when(inbox.findByNotificationIdAndUserId(106L, 2L))
                .thenReturn(Optional.of(relation(106L, 2L, null)));

        var page = service.page(2L, 0, 20, InboxFilter.PENDING, EventCategory.REVIEW);
        assertEquals(1, page.total());
        assertTrue(service.detail(2L, 106L).canProcess());

        when(permission.currentReviewer(task)).thenReturn(Optional.of(5L));
        when(events.countInbox(any())).thenReturn(0L);
        var denied = service.page(2L, 0, 20, InboxFilter.PENDING, EventCategory.REVIEW);
        assertEquals(0, denied.total());
        assertTrue(denied.last());
    }

    @Test void pageRejectsInvalidPagingAndRendersUnreadFilter() {
        assertThrows(ApiException.class, () -> service.page(2L, -1, 20));
        assertThrows(ApiException.class, () -> service.page(2L, 0, 0));

        Task task = task(72L);
        Notification notification = event(102L, task, NotificationEventType.TASK_ASSIGNED);
        stubVisible(task, notification, 2L);
        stubInbox(1, new Object[]{notification, null});

        var page = service.page(2L, 0, 20, InboxFilter.UNREAD, EventCategory.UPDATE);
        assertEquals(1, page.total());
        assertEquals(NotificationEventType.TASK_ASSIGNED, page.items().get(0).eventType());
    }

    @Test void pageWithMaxIntPageUsesLongOffsetAndKeepsLastTrue() {
        Task task = task(74L);
        Notification notification = event(104L, task, NotificationEventType.TASK_ASSIGNED);
        stubVisible(task, notification, 2L);
        stubInbox(1);

        var page = service.page(2L, Integer.MAX_VALUE, 100);

        assertEquals(1, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
    }

    @Test void detailRendersVisibleTargetAndRejectsMissingOrUnrelatedRecipient() {
        Task task = task(73L);
        Notification notification = event(103L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 2L);
        stubAssociate(task, 2L);
        when(inbox.findByNotificationIdAndUserId(103L, 2L))
                .thenReturn(Optional.of(relation(103L, 2L, null)));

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

    @Test void detailRejectsIneligibleRecipientInsteadOfMasking() {
        Task task = task(87L);
        Notification notification = event(109L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 4L);
        when(inbox.findByNotificationIdAndUserId(109L, 4L))
                .thenReturn(Optional.of(relation(109L, 4L, null)));
        // 有关系、在职，但失去目标查看权：拒绝而非返回脱敏内容。
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.TASK), eq(87L)))
                .thenReturn(false);

        var forbidden = assertThrows(ApiException.class, () -> service.detail(4L, 109L));
        assertEquals(ErrorCode.FORBIDDEN, forbidden.getCode());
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

    @Test void unreadCountsOnlyEligibleUnreadRelations() {
        when(events.inboxRowsForUser(eq(2L), eq(true), anyCollection())).thenReturn(List.<Object[]>of());
        assertEquals(0, service.unread(2L).unreadCount());

        Task task = task(84L);
        Notification notification = event(107L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        stubVisible(task, notification, 2L);
        stubAssociate(task, 2L);
        when(events.inboxRowsForUser(eq(2L), eq(true), anyCollection()))
                .thenReturn(List.<Object[]>of(new Object[]{notification, null}));
        assertEquals(1, service.unread(2L).unreadCount());
    }

    @Test void unreadRepositoryFailurePropagatesInsteadOfReturningZero() {
        DataAccessResourceFailureException failure =
                new DataAccessResourceFailureException("unread count database unavailable");
        when(events.inboxRowsForUser(eq(2L), eq(true), anyCollection())).thenThrow(failure);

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

    @Test void readReturnsExistingReadAtAndDerivedUnreadCount() {
        Task task = task(74L);
        Notification notification = event(104L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        when(events.existsById(104L)).thenReturn(true);
        when(events.findById(104L)).thenReturn(Optional.of(notification));
        stubVisible(task, notification, 2L);
        stubAssociate(task, 2L);
        when(inbox.findByNotificationIdAndUserId(104L, 2L))
                .thenReturn(Optional.of(relation(104L, 2L, now)));
        when(events.inboxRowsForUser(eq(2L), eq(true), anyCollection()))
                .thenReturn(List.<Object[]>of(new Object[]{notification, relation(104L, 2L, now)}));

        var read = service.read(2L, 104L);

        assertEquals(now, read.readAt());
        assertEquals(1, read.unreadCount());
        verify(inbox).markRead(104L, 2L, now);
    }

    @Test void readRejectsMissingNotificationNonRecipientAndIneligible() {
        when(events.existsById(999L)).thenReturn(false);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.read(2L, 999L)).getCode());

        when(events.existsById(104L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(104L, 2L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.read(2L, 104L)).getCode());
        verify(inbox, never()).markRead(anyLong(), anyLong(), any());

        // 有关系但资格不符：拒绝且不写读态。
        Task task = task(88L);
        Notification notification = event(110L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        when(events.existsById(110L)).thenReturn(true);
        stubVisible(task, notification, 4L);
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(88L)).thenReturn(List.of());
        when(inbox.findByNotificationIdAndUserId(110L, 4L))
                .thenReturn(Optional.of(relation(110L, 4L, null)));
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.read(4L, 110L)).getCode());
        verify(inbox, never()).markRead(eq(110L), anyLong(), any());
    }

    @Test void markUnreadAndDeleteApplyOnlyToCurrentRecipient() {
        Task task = task(75L);
        Notification notification = event(105L, task, NotificationEventType.TASK_REVIEW_APPROVED);
        when(events.existsById(105L)).thenReturn(true);
        stubVisible(task, notification, 2L);
        stubAssociate(task, 2L);
        when(inbox.findByNotificationIdAndUserId(105L, 2L))
                .thenReturn(Optional.of(relation(105L, 2L, now)));
        when(events.inboxRowsForUser(eq(2L), eq(true), anyCollection()))
                .thenReturn(List.<Object[]>of(new Object[]{notification, relation(105L, 2L, now)}));

        var unread = service.markUnread(2L, 105L);
        assertEquals(1, unread.unreadCount());
        service.markUnread(2L, 105L);
        verify(inbox, times(2)).markUnread(105L, 2L);

        var deleted = service.delete(2L, 105L);
        assertEquals(1, deleted.unreadCount());
        service.delete(2L, 105L);
        verify(inbox, times(2)).hide(105L, 2L, now);
    }

    @Test void deleteRejectsMissingNotificationAndNonRecipientWithoutHide() {
        when(events.existsById(999L)).thenReturn(false);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.delete(2L, 999L)).getCode());

        // 个人删除幂等（Q4）：关系不存在时成功无操作——不报错、不建关系、不写 hide。
        when(events.existsById(105L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(105L, 2L)).thenReturn(Optional.empty());
        var absent = service.delete(2L, 105L);
        assertEquals(0, absent.unreadCount());
        verify(inbox, never()).hide(anyLong(), anyLong(), any());
        verify(inbox, never()).saveAll(any());
    }

    @Test void markUnreadRejectsMissingNotificationNonRecipientAndIneligible() {
        when(events.existsById(999L)).thenReturn(false);
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> service.markUnread(2L, 999L)).getCode());

        when(events.existsById(105L)).thenReturn(true);
        when(inbox.findByNotificationIdAndUserId(105L, 2L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> service.markUnread(2L, 105L)).getCode());
        verify(inbox, never()).markUnread(anyLong(), anyLong());
    }
}
