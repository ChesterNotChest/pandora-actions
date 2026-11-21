package com.pandora.server.services;

import com.pandora.server.repositories.CommentRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.NotificationRepository;
import com.pandora.server.repositories.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.ports.UserFactsPort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;

/**
 * 通知收件关系修正编排的唯一入口。
 *
 * <p>人员在职状态、职位与授权事实、组织归属或任务关联发生实际变化后的修正编排，
 * 在任务关系失效与查看资格重算<b>之后</b>调用本入口，把受影响用户的收件有效标记
 * 按「事件候选 ∩ 当前权限」重判。判定复用权威权限与关系事实（{@link TargetAccess}、
 * {@link TaskPermission}、评论参与者与任务/日志关系仓储），不维护第二套权限规则。
 *
 * <p>边界：
 * <ul>
 *   <li>幂等：值不变不写；重复刷新不产生新的写变化。</li>
 *   <li>不新建、不物理删除收件关系；不改写投递时间、已读时间、个人删除标记
 *       与共享处理结果（{@code standard--backend-data-model-common} 的历史状态保留）。</li>
 *   <li>权限恢复翻回有效不构成补发：不新建关系、不发事件、不改读态。</li>
 *   <li>不改变任务既有状态与审核轮次；处理动作仍经目标任务既有接口。</li>
 *   <li>要求调用方已开启写事务（{@code MANDATORY}），不允许只读事务里的假写。</li>
 * </ul>
 */
@Service
public class NotificationDeliveryCorrectionService {

    private final NotificationUserRepository inbox;
    private final NotificationRepository events;
    private final TaskRepository tasks;
    private final TaskUserRepository associations;
    private final JournalRepository journals;
    private final CommentRepository comments;
    private final UserFactsPort facts;
    private final TaskPermission permissions;
    private final TargetAccess targetAccess;

    public NotificationDeliveryCorrectionService(NotificationUserRepository inbox,
                                                 NotificationRepository events,
                                                 TaskRepository tasks,
                                                 TaskUserRepository associations,
                                                 JournalRepository journals,
                                                 CommentRepository comments,
                                                 UserFactsPort facts,
                                                 TaskPermission permissions,
                                                 TargetAccess targetAccess) {
        this.inbox = inbox;
        this.events = events;
        this.tasks = tasks;
        this.associations = associations;
        this.journals = journals;
        this.comments = comments;
        this.facts = facts;
        this.permissions = permissions;
        this.targetAccess = targetAccess;
    }

    /** 在当前修正事务内重判单个用户的全部未删除收件关系。 */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshForUser(long userId) {
        if (userId <= 0) {
            throw new IllegalArgumentException("用户标识无效");
        }
        refreshForUsers(List.of(userId));
    }

    /**
     * 在当前修正事务内重判一批用户的收件关系，供组织停用等批量触发使用。
     *
     * <p>按用户去重；已删除关系跳过不改写；事件缺失的关系保持现状，不制造判断。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void refreshForUsers(Collection<Long> userIds) {
        Set<Long> distinct = new LinkedHashSet<>();
        if (userIds != null) {
            userIds.stream().filter(id -> id != null && id > 0).forEach(distinct::add);
        }
        if (distinct.isEmpty()) {
            return;
        }
        for (Long userId : distinct) {
            for (NotificationUser relation : inbox.findByUserId(userId)) {
                if (relation.getDeletedAt() != null) {
                    continue;
                }
                Optional<Notification> event = events.findById(relation.getNotificationId());
                if (event.isEmpty()) {
                    continue;
                }
                boolean active = deliverable(userId, event.get());
                if (relation.isDeliveryActive() != active) {
                    relation.setDeliveryActive(active);
                    inbox.saveAll(List.of(relation));
                }
            }
        }
    }

    /**
     * 单条关系的重判：在职 ∧ 目标当前可用可查看 ∧（请求类另须当前审核资格）∧ 属于事件当前候选。
     *
     * <p>候选身份为事件发生时特定人员的类型（新增关联与历史内容更新）只保留历史候选身份，
     * 不因后续关联变化撤销；目标可用性与查看权统一经 {@link TargetAccess}，覆盖任务与日志停用。
     */
    private boolean deliverable(long userId, Notification event) {
        Optional<com.pandora.server.services.PermissionEvaluator.UserFact> actor = facts.findFresh(userId);
        if (actor.isEmpty()) {
            return false;
        }
        TargetType type = TargetType.valueOf(event.getTargetType());
        long targetId = event.getTargetId();
        NotificationEventType eventType = event.getEventType();
        if (eventType.request()) {
            if (type != TargetType.TASK) {
                return false;
            }
            Long creator = tasks.findByIdAndDisabledFalse(targetId).map(Task::getCreatorId).orElse(null);
            return creator != null
                    && permissions.canReview(userId, creator)
                    && targetAccess.canView(actor.get(), type, targetId);
        }
        if (!targetAccess.canView(actor.get(), type, targetId)) {
            return false;
        }
        if (eventType == NotificationEventType.TASK_ASSIGNED
                || eventType == NotificationEventType.TASK_CONTENT_UPDATED) {
            return true;
        }
        return belongsToCurrentCandidates(userId, type, targetId);
    }

    /** 结果类与评论类的当前候选：资源创建者 ∪（任务）有效关联人 ∪ 历史有效评论作者 ∪（日志）创建者。 */
    private boolean belongsToCurrentCandidates(long userId, TargetType type, long targetId) {
        Set<Long> candidates = new LinkedHashSet<>(comments.participantIds(type, targetId));
        if (type == TargetType.TASK) {
            Task task = tasks.findByIdAndDisabledFalse(targetId).orElse(null);
            if (task == null) {
                return false;
            }
            candidates.add(task.getCreatorId());
            associations.findByTaskIdAndDisabledFalseOrderByIdAsc(targetId)
                    .forEach(relation -> candidates.add(relation.getUserId()));
        } else {
            Journal journal = journals.find(targetId).orElse(null);
            if (journal == null) {
                return false;
            }
            candidates.add(journal.getCreatorId());
        }
        return candidates.contains(userId);
    }
}
