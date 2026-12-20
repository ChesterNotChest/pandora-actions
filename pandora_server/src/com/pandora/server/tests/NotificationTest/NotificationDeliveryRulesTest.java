package com.pandora.server.tests.NotificationTest;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.schema.Liaison;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.TaskStatus;

/**
 * 第二步事件细筛按事件类型拆分的合同：结果候选不含评论参与者、评论排除本次作者、
 * 时点型事件凭既有关系成立；统一前置为在职 ∧ 目标可查看 ∧ 评论可用。
 */
public class NotificationDeliveryRulesTest {

    private final UserFactsPort facts = mock(UserFactsPort.class);
    private final TaskPermission permissions = mock(TaskPermission.class);
    private final TargetAccess targetAccess = mock(TargetAccess.class);
    private final TaskRepository tasks = mock(TaskRepository.class);
    private final TaskUserRepository associations = mock(TaskUserRepository.class);
    private final JournalRepository journals = mock(JournalRepository.class);
    private final CommentRepository comments = mock(CommentRepository.class);
    private final CustomerLiaisonRepository liaisons = mock(CustomerLiaisonRepository.class);
    private final CustomerOperations customers = mock(CustomerOperations.class);
    private final NotificationDeliveryRules rules =
            new NotificationDeliveryRules(facts, permissions, targetAccess, tasks, associations, journals, comments);
    private final NotificationDeliveryRules customerRules =
            new NotificationDeliveryRules(facts, permissions, targetAccess, tasks, associations,
                    journals, comments, liaisons, customers);

    private static final Instant NOW = Instant.parse("2026-11-22T01:00:00Z");

    private Task task() {
        Task task = Task.create("task", "body", 5L, 1, 5L, NOW, NOW.plusSeconds(3600),
                com.pandora.server.schema.TaskStatus.PENDING_REVIEW, NOW);
        ReflectionTestUtils.setField(task, "id", 71L);
        return task;
    }

    private void active(long user) {
        when(facts.findFresh(user)).thenReturn(Optional.of(new UserFact(user, Role.EMPLOYEE)));
    }

    private void visibleTask() {
        when(tasks.findById(71L)).thenReturn(Optional.of(task()));
        when(associations.findByTaskIdAndDisabledFalseOrderByIdAsc(71L)).thenReturn(List.of(TaskUser.create(71L, 6L)));
    }

    private Notification resultEvent() {
        return new Notification(NotificationEventType.TASK_REVIEW_APPROVED, "TASK", 71L, "task", 1L,
                7L, "editor", NOW, null, "summary");
    }

    private Notification commentEvent() {
        return new Notification(NotificationEventType.TASK_COMMENT_CREATED, "TASK", 71L, "task", 1L,
                7L, "commenter", NOW, 55L, "summary");
    }

    @Test void openRequestCandidateUsesCurrentReviewerAndSkipsMissingTask() {
        Task task = task();
        Notification request = new Notification(NotificationEventType.TASK_REVIEW_REQUESTED,
                "TASK", 71L, "task", 1L, 7L, "editor", NOW, null, "summary");
        when(tasks.findById(71L)).thenReturn(Optional.of(task));
        when(permissions.currentReviewer(task)).thenReturn(Optional.of(9L));
        org.junit.jupiter.api.Assertions.assertEquals(Optional.of(9L), rules.currentRequestReviewer(request));
        when(tasks.findById(71L)).thenReturn(Optional.empty());
        assertTrue(rules.currentRequestReviewer(request).isEmpty());
        assertTrue(rules.currentRequestReviewer(resultEvent()).isEmpty());
    }

