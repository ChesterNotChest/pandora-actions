package com.pandora.server.services.NotificationModule;

import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.schema.Liaison;
import com.pandora.server.repositories.TaskRepository.TaskHandoverRepository;
import com.pandora.server.schema.TaskHandoverRequest;
import org.springframework.beans.factory.annotation.Autowired;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import org.springframework.stereotype.Component;

import java.util.LinkedHashSet;
import java.util.Optional;
import java.util.Set;

/**
 * 通知收件资格的唯一派生点：读取过滤与修正补齐共用同一判定，杜绝两套口径。
 *
 * <p>两步判定（先权限后细筛）：
 * <ol>
 *   <li>纯资源权限判断——收件人当前在职且可查看目标（经 {@link TargetAccess}，
 *       覆盖任务/日志停用与归档，仅普通资源权限，无归档专用放行）。</li>
 *   <li>按事件类型细筛候选——请求只取当前唯一审核人（B 的
 *       {@link TaskReviewerResolver}，本组件不另写审核树）；结果取当前任务负责人
 *       与有效关联人；任务评论取当前负责人、有效关联人与历史评论者；日志评论取
 *       日志创建人与历史评论者。新增关联与历史内容更新的时点候选不可重算，
 *       以本人未删除收件关系本身为历史候选凭据。</li>
 * </ol>
 *
 * <p>最终资格还须同时核验本人未删除收件关系——该核验由调用方的查询/加载完成，
 * 本组件不重复判定成员资格。归档任务不进入自动处理，不触发任何归档专用 getter。
 */
@Component
public class NotificationDeliveryRules {
    private TaskHandoverRepository handovers;
    @Autowired
    public void setHandovers(TaskHandoverRepository handovers) { this.handovers = handovers; }

    private boolean currentHandover(Notification event, Task task) {
        if (event.getEventType() != NotificationEventType.TASK_HANDOVER_REQUESTED) return true;
        return event.getResolutionState() == com.pandora.server.schema.NotificationResolution.OPEN
                && handovers != null && handovers.findByTaskIdAndStatus(task.getId(), TaskHandoverRequest.Status.PENDING)
                .filter(h -> h.getId().equals(event.getHandoverRequestId())
                        && h.getApplicantId().equals(task.getResponsibleUserId())).isPresent();
    }

    private final UserFactsPort facts;
    private final TaskPermission permissions;
    private final TargetAccess targetAccess;
    private final TaskRepository tasks;
    private final TaskUserRepository associations;
    private final JournalRepository journals;
    private final CommentRepository comments;
    private final CustomerLiaisonRepository liaisons;
    private final CustomerOperations customers;

    /** 兼容既有任务/评论测试；生产装配使用下方完整构造器。 */
    public NotificationDeliveryRules(UserFactsPort facts, TaskPermission permissions,
                                     TargetAccess targetAccess, TaskRepository tasks,
                                     TaskUserRepository associations, JournalRepository journals,
                                     CommentRepository comments) {
        this(facts, permissions, targetAccess, tasks, associations, journals, comments, null, null);
    }

    @Autowired
    public NotificationDeliveryRules(UserFactsPort facts, TaskPermission permissions,
                                     TargetAccess targetAccess, TaskRepository tasks,
                                     TaskUserRepository associations, JournalRepository journals,
                                     CommentRepository comments, CustomerLiaisonRepository liaisons,
                                     CustomerOperations customers) {
        this.facts = facts;
        this.permissions = permissions;
        this.targetAccess = targetAccess;
        this.tasks = tasks;
        this.associations = associations;
        this.journals = journals;
        this.comments = comments;
        this.liaisons = liaisons;
        this.customers = customers;
    }

    /**
     * 开放请求的唯一当前审核人候选；非请求事件或目标不存在时为空。
     *
     * <p>修正编排不得遍历全部职位用户再逐个用 {@link #deliverable} 筛。请求候选
     * 由 B 的 {@link TaskPermission#currentReviewer} 权威解析直接给出，调用方仍须
     * 再用 {@link #deliverable} 完成资源查看与事件细筛确认。
     */
    public Set<Long> requestCandidateIds(Notification event) {
        return currentRequestReviewer(event).map(Set::of).orElse(Set.of());
    }

    /** 开放请求只有一个当前审核人；最终投递仍由 deliverable 校验。 */
    public Optional<Long> currentRequestReviewer(Notification event) {
        if (event == null || event.getEventType() == null || !event.getEventType().request()
                || !TargetType.TASK.name().equals(event.getTargetType())) {
            return Optional.empty();
        }
        return tasks.findById(event.getTargetId()).filter(task -> currentHandover(event, task)).flatMap(permissions::currentReviewer);
    }

