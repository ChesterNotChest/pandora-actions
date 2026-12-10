package com.pandora.server.services;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;
import com.pandora.server.services.shared.BusinessTime;

import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;

import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationResolution;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.schema.TargetType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * 通知收件关系修正编排的唯一写入口，位于「负责人顺延 → 审核资格重算 → 收件关系刷新」
 * 的末位；负责人顺延与审核资格重算不在通知模块实现，由调用方编排完成后再进入本入口。
 *
 * <p>语义（C SPEC 收窄版）：人事或任务变化只对<b>开放审核/验收请求</b>补建当前合格审核人的
 * 收件关系（insert-if-absent，投递时间取刷新时刻、已读为空）。既有审核/验收结果、任务评论、
 * 日志评论及历史关联事件不因后续资格变化重建收件关系——其历史多对多由发布时刻的候选合同
 * 一次性建立，不再合格者由请求时同源条件排除。失权不在此改写任何数据；已个人删除的关系
 * 不复活；已读时间、个人删除标记与共享处理状态不改写；不产生新通知事件、不改请求轮次；
 * 归档（停用）目标跳过；不在职人员跳过。公共发布及其重试、处理动作均不走本入口。
 */
@Service
public class NotificationDeliveryCorrectionService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;

    private static final Set<NotificationEventType> REQUEST_TYPES = Set.of(
            NotificationEventType.TASK_REVIEW_REQUESTED, NotificationEventType.TASK_CLOSE_REQUESTED,
            NotificationEventType.TASK_HANDOVER_REQUESTED);

    private final NotificationUserRepository inbox;
    private final NotificationRepository events;
    private final TaskRepository tasks;
    private final UserFactsPort facts;
    private final BusinessTime clock;
    private final NotificationDeliveryRules rules;

    public NotificationDeliveryCorrectionService(NotificationUserRepository inbox,
                                                 NotificationRepository events,
                                                 TaskRepository tasks,
                                                 UserFactsPort facts,
                                                 BusinessTime clock,
                                                 NotificationDeliveryRules rules) {
        this.inbox = inbox;
        this.events = events;
        this.tasks = tasks;
        this.facts = facts;
        this.clock = clock;
        this.rules = rules;
    }

    /** 在当前修正事务内为单个用户补齐开放请求的缺失收件关系。 */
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
     * 补齐范围仅限当前开放的请求类事件：后来取得审核资格者对开放请求补建关系；
     * 结果、评论、日志评论与历史关联事件不重建收件关系。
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
     * 每个开放请求仅有一个当前审核人，先解析该候选，再沿用统一可投递判定。
     * 仍遍历全部开放请求：组织变化可能改变变动人员之外的审核人。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshOpenRequestsForCurrentEligible() {
        for (Notification event : events.findOpenByEventTypes(REQUEST_TYPES)) {
            rules.currentRequestReviewer(event).ifPresent(candidate -> {
                if (rules.deliverable(candidate, event)) {
                    insertIfAbsent(event.getId(), candidate);
                }
            });
        }
    }

    /**
     * 任务创建/实际变更/关联/标签/状态变化写命令经统一修正端口触达的任务级刷新：
     * 仅对本任务的开放请求事件按当前合格候选补建关系（D8 可定位受影响任务集合，
     * 不做全库重算）；结果、评论与历史关联事件不重建关系；归档（停用）目标跳过。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshForTask(long taskId) {
        if (taskId <= 0) {
            throw new IllegalArgumentException("任务标识无效");
        }
        if (tasks.findById(taskId).isEmpty()) {
            return;
        }
        for (Notification event : events.findByTarget(TargetType.TASK.name(), taskId)) {
            NotificationEventType eventType = event.getEventType();
            if (eventType == null || !REQUEST_TYPES.contains(eventType)
                    || event.getResolutionState() != NotificationResolution.OPEN) {
                continue;
            }
            for (long candidate : rules.requestCandidateIds(event)) {
                if (rules.deliverable(candidate, event)) {
                    insertIfAbsent(event.getId(), candidate);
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
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.NOTIFICATIONS);
    }
}