    @Test void resultCandidatesExcludeCommentOnlyParticipants() {
        active(7L);
        when(targetAccess.canView(new UserFact(7L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        visibleTask();
        when(comments.participantIds(TargetType.TASK, 71L)).thenReturn(Set.of(7L, 8L));

        // 仅评论者（非创建者、非有效关联人）不是结果候选，即使其对评论事件是候选。
        assertFalse(rules.deliverable(7L, resultEvent()));
        // 仅评论者 8L 同样不是结果候选。
        active(8L);
        when(targetAccess.canView(new UserFact(8L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        assertFalse(rules.deliverable(8L, resultEvent()));
        // 创建者（自审实际操作者，actor=7L）与有效关联人是结果候选：结果不排除作者。
        active(5L);
        when(targetAccess.canView(new UserFact(5L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        active(6L);
        when(targetAccess.canView(new UserFact(6L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        assertTrue(rules.deliverable(5L, resultEvent()));
        assertTrue(rules.deliverable(6L, resultEvent()));
    }

    @Test void commentEventsExcludeAuthorAndKeepCreatorAssociatesAndParticipants() {
        active(7L);
        when(targetAccess.canView(new UserFact(7L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        active(5L);
        when(targetAccess.canView(new UserFact(5L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        active(6L);
        when(targetAccess.canView(new UserFact(6L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        active(8L);
        when(targetAccess.canView(new UserFact(8L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        visibleTask();
        when(comments.contains(TargetType.TASK, 71L, 55L)).thenReturn(true);
        when(comments.participantIds(TargetType.TASK, 71L)).thenReturn(Set.of(7L, 8L));

        // 本次评论作者不是自己评论事件的候选。
        assertFalse(rules.deliverable(7L, commentEvent()));
        // 历史评论作者、有效关联人与创建者是候选。
        assertTrue(rules.deliverable(8L, commentEvent()));
        assertTrue(rules.deliverable(6L, commentEvent()));
        assertTrue(rules.deliverable(5L, commentEvent()));
    }

    @Test void commentUnavailableDeniesReading() {
        active(5L);
        when(targetAccess.canView(new UserFact(5L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);
        when(comments.contains(TargetType.TASK, 71L, 55L)).thenReturn(false);

        assertFalse(rules.deliverable(5L, commentEvent()));
    }

    @Test void timePointEventsKeepRelationAsHistoricalCredential() {
        Notification assigned = new Notification(NotificationEventType.TASK_ASSIGNED, "TASK", 71L, "task", 1L,
                5L, "editor", NOW, null, "summary");
        active(6L);
        when(targetAccess.canView(new UserFact(6L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(true);

        // 时点候选不可重算：派生不做候选判定，既有未删除关系（调用方核验）即历史凭据。
        assertTrue(rules.deliverable(6L, assigned));
    }

    @Test void customerLiaisonRequestOnlyCurrentFounderAndResultOnlyAuthor() {
        Liaison pending = Liaison.pending(71L, 7L, NOW.minusSeconds(60), "待审");
        ReflectionTestUtils.setField(pending, "id", 301L);
        Notification request = Notification.customerLiaisonRequest(301L, "客户对接记录",
                7L, "作者", NOW.minusSeconds(60), "请求");
        Notification result = Notification.customerLiaisonResult(
                NotificationEventType.CUSTOMER_LIAISON_APPROVED, 301L, "客户对接记录",
                13L, "创始人", NOW, 401L, "通过");
        UserFact founder = new UserFact(13L, Role.FOUNDER);
        UserFact author = new UserFact(7L, Role.EMPLOYEE);
        active(13L);
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        active(7L);
        when(targetAccess.canView(any(UserFact.class), any(TargetType.class), anyLong()))
                .thenReturn(true);
        when(liaisons.findById(301L)).thenReturn(Optional.of(pending));
        when(customers.canManage(founder)).thenReturn(true);

        assertTrue(customerRules.deliverable(13L, request));
        assertFalse(customerRules.deliverable(7L, request));
        assertTrue(customerRules.deliverable(7L, result));
        assertFalse(customerRules.deliverable(13L, result));

        // 处理后请求对当前创始人仍可见，只是 canProcess 由 render 判定。
        pending.review(13L, NOW, true, null);
        assertTrue(customerRules.deliverable(13L, request));
    }

    @Test void customerEditEligibilityChangeAndCandidateIntegrity() {
        UserFact founder = new UserFact(13L, Role.FOUNDER);
        Liaison pending = Liaison.pending(71L, 7L, NOW.minusSeconds(60), "待审");
        ReflectionTestUtils.setField(pending, "id", 302L);
        Notification request = Notification.customerLiaisonRequest(302L, "客户对接记录",
                7L, "作者", NOW, "请求");
        active(13L);
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        when(targetAccess.canView(any(UserFact.class), eq(TargetType.CUSTOMER_LIAISON), eq(302L)))
                .thenReturn(true);
        when(liaisons.findById(302L)).thenReturn(Optional.of(pending));
        when(customers.canManage(founder)).thenReturn(true);
        assertTrue(customerRules.deliverable(13L, request));

        when(customers.canManage(founder)).thenReturn(false);
        assertFalse(customerRules.deliverable(13L, request));
    }

    @Test void liaisonFineFilterWithoutViewExpansion() {
        UserFact employee = new UserFact(7L, Role.EMPLOYEE);
        Liaison pending = Liaison.pending(71L, 6L, NOW.minusSeconds(60), "待审");
        ReflectionTestUtils.setField(pending, "id", 303L);
        Notification request = Notification.customerLiaisonRequest(303L, "客户对接记录",
                6L, "作者", NOW, "请求");
        active(7L);
        when(liaisons.findById(303L)).thenReturn(Optional.of(pending));
        when(customers.canManage(employee)).thenReturn(false);
        when(targetAccess.canView(employee, TargetType.CUSTOMER_LIAISON, 303L)).thenReturn(true);
        assertFalse(customerRules.deliverable(7L, request),
                "仅有客户查看权不扩大为对接审核请求收件人");
        UserFact founder = new UserFact(13L, Role.FOUNDER);
        active(13L);
        when(facts.findFresh(13L)).thenReturn(Optional.of(founder));
        when(customers.canManage(founder)).thenReturn(true);
        when(targetAccess.canView(founder, TargetType.CUSTOMER_LIAISON, 303L)).thenReturn(false);
        assertFalse(customerRules.deliverable(13L, request),
                "审核资格不能跳过目标查看权");
        when(targetAccess.canView(founder, TargetType.CUSTOMER_LIAISON, 303L)).thenReturn(true);
        assertTrue(customerRules.deliverable(13L, request));
        when(facts.findFresh(13L)).thenReturn(Optional.empty());
        assertFalse(customerRules.deliverable(13L, request));
    }

    @Test void liaisonRequestOnlyAllEligibleFounders() {
        Liaison pending = Liaison.pending(71L, 7L, NOW.minusSeconds(60), "待审");
        ReflectionTestUtils.setField(pending, "id", 304L);
        Notification request = Notification.customerLiaisonRequest(304L, "客户对接记录",
                7L, "作者", NOW, "请求");
        for (long id : List.of(13L, 14L)) {
            UserFact founder = new UserFact(id, Role.FOUNDER);
            active(id);
            when(facts.findFresh(id)).thenReturn(Optional.of(founder));
            when(customers.canManage(founder)).thenReturn(true);
            when(targetAccess.canView(founder, TargetType.CUSTOMER_LIAISON, 304L)).thenReturn(true);
        }
        when(liaisons.findById(304L)).thenReturn(Optional.of(pending));
        assertTrue(customerRules.deliverable(13L, request));
        assertTrue(customerRules.deliverable(14L, request));
        assertFalse(customerRules.deliverable(7L, request));
    }

    @Test void liaisonResultOnlyAuthor() {
        UserFact author = new UserFact(7L, Role.EMPLOYEE);
        Liaison approved = Liaison.approvedByFounder(71L, 7L, NOW.minusSeconds(60), "正文", NOW);
        ReflectionTestUtils.setField(approved, "id", 305L);
        Notification result = Notification.customerLiaisonResult(
                NotificationEventType.CUSTOMER_LIAISON_APPROVED, 305L, "客户对接记录",
                13L, "创始人", NOW, 901L, "通过");
        active(7L);
        when(facts.findFresh(7L)).thenReturn(Optional.of(author));
        when(liaisons.findById(305L)).thenReturn(Optional.of(approved));
        when(targetAccess.canView(author, TargetType.CUSTOMER_LIAISON, 305L)).thenReturn(true);
        assertTrue(customerRules.deliverable(7L, result));
        assertFalse(customerRules.deliverable(13L, result));
    }

    @Test void customerLiaisonTargetUnavailableIsDenied() {
        when(targetAccess.canView(any(UserFact.class), any(TargetType.class), anyLong()))
                .thenReturn(false);
        Notification request = Notification.customerLiaisonRequest(301L, "客户对接记录",
                7L, "作者", NOW, "请求");
        assertFalse(customerRules.deliverable(13L, request));
    }

    @Test void departedOrBlindRecipientsAreDenied() {
        // 不在职：事实缺失即拒绝。
        when(facts.findFresh(9L)).thenReturn(Optional.empty());
        assertFalse(rules.deliverable(9L, resultEvent()));
        // 在职但无目标查看权：第一阶段即拒绝。
        active(9L);
        when(targetAccess.canView(new UserFact(9L, Role.EMPLOYEE), TargetType.TASK, 71L)).thenReturn(false);
        assertFalse(rules.deliverable(9L, resultEvent()));
        assertFalse(rules.deliverable(9L, commentEvent()));
    }

    @Test void readBatchTaskViewScopeResolvesActorOnce() {
        var scope = com.pandora.server.services.TaskModule.TaskPermission.TaskViewScope.all(2L);
        var resolution = new com.pandora.server.services.TaskModule.TaskPermission.TaskViewResolution(
                com.pandora.server.schema.PermissionCriterion.hie, scope);
        when(permissions.viewScopeWithCriterion(2L)).thenReturn(resolution);
        var batch = rules.beginRead(new UserFact(2L, Role.EMPLOYEE));
        org.junit.jupiter.api.Assertions.assertEquals(scope, batch.taskViewScope());
        org.junit.jupiter.api.Assertions.assertEquals(scope, batch.taskViewScope());
        verify(permissions).viewScopeWithCriterion(2L);
        verify(permissions, never()).viewCriterion(anyLong());
        verify(permissions, never()).viewScope(anyLong());
        verify(permissions, never()).viewScope(anyLong(),
                any(com.pandora.server.schema.PermissionCriterion.class));
    }
}