    /** 第一步加第二步的完整判定；不校验收件关系成员资格（调用方负责）。 */
    public boolean deliverable(long user, Notification event) {
        Optional<com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact> actor = facts.findFresh(user);
        if (actor.isEmpty()) {
            return false;
        }
        TargetType type = TargetType.valueOf(event.getTargetType());
        long targetId = event.getTargetId();
        NotificationEventType eventType = event.getEventType();

        // 第一步：纯资源查看权限。委托共享目标访问，通知层不复制权限矩阵。
        if (!targetAccess.canView(actor.get(), type, targetId)) {
            return false;
        }

        // 第二步：按事件类型做纯相关性细筛；细筛不授予资源权限。
        if (type == TargetType.CUSTOMER_LIAISON) {
            Liaison liaison = liaisons == null ? null : liaisons.findById(targetId).orElse(null);
            if (liaison == null || customers == null) return false;
            if (eventType == NotificationEventType.CUSTOMER_LIAISON_REQUESTED) {
                // 请求候选只认当前在职且 cust edit=mng 的创始人；处理后仍可见。
                return customers.canManage(actor.get());
            }
            if (eventType == NotificationEventType.CUSTOMER_LIAISON_APPROVED
                    || eventType == NotificationEventType.CUSTOMER_LIAISON_REJECTED) {
                return liaison.getAuthorUserId() == user;
            }
            return false;
        }
        if (eventType.request()) {
            Task task = type == TargetType.TASK
                    ? tasks.findById(targetId).orElse(null) : null;
            // 请求只认当前唯一审核人；审核资格由 B 的解析器只读给出，不猜历史创建人。
            return task != null && currentHandover(event, task) && permissions.currentReviewer(task)
                    .filter(reviewer -> reviewer == user).isPresent();
        }
        // 评论不可用（已删除或历史停用）时目标内容不可达，资格不成立。
        if (event.getCommentId() != null && !comments.contains(type, targetId, event.getCommentId())) {
            return false;
        }
        if (eventType == NotificationEventType.TASK_ASSIGNED
                || eventType == NotificationEventType.TASK_CONTENT_UPDATED) {
            // 时点候选不可重算：本人未删除关系即历史候选凭据（发布时的本次合同已含作者排除）。
            return true;
        }
        if (eventType == NotificationEventType.TASK_COMMENT_CREATED
                || eventType == NotificationEventType.JOURNAL_COMMENT_CREATED) {
            // 查看型评论沿用作者排除合同：本次评论作者不是自己评论事件的收件候选。
            if (event.getActorId() == user) {
                return false;
            }
            return belongsToCommentCandidates(user, type, targetId);
        }
        // 结果四类：候选只有当前负责人 ∪ 有效关联人，不含评论参与者，也不排除实际操作者。
        return belongsToResultCandidates(user, type, targetId);
    }

    /** 任务评论候选：当前负责人 ∪ 有效关联人 ∪ 任务评论作者；日志评论候选：日志创建人 ∪ 日志评论作者。 */
    private boolean belongsToCommentCandidates(long user, TargetType type, long targetId) {
        Set<Long> candidates = new LinkedHashSet<>(comments.participantIds(type, targetId));
        if (type == TargetType.TASK) {
            Task task = tasks.findById(targetId).orElse(null);
            if (task == null) {
                return false;
            }
            addTaskCandidates(task, candidates);
        } else {
            Journal journal = journals.find(targetId).orElse(null);
            if (journal == null) {
                return false;
            }
            candidates.add(journal.getCreatorId());
        }
        return candidates.contains(user);
    }

    /** 结果候选：当前任务负责人 ∪ 有效关联人（评论参与者不是结果候选）。 */
    private boolean belongsToResultCandidates(long user, TargetType type, long targetId) {
        if (type != TargetType.TASK) {
            return false;
        }
        Task task = tasks.findById(targetId).orElse(null);
        if (task == null) {
            return false;
        }
        Set<Long> candidates = new LinkedHashSet<>();
        addTaskCandidates(task, candidates);
        return candidates.contains(user);
    }

    /** 当前负责人 ∪ 有效关联人；负责人为空时不猜人。 */
    private void addTaskCandidates(Task task, Set<Long> candidates) {
        if (task.getResponsibleUserId() != null) {
            candidates.add(task.getResponsibleUserId());
        }
        associations.findByTaskIdAndDisabledFalseOrderByIdAsc(task.getId())
                .forEach(relation -> candidates.add(relation.getUserId()));
    }
}
