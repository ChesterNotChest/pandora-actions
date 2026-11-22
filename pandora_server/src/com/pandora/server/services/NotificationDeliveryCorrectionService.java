package com.pandora.server.services;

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
import com.pandora.server.schema.TargetType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * 通知收件关系修正编排的唯一写入口，位于「负责人顺延 → 审核资格重算 → 收件关系刷新」
 * 的末位；负责人顺延与审核资格重算不在通知模块实现，由调用方编排完成后再进入本入口。
 *
 * <p>语义：为当前合格者补齐缺失的收件关系（insert-if-absent，投递时间取刷新时刻、
 * 已读为空）。收件资格由 {@link NotificationDeliveryRules} 派生，本入口不维护第二套规则。
 * 失权不在此改写任何数据——资格失效由读取派生过滤表达；已个人删除的关系不复活；
 * 已读时间、个人删除标记与共享处理状态不改写；不产生新通知事件、不改请求轮次；
 * 归档（停用）目标跳过；不在职人员跳过。公共发布及其重试、处理动作均不走本入口。
 */
@Service
public class NotificationDeliveryCorrectionService {

    private static final Set<NotificationEventType> REQUEST_TYPES = Set.of(
            NotificationEventType.TASK_REVIEW_REQUESTED, NotificationEventType.TASK_CLOSE_REQUESTED);

    /** 时点型候选不可重算：只保留既有关系，刷新不为其补投新关系。 */
    private static final Set<NotificationEventType> TIME_POINT_TYPES = Set.of(
            NotificationEventType.TASK_ASSIGNED, NotificationEventType.TASK_CONTENT_UPDATED);

    private final NotificationUserRepository inbox;
    private final NotificationRepository events;
    private final TaskRepository tasks;
    private final TaskUserRepository taskUsers;
    private final JournalRepository journals;
    private final CommentRepository comments;
    private final UserFactsPort facts;
    private final BusinessTime clock;
    private final NotificationDeliveryRules rules;

    public NotificationDeliveryCorrectionService(NotificationUserRepository inbox,
                                                 NotificationRepository events,
                                                 TaskRepository tasks,
                                                 TaskUserRepository taskUsers,
                                                 JournalRepository journals,
                                                 CommentRepository comments,
                                                 UserFactsPort facts,
                                                 BusinessTime clock,
                                                 NotificationDeliveryRules rules) {
        this.inbox = inbox;
        this.events = events;
        this.tasks = tasks;
        this.taskUsers = taskUsers;
        this.journals = journals;
        this.comments = comments;
        this.facts = facts;
        this.clock = clock;
        this.rules = rules;
    }

    /** 在当前修正事务内为单个用户补齐缺失收件关系。 */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshForUser(long userId) {
        if (userId <= 0) {
            throw new IllegalArgumentException("用户标识无效");
        }
        refreshForUsers(List.of(userId));
    }

    /**
     * 在当前修正事务内为一批用户补齐，供组织停用等批量触发使用。
     *
     * <p>按用户去重；不在职用户跳过（不为其建立新关系，其既有关系由读取派生过滤）。
     * 补齐范围：① 当前开放的请求类事件（覆盖新获得审核资格者）；② 用户为创建者、
     * 有效关联人或有效评论作者的目标的全部历史事件（覆盖新关联人、新评论作者与资格恢复者）。
     * 时点型事件（TASK_ASSIGNED / TASK_CONTENT_UPDATED）不补投新关系，只保留既有关系。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshForUsers(Collection<Long> userIds) {
        Set<Long> distinct = new LinkedHashSet<>();
        if (userIds != null) {
            userIds.stream().filter(id -> id != null && id > 0).forEach(distinct::add);
        }
        for (Long userId : distinct) {
            if (facts.findFresh(userId).isEmpty()) {
                continue;
            }
            backfillOpenRequests(userId);
            backfillRelatedTargets(userId);
        }
    }

    /** 开放请求数量有界；资格判定复用统一谓词（含归档跳过与审核资格）。 */
    private void backfillOpenRequests(long userId) {
        for (Notification event : events.findOpenByEventTypes(REQUEST_TYPES)) {
            if (rules.deliverable(userId, event)) {
                insertIfAbsent(event.getId(), userId);
            }
        }
    }

