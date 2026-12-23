package com.pandora.server.tests.NotificationTest;

import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Liaison;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.NotificationModule.EmasPushProperties;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.NotificationModule.NotificationPushMessage;
import com.pandora.server.services.NotificationModule.NotificationPushPort;
import com.pandora.server.services.NotificationModule.NotificationPushScheduler;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.UserModule.UserFactsPort;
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
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 新建通知事件的 after-commit 推送合同。
 *
 * <p>覆盖：只为本次实际收件人推送、标题正文与事件一致、ACCOUNT 目标与 payload 格式、
 * 回滚不推、重放与关系刷新不推、结案只为结果事件推、交接只推新建请求、失败隔离。
 */
public class NotificationPushTest {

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
    private final NotificationDeliveryRules rules =
            new NotificationDeliveryRules(facts, permission, targetAccess, tasks, associations, journals, comments);
    private final Instant now = Instant.parse("2026-12-01T01:00:00Z");
    private final List<NotificationPushMessage> pushed = Collections.synchronizedList(new ArrayList<>());

    @BeforeEach
    void openTransaction() {
        TransactionSynchronizationManager.setActualTransactionActive(true);
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.initSynchronization();
        }
        pushed.clear();
    }

    @AfterEach
    void closeTransaction() {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.clearSynchronization();
        }
        TransactionSynchronizationManager.setActualTransactionActive(false);
    }

    private NotificationOperations operations(NotificationPushPort port) {
        // 直连 executor：afterCommit 内同步调用端口，断言不依赖线程调度。
        NotificationPushScheduler scheduler = new NotificationPushScheduler(port, Runnable::run);
        return new NotificationOperations(events, inbox, tasks, associations, users, facts, permission,
                new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
                journals, targetAccess, comments, rules, journalAccess, scheduler);
    }

    private NotificationOperations operations() {
        return operations(pushed::add);
    }

    private NotificationOperations liaisonOperations(NotificationPushPort port) {
        NotificationPushScheduler scheduler = new NotificationPushScheduler(port, Runnable::run);
        return new NotificationOperations(events, inbox, tasks, associations, users, facts,
                permission, new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
                journals, targetAccess, comments, rules, journalAccess, scheduler, liaisons,
                customerAccess);
    }

    private Liaison liaison(long id, long author, long customerId) {
        Liaison value = Liaison.pending(customerId, author, now.minusSeconds(60), "待审对接");
        ReflectionTestUtils.setField(value, "id", id);
        return value;
    }

    private void commit() {
        for (TransactionSynchronization synchronization : TransactionSynchronizationManager.getSynchronizations()) {
            synchronization.afterCommit();
        }
        TransactionSynchronizationManager.clearSynchronization();
    }

    private void rollback() {
        for (TransactionSynchronization synchronization : TransactionSynchronizationManager.getSynchronizations()) {
            synchronization.afterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK);
        }
        TransactionSynchronizationManager.clearSynchronization();
    }

    private Task task() {
        Task task = Task.create("任务标题", "body", 5L, 100, 5L, now, now.plusSeconds(3600),
                TaskStatus.PENDING_REVIEW, now);
        ReflectionTestUtils.setField(task, "id", 71L);
        task.nextNotificationRevision();
        return task;
    }

    private void active(long id) {
        when(facts.findFresh(id)).thenReturn(Optional.of(new UserFact(id, Role.TEAM_LEAD)));
    }

    private void canView(long id) {
        when(targetAccess.canView(new UserFact(id, Role.TEAM_LEAD), TargetType.TASK, 71L)).thenReturn(true);
    }

    private void saveAs(long eventId) {
        // doAnswer 不会先执行旧 stub；同一 mock 在参数化/多事件用例中可安全重复设置。
        org.mockito.Mockito.doAnswer(invocation -> {
            Notification saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", eventId);
            return saved;
        }).when(events).save(any());
    }

    /** 请求类新事件：唯一当前审核人 1 且具备查看权。 */
    private Notification newRequest(NotificationOperations operations, NotificationEventType type) {
        Task task = task();
        saveAs(101L);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(1L));
        active(1);
        canView(1);
        return operations.publishTaskEvent(task, type, 5, null);
    }

    @Test
    @DisplayName("新建事件提交后按收件人推送")
    void 新建事件提交后按收件人推送() {
        NotificationOperations operations = operations();
        newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);
        assertTrue(pushed.isEmpty(), "事务提交前不得推送");

        commit();

        assertEquals(1, pushed.size());
        assertEquals(1L, pushed.get(0).recipientUserId());
        assertEquals(101L, pushed.get(0).notificationId());
    }

    @Test
    @DisplayName("推送标题正文与事件一致")
    void 推送标题正文与事件一致() {
        NotificationOperations operations = operations();
        Notification event = newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);
        commit();

        NotificationPushMessage message = pushed.get(0);
        assertEquals(event.getTitle(), message.title());
        assertEquals(NotificationOperations.displayBody(event), message.body());
        assertEquals(event.getEventType(), message.eventType());
        assertEquals(event.getActorNameSnapshot(), message.actorNameSnapshot());
        assertEquals(event.getTargetNameSnapshot(), message.targetNameSnapshot());
        assertFalse(message.body() == null || message.body().isBlank(), "正文与应用内通知同一来源且非空");
    }

    @Test
    @DisplayName("PushV2目标为ACCOUNT且payload含owner与id")
    void PushV2目标为ACCOUNT且payload含owner与id() {
        NotificationOperations operations = operations();
        newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);
        commit();

        NotificationPushMessage message = pushed.get(0);
        assertEquals("1:101", message.payload());
        assertEquals("work_updates", NotificationPushMessage.CHANNEL_ID);
        assertEquals("com.pandora.actions.push.PushPopupActivity",
                NotificationPushMessage.VENDOR_CHANNEL_ACTIVITY);
        assertEquals(NotificationPushMessage.token(101L, 1L), message.idempotentToken());
        assertEquals(36, message.idempotentToken().length());
    }

    @Test
    @DisplayName("三名收件人各一条推送且事件只有一份")
    void 三名收件人各一条推送且事件只有一份() {
        NotificationOperations operations = operations();
        Task task = task();
        saveAs(102L);
        when(tasks.findById(71L)).thenReturn(Optional.of(task));
        ReflectionTestUtils.setField(task, "responsibleUserId", 1L);
        com.pandora.server.schema.TaskUser second = association(2L);
        com.pandora.server.schema.TaskUser third = association(3L);
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L))
                .thenReturn(List.of(second, third));
        for (long id : List.of(1L, 2L, 3L)) {
            active(id);
            canView(id);
        }

        operations.publishTaskEvent(task, NotificationEventType.TASK_REVIEW_APPROVED, 5, null);
        commit();

        List<Long> recipients = new ArrayList<>();
        pushed.forEach(message -> recipients.add(message.recipientUserId()));
        assertEquals(3, pushed.size());
        assertTrue(recipients.containsAll(List.of(1L, 2L, 3L)));
        pushed.forEach(message -> assertEquals(102L, message.notificationId()));
    }

    private com.pandora.server.schema.TaskUser association(long userId) {
        var association = mock(com.pandora.server.schema.TaskUser.class);
        when(association.getUserId()).thenReturn(userId);
        return association;
    }

    @Test
    @DisplayName("事务回滚不推送")
    void 事务回滚不推送() {
        NotificationOperations operations = operations();
        newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);

        rollback();

        assertTrue(pushed.isEmpty(), "通知保存后业务回滚时 after-commit 不执行");
    }

    @Test
    @DisplayName("幂等重放不推送")
    void 幂等重放不推送() {
        NotificationOperations operations = operations();
        Task task = task();
        Notification existing = new Notification(
                NotificationEventType.TASK_REVIEW_REQUESTED, task, 5, "creator", now, null);
        ReflectionTestUtils.setField(existing, "id", 101L);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "TASK", 71L, existing.getTaskRevision(), NotificationEventType.TASK_REVIEW_REQUESTED))
                .thenReturn(Optional.of(existing));
        active(1);
        canView(1);
        when(inbox.findByNotificationIdAndUserId(101L, 1L)).thenReturn(Optional.empty());

        operations.publishTaskEvent(task, NotificationEventType.TASK_REVIEW_REQUESTED, 5, null);
        commit();

        assertTrue(pushed.isEmpty());
    }

    @Test
    @DisplayName("关系刷新不推送")
    void 关系刷新不推送() {
        NotificationOperations operations = operations();
        Task task = task();
        saveAs(101L);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(1L));
        active(1);
        canView(1);
        operations.publishTaskEvent(task, NotificationEventType.TASK_REVIEW_REQUESTED, 5, null);
        commit();
        assertEquals(1, pushed.size());

        // 同一事件再次发布（关系刷新/重放）命中已有事件，不登记第二条推送。
        Notification existing = new Notification(
                NotificationEventType.TASK_REVIEW_REQUESTED, task, 5, "creator", now, null);
        ReflectionTestUtils.setField(existing, "id", 101L);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "TASK", 71L, existing.getTaskRevision(), NotificationEventType.TASK_REVIEW_REQUESTED))
                .thenReturn(Optional.of(existing));
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.initSynchronization();
        }
        operations.publishTaskEvent(task, NotificationEventType.TASK_REVIEW_REQUESTED, 5, null);
        commit();

        assertEquals(1, pushed.size(), "关系补齐与重放都不得产生第二条推送");
    }

    @Test
    @DisplayName("推送失败不回滚业务")
    void 推送失败不回滚业务() {
        NotificationOperations operations = operations(message -> {
            throw new IllegalStateException("provider down");
        });
        newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);

        // 端口异常发生在 after-commit：提交回调本身不得抛出，业务响应不受影响。
        commit();

        assertFalse(TransactionSynchronizationManager.isSynchronizationActive());
    }

    @Test
    @DisplayName("端口异常只记录不抛出")
    void 端口异常只记录不抛出() {
        int[] attempts = {0};
        NotificationOperations operations = operations(message -> {
            attempts[0]++;
            throw new IllegalStateException("provider down");
        });
        newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);

        commit();

        assertEquals(2, attempts[0], "最多重试一次，不循环重试");
    }

    @Test
    @DisplayName("ECSRamRole凭证失败不回退静态AccessKey")
    void ECSRamRole凭证失败不回退静态AccessKey() {
        NotificationOperations operations = operations();
        newRequest(operations, NotificationEventType.TASK_REVIEW_REQUESTED);
        commit();

        // 消息只携带收件人/事件/文案/payload/token，没有任何静态凭证字段；
        // 凭证来源由配置合同（EmasPushConfigurationTest / NotificationPushContractTest）保证。
        String message = pushed.get(0).toString().toLowerCase();
        assertFalse(message.contains("accesskey"));
        assertFalse(message.contains("secret"));
    }

    @Test
    @DisplayName("resolveResultEventPushesToRecipients")
    void resolveResultEventPushesToRecipients() {
        NotificationOperations operations = operations();
        Task task = task();
        Notification request = new Notification(
                NotificationEventType.TASK_REVIEW_REQUESTED, task, 5, "creator", now, null);
        ReflectionTestUtils.setField(request, "id", 101L);
        when(tasks.findById(71L)).thenReturn(Optional.of(task));
        task.setActiveRequestNotificationId(101L);
        when(events.findById(101L)).thenReturn(Optional.of(request));
        ReflectionTestUtils.setField(task, "responsibleUserId", 1L);
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of());
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "TASK", 71L, task.getNotificationRevision(),
                NotificationEventType.TASK_REVIEW_APPROVED)).thenReturn(Optional.empty());
        saveAs(102L);
        active(1);
        canView(1);

        operations.resolve(71L, 5L, false, ReviewDecision.ACCEPT);
        commit();

        assertEquals(1, pushed.size(), "结果为结果事件的实际收件人推送一次");
        assertEquals(102L, pushed.get(0).notificationId());
        assertEquals(1L, pushed.get(0).recipientUserId());
    }

    @Test
    @DisplayName("requestEventDoesNotRepushOnResolve")
    void requestEventDoesNotRepushOnResolve() {
        NotificationOperations operations = operations();
        Task task = task();
        Notification request = new Notification(
                NotificationEventType.TASK_REVIEW_REQUESTED, task, 5, "creator", now, null);
        ReflectionTestUtils.setField(request, "id", 101L);
        when(tasks.findById(71L)).thenReturn(Optional.of(task));
        task.setActiveRequestNotificationId(101L);
        when(events.findById(101L)).thenReturn(Optional.of(request));
        ReflectionTestUtils.setField(task, "responsibleUserId", 1L);
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of());
        saveAs(102L);
        active(1);
        canView(1);

        operations.resolve(71L, 5L, false, ReviewDecision.REJECT);
        commit();

        // 只有结果事件被推送；原请求事件不因结案重复推送。
        assertEquals(1, pushed.size());
        assertEquals(102L, pushed.get(0).notificationId());
        assertTrue(pushed.stream().noneMatch(message -> message.notificationId() == 101L));
    }

    @Test
    @DisplayName("resolveHandoverWithoutNewEventDoesNotPush")
    void resolveHandoverWithoutNewEventDoesNotPush() {
        NotificationOperations operations = operations();
        Notification event = Notification.handover(task(), 5L, "creator", "审核人", now, 901L);
        ReflectionTestUtils.setField(event, "id", 104L);
        when(events.findById(104L)).thenReturn(Optional.of(event));

        operations.resolveHandover(104L, 901L, 1L, false);
        commit();

        assertTrue(pushed.isEmpty(), "接受/驳回只更新原事件，不新建事件也就没有推送");
    }

    @Test
    @DisplayName("handoverRequestNewEventPushes")
    void handoverRequestNewEventPushes() {
        NotificationOperations operations = operations();
        Task task = task();
        Notification event = Notification.handover(task, 5L, "creator", "审核人", now, 900L);
        ReflectionTestUtils.setField(event, "id", 103L);
        when(events.findByHandoverRequestId(900L)).thenReturn(Optional.empty());
        when(events.save(any())).thenReturn(event);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(1L));
        active(1);
        canView(1);

        operations.requestHandover(task, 5L, 900L, 1L);
        commit();

        assertEquals(1, pushed.size());
        assertEquals(103L, pushed.get(0).notificationId());
        assertEquals(1L, pushed.get(0).recipientUserId());
        assertEquals(NotificationEventType.TASK_HANDOVER_REQUESTED, pushed.get(0).eventType());
        assertEquals("creator", pushed.get(0).actorNameSnapshot());
        assertEquals("任务标题", pushed.get(0).targetNameSnapshot());
    }

    @Test
    @DisplayName("handoverResolveDoesNotPush")
    void handoverResolveDoesNotPush() {
        NotificationOperations operations = operations();
        Notification event = Notification.handover(task(), 5L, "creator", "审核人", now, 902L);
        ReflectionTestUtils.setField(event, "id", 105L);
        when(events.findByHandoverRequestId(902L)).thenReturn(Optional.of(event));
        when(events.findById(105L)).thenReturn(Optional.of(event));

        operations.resolveHandover(902L, 1L, true);
        commit();

        assertTrue(pushed.isEmpty());
    }

    @Test
    @DisplayName("allNewEventsPushToSavedRecipients")
    void allNewEventsPushToSavedRecipients() {
        // 任务请求事件由任务路径登记；客户对接请求/结果由
        // customerLiaisonRequestPushesSavedRecipients / ResultPushesAuthorOnly 独立覆盖。
        for (NotificationEventType type : NotificationEventType.values()) {
            if (!type.request() || type == NotificationEventType.CUSTOMER_LIAISON_REQUESTED) continue;
            if (TransactionSynchronizationManager.isSynchronizationActive()) {
                TransactionSynchronizationManager.clearSynchronization();
            }
            TransactionSynchronizationManager.initSynchronization();
            pushed.clear();
            NotificationOperations operations = operations();
            newRequest(operations, type);
            commit();
            assertEquals(1, pushed.size(), type + " 的新建事件必须按收件人推送一次");
        }
    }

    @Test
    @DisplayName("ECS元数据不可达时不回退静态AK")
    void ECS元数据不可达时不回退静态AK() throws Exception {
        EmasPushProperties properties = new EmasPushProperties();
        properties.setAppKey("123456");
        properties.setRoleName("PandoraEcs");
        properties.setEndpoint("cloudpush.aliyuncs.com");
        properties.setRegionId("cn-hangzhou");
        properties.setCredentialMode("access_key");
        org.junit.jupiter.api.Assertions.assertThrows(IllegalStateException.class,
                properties::requireStatic);

        String source = java.nio.file.Files.readString(java.nio.file.Path.of(
                "src/com/pandora/server/services/NotificationModule/EmasNotificationPushAdapter.java"));
        org.junit.jupiter.api.Assertions.assertTrue(source.contains("EcsRamRoleCredentialProvider"));
        org.junit.jupiter.api.Assertions.assertFalse(source.contains("setAccessKeyId("));
        org.junit.jupiter.api.Assertions.assertFalse(source.contains("setAccessKeySecret("));
    }

    @Test
    @DisplayName("allThirteenNewEventsPushToSavedRecipients")
    void allThirteenNewEventsPushToSavedRecipients() {
        Set<NotificationEventType> expected = Set.of(
                NotificationEventType.TASK_REVIEW_REQUESTED,
                NotificationEventType.TASK_CLOSE_REQUESTED,
                NotificationEventType.TASK_HANDOVER_REQUESTED,
                NotificationEventType.TASK_REVIEW_APPROVED,
                NotificationEventType.TASK_REVIEW_REJECTED,
                NotificationEventType.TASK_CLOSED,
                NotificationEventType.TASK_CLOSE_REJECTED,
                NotificationEventType.TASK_COMMENT_CREATED,
                NotificationEventType.JOURNAL_COMMENT_CREATED,
                NotificationEventType.TASK_ASSIGNED,
                NotificationEventType.CUSTOMER_LIAISON_REQUESTED,
                NotificationEventType.CUSTOMER_LIAISON_APPROVED,
                NotificationEventType.CUSTOMER_LIAISON_REJECTED);
        NotificationPushScheduler scheduler = new NotificationPushScheduler(pushed::add, Runnable::run);
        Task task = task();
        long eventId = 700L;
        for (NotificationEventType type : expected) {
            if (TransactionSynchronizationManager.isSynchronizationActive()) {
                TransactionSynchronizationManager.clearSynchronization();
            }
            TransactionSynchronizationManager.initSynchronization();
            pushed.clear();
            Notification event;
            if (type == NotificationEventType.CUSTOMER_LIAISON_REQUESTED) {
                event = Notification.customerLiaisonRequest(500L, "客户对接记录", 7L, "员工",
                        now, "请求");
            } else if (type == NotificationEventType.CUSTOMER_LIAISON_APPROVED
                    || type == NotificationEventType.CUSTOMER_LIAISON_REJECTED) {
                event = Notification.customerLiaisonResult(type, 500L, "客户对接记录",
                        13L, "创始人", now, 900L, "结果");
            } else {
                event = new Notification(type, task, 5L, "creator", now, null);
            }
            ReflectionTestUtils.setField(event, "id", ++eventId);
            scheduler.scheduleAfterCommit(event, List.of(7L));
            commit();
            assertEquals(1, pushed.size(), type + " 必须按实际收件人推送一次");
            assertEquals(eventId, pushed.get(0).notificationId());
            assertEquals(7L, pushed.get(0).recipientUserId());
            assertEquals(type, pushed.get(0).eventType());
            assertEquals(event.getActorNameSnapshot(), pushed.get(0).actorNameSnapshot());
            assertEquals(event.getTargetNameSnapshot(), pushed.get(0).targetNameSnapshot());
        }
        assertEquals(13, expected.size());
    }

    @Test
    @DisplayName("customerLiaisonRequestPushesSavedRecipients")
    void customerLiaisonRequestPushesSavedRecipients() {
        Liaison liaison = liaison(201L, 7L, 9L);
        when(facts.idsWithRoles(java.util.Set.of(Role.FOUNDER))).thenReturn(java.util.Set.of(1L, 2L));
        active(1);
        active(2);
        when(customerAccess.canManage(any(UserFact.class))).thenReturn(true);
        saveAs(301L);
        NotificationOperations operations = liaisonOperations(pushed::add);

        operations.customerLiaisonRequested(liaison, 7L);
        assertTrue(pushed.isEmpty(), "after-commit 前不推送");
        commit();

        assertEquals(2, pushed.size());
        assertTrue(pushed.stream().allMatch(message -> message.notificationId() == 301L));
        assertTrue(pushed.stream().allMatch(message ->
                message.eventType() == NotificationEventType.CUSTOMER_LIAISON_REQUESTED
                        && "客户对接记录".equals(message.targetNameSnapshot())));
        assertEquals(java.util.Set.of(1L, 2L),
                pushed.stream().map(NotificationPushMessage::recipientUserId)
                        .collect(java.util.stream.Collectors.toSet()));
    }

    @Test
    void founderSelfReviewDoesNotPublishOrPush() {
        var founder = new UserFact(13L, Role.FOUNDER);
        when(customerAccess.canManage(founder)).thenReturn(true);
        when(liaisons.save(any(Liaison.class))).thenAnswer(invocation -> {
            Liaison saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", 306L);
            return saved;
        });
        var service = new com.pandora.server.services.CustomerLiaisonService(
                customerAccess, liaisons,
                mock(com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.class),
                liaisonOperations(pushed::add));

        var created = service.create(founder, 9L,
                new com.pandora.server.requests.CustomerDtos.CustomerLiaisonCreateRequest(
                        now.minusSeconds(60), "创始人自建"));
        commit();

        assertEquals(com.pandora.server.schema.LiaisonStatus.APPROVED, created.status());
        assertEquals(13L, created.reviewerUserId());
        assertEquals(now, created.reviewedAt());
        verify(events, never()).save(any(Notification.class));
        verify(inbox, never()).saveAll(any());
        assertTrue(pushed.isEmpty());
    }

    @Test
    @DisplayName("customerLiaisonResultPushesAuthorOnly")
    void customerLiaisonResultPushesAuthorOnly() {
        Liaison liaison = liaison(202L, 7L, 9L);
        ReflectionTestUtils.setField(liaison, "status", com.pandora.server.schema.LiaisonStatus.APPROVED);
        Notification request = Notification.customerLiaisonRequest(202L, "客户对接记录", 7L, "作者",
                now.minusSeconds(60), "请求");
        ReflectionTestUtils.setField(request, "id", 302L);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "CUSTOMER_LIAISON", 202L, 0L,
                NotificationEventType.CUSTOMER_LIAISON_REQUESTED)).thenReturn(Optional.of(request));
        when(facts.findFresh(7L)).thenReturn(Optional.of(new UserFact(7L, Role.EMPLOYEE)));
        when(customerAccess.canView(any(UserFact.class), org.mockito.ArgumentMatchers.eq(9L)))
                .thenReturn(true);
        saveAs(303L);
        NotificationOperations operations = liaisonOperations(pushed::add);

        operations.customerLiaisonReviewed(liaison, 13L, true, "同意");
        commit();

        assertEquals(1, pushed.size());
        assertEquals(7L, pushed.get(0).recipientUserId());
        assertEquals(303L, pushed.get(0).notificationId());
        assertEquals(com.pandora.server.schema.NotificationResolution.APPROVED,
                request.getResolutionState());
    }

    @Test
    @DisplayName("authorWhoLostCustomerAccessGetsNoResultPush")
    void authorWhoLostCustomerAccessGetsNoResultPush() {
        Liaison liaison = liaison(204L, 7L, 9L);
        ReflectionTestUtils.setField(liaison, "status", com.pandora.server.schema.LiaisonStatus.APPROVED);
        Notification request = Notification.customerLiaisonRequest(204L, "客户对接记录", 7L, "作者",
                now.minusSeconds(60), "请求");
        ReflectionTestUtils.setField(request, "id", 304L);
        when(events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "CUSTOMER_LIAISON", 204L, 0L,
                NotificationEventType.CUSTOMER_LIAISON_REQUESTED)).thenReturn(Optional.of(request));
        when(facts.findFresh(7L)).thenReturn(Optional.of(new UserFact(7L, Role.EMPLOYEE)));
        when(customerAccess.canView(any(UserFact.class), org.mockito.ArgumentMatchers.eq(9L)))
                .thenReturn(false);
        saveAs(305L);
        NotificationOperations operations = liaisonOperations(pushed::add);

        operations.customerLiaisonReviewed(liaison, 13L, true, null);
        commit();

        assertTrue(pushed.isEmpty());
        verify(inbox).saveAll(java.util.List.of());
    }

    @Test
    @DisplayName("customerLiaisonRollbackReplayRefreshDoesNotPush")
    void customerLiaisonRollbackReplayRefreshDoesNotPush() {
        NotificationOperations operations = liaisonOperations(pushed::add);
        saveAs(304L);
        when(facts.idsWithRoles(java.util.Set.of(Role.FOUNDER))).thenReturn(java.util.Set.of(1L));
        active(1);
        when(customerAccess.canManage(any(UserFact.class))).thenReturn(true);

        operations.customerLiaisonRequested(liaison(203L, 7L, 9L), 7L);
        rollback();
        assertTrue(pushed.isEmpty(), "回滚后 after-commit 不执行");
    }

    @Test
    @DisplayName("推送有界队列饱和时丢弃提示而不阻塞业务")
    void 推送有界队列饱和时丢弃提示而不阻塞业务() {
        NotificationPushScheduler scheduler = new NotificationPushScheduler(
                message -> {
                    throw new AssertionError("饱和队列不应执行端口");
                },
                command -> {
                    throw new java.util.concurrent.RejectedExecutionException("saturated");
                });
        Notification event = new Notification(
                NotificationEventType.TASK_REVIEW_REQUESTED, task(), 5, "creator", now, null);
        ReflectionTestUtils.setField(event, "id", 101L);

        scheduler.scheduleAfterCommit(event, List.of(1L));
        commit();

        // 饱和时明确丢弃并记录：不向业务线程抛异常、不无限排队。
        assertTrue(pushed.isEmpty());
    }

    @Test
    @DisplayName("没有事务上下文时不伪造提交语义")
    void 没有事务上下文时不伪造提交语义() {
        TransactionSynchronizationManager.clearSynchronization();
        TransactionSynchronizationManager.setActualTransactionActive(false);
        NotificationPushScheduler scheduler = new NotificationPushScheduler(pushed::add, Runnable::run);
        Notification event = new Notification(
                NotificationEventType.TASK_REVIEW_REQUESTED, task(), 5, "creator", now, null);
        ReflectionTestUtils.setField(event, "id", 101L);

        scheduler.scheduleAfterCommit(event, List.of(1L));

        assertTrue(pushed.isEmpty());
    }
}
