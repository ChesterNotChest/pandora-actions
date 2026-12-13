package com.pandora.server.tests.NotificationTest;

import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.NotificationModule.NotificationPushMessage;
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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * 请求推送不扩大候选：部门老总/创始人即使可查看，也不因层级或角色进入请求收件人；
 * 管理员任务同样只投当前唯一审核人，不自动广播给创始人。
 *
 * <p>当前唯一审核人的组织树解析由 `TaskPermission` 自身测试覆盖；本测试锁定
 * `NotificationOperations` 只消费该唯一结果、不自行扩展候选人。
 */
public class NotificationHierarchyCandidateTest {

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
        when(events.save(any())).thenAnswer(invocation -> {
            com.pandora.server.schema.Notification saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", 201L);
            return saved;
        });
    }

    @AfterEach
    void closeTransaction() {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.clearSynchronization();
        }
        TransactionSynchronizationManager.setActualTransactionActive(false);
    }

    private Task task(long creator) {
        Task task = Task.create("任务标题", "body", creator, 100, 5L, now, now.plusSeconds(3600),
                TaskStatus.PENDING_REVIEW, now);
        ReflectionTestUtils.setField(task, "id", 71L);
        task.nextNotificationRevision();
        return task;
    }

    private void active(long id, Role role) {
        when(facts.findFresh(id)).thenReturn(Optional.of(new UserFact(id, role)));
        when(targetAccess.canView(new UserFact(id, role), TargetType.TASK, 71L)).thenReturn(true);
    }

    private void publish(Task task, Long reviewer) {
        when(permission.currentReviewer(task)).thenReturn(Optional.ofNullable(reviewer));
        NotificationOperations operations = new NotificationOperations(events, inbox, tasks, associations,
                users, facts, permission,
                new BusinessTime(Clock.fixed(now, ZoneOffset.UTC), ZoneId.of("+08:00")),
                journals, targetAccess, comments, rules, journalAccess,
                new NotificationPushScheduler(pushed::add, Runnable::run));
        operations.publishTaskEvent(task, NotificationEventType.TASK_REVIEW_REQUESTED, task.getCreatorId(), null);
        for (TransactionSynchronization synchronization :
                TransactionSynchronizationManager.getSynchronizations()) {
            synchronization.afterCommit();
        }
    }

    @Test
    @DisplayName("departmentHeadAndFounderDoNotReceiveEmployeeRequest")
    void departmentHeadAndFounderDoNotReceiveEmployeeRequest() {
        Task task = task(5L);
        active(11L, Role.TEAM_LEAD);
        active(12L, Role.DEPARTMENT_HEAD);
        active(13L, Role.FOUNDER);
        publish(task, 11L);

        assertEquals(1, pushed.size(), "只允许当前唯一审核人进入请求推送");
        assertEquals(11L, pushed.get(0).recipientUserId());
        assertTrue(pushed.stream().noneMatch(message -> message.recipientUserId() == 12L));
        assertTrue(pushed.stream().noneMatch(message -> message.recipientUserId() == 13L));
    }

    @Test
    @DisplayName("founderDoesNotReceiveAdminTaskRequest")
    void founderDoesNotReceiveAdminTaskRequest() {
        Task task = task(21L);
        active(21L, Role.ADMIN);
        active(13L, Role.FOUNDER);
        publish(task, 21L);

        assertEquals(1, pushed.size());
        assertEquals(21L, pushed.get(0).recipientUserId());
        assertTrue(pushed.stream().noneMatch(message -> message.recipientUserId() == 13L),
                "创始人可查看不等于成为管理员任务的请求收件人");
    }
}