    /**
     * 全部开放请求事件的当前合格者补齐：与发布同一候选枚举（在职 ∧ canReview ∧ canView），
     * 为因人事变化新获得审核资格者建立缺失关系。规模受开放请求数与用户数约束，
     * 不做全库历史重算；唯一审核人解析依赖 B 端口，落地前沿用发布候选合同。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshOpenRequestsForCurrentEligible() {
        for (Notification event : events.findOpenByEventTypes(REQUEST_TYPES)) {
            for (long candidate : facts.idsWithRoles(java.util.EnumSet.allOf(com.pandora.server.schema.Role.class))) {
                if (rules.deliverable(candidate, event)) {
                    insertIfAbsent(event.getId(), candidate);
                }
            }
        }
    }

    /**
     * 任务创建/实际变更/关联/标签/状态变化写命令经统一修正端口触达的任务级刷新：
     * 只重算本任务的既有事件（D8 可定位受影响任务集合，不做全库重算），
     * 时点型事件不补投；归档（停用）目标与不在职人员跳过。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshForTask(long taskId, Collection<Long> userIds) {
        if (taskId <= 0) {
            throw new IllegalArgumentException("任务标识无效");
        }
        if (tasks.findByIdAndDisabledFalse(taskId).isEmpty()) {
            return;
        }
        Set<Long> distinct = new LinkedHashSet<>();
        if (userIds != null) {
            userIds.stream().filter(id -> id != null && id > 0).forEach(distinct::add);
        }
        for (Long userId : distinct) {
            if (facts.findFresh(userId).isEmpty()) {
                continue;
            }
            for (Notification event : events.findByTarget(TargetType.TASK.name(), taskId)) {
                NotificationEventType eventType = event.getEventType();
                if (eventType != null && TIME_POINT_TYPES.contains(eventType)) {
                    continue;
                }
                if (rules.deliverable(userId, event)) {
                    insertIfAbsent(event.getId(), userId);
                }
            }
        }
    }

    private void backfillRelatedTargets(long userId) {
        Set<Long> taskIds = new LinkedHashSet<>();
        taskIds.addAll(tasks.findActiveIdsByCreatorId(userId));
        taskUsers.findByUserIdAndDisabledFalseOrderByIdAsc(userId)
                .forEach(relation -> taskIds.add(relation.getTaskId()));
        taskIds.addAll(comments.targetIdsByAuthor(TargetType.TASK, userId));
        for (Long taskId : taskIds) {
            for (Notification event : events.findByTarget(TargetType.TASK.name(), taskId)) {
                NotificationEventType eventType = event.getEventType();
                if (eventType != null && TIME_POINT_TYPES.contains(eventType)) {
                    continue;
                }
                if (rules.deliverable(userId, event)) {
                    insertIfAbsent(event.getId(), userId);
                }
            }
        }
        Set<Long> journalIds = new LinkedHashSet<>(comments.targetIdsByAuthor(TargetType.JOURNAL, userId));
        journalIds.addAll(journals.activeIdsByCreator(userId));
        for (Long journalId : journalIds) {
            for (Notification event : events.findByTarget(TargetType.JOURNAL.name(), journalId)) {
                NotificationEventType journalType = event.getEventType();
                if (journalType != null && TIME_POINT_TYPES.contains(journalType)) {
                    continue;
                }
                if (rules.deliverable(userId, event)) {
                    insertIfAbsent(event.getId(), userId);
                }
            }
        }
    }

    /** 已存在关系（含已个人删除）跳过：不复活、不改写；新行 deliveredAt=刷新时刻、readAt 为空。 */
    private void insertIfAbsent(long notificationId, long user) {
        if (inbox.findByNotificationIdAndUserId(notificationId, user).isPresent()) {
            return;
        }
        Instant at = clock.now();
        inbox.saveAll(List.of(new NotificationUser(notificationId, user, at)));
    }
}
