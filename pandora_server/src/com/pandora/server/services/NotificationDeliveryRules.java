package com.pandora.server.services;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.CommentRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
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
 *       覆盖任务/日志停用与归档，仅普通资源权限，无归档专用放行）；请求类事件另须
 *       当前审核资格。</li>
 *   <li>按事件类型细筛候选——请求取当前符合审核规则者；结果取任务创建者与有效关联人；
 *       任务评论取创建者、有效关联人与有效评论作者；日志评论取日志创建者与有效评论作者。
 *       新增关联与历史内容更新的时点候选不可重算，以本人未删除收件关系本身为历史候选凭据。</li>
 * </ol>
 *
 * <p>最终资格还须同时核验本人未删除收件关系——该核验由调用方的查询/加载完成，
 * 本组件不重复判定成员资格。归档任务不进入自动处理，不触发任何归档专用 getter。
 */
@Component
public class NotificationDeliveryRules {

    private final UserFactsPort facts;
    private final TaskPermission permissions;
    private final TargetAccess targetAccess;
    private final TaskRepository tasks;
    private final TaskUserRepository associations;
    private final JournalRepository journals;
    private final CommentRepository comments;

    public NotificationDeliveryRules(UserFactsPort facts, TaskPermission permissions,
                                     TargetAccess targetAccess, TaskRepository tasks,
                                     TaskUserRepository associations, JournalRepository journals,
                                     CommentRepository comments) {
        this.facts = facts;
        this.permissions = permissions;
        this.targetAccess = targetAccess;
        this.tasks = tasks;
        this.associations = associations;
        this.journals = journals;
        this.comments = comments;
    }

    /** 第一步加第二步的完整判定；不校验收件关系成员资格（调用方负责）。 */
    public boolean deliverable(long user, Notification event) {
        Optional<com.pandora.server.services.PermissionEvaluator.UserFact> actor = facts.findFresh(user);
        if (actor.isEmpty()) {
            return false;
        }
        TargetType type = TargetType.valueOf(event.getTargetType());
        long targetId = event.getTargetId();
        if (event.getEventType().request()) {
            Task task = type == TargetType.TASK ? tasks.findByIdAndDisabledFalse(targetId).orElse(null) : null;
            return task != null && permissions.canReview(user, task.getCreatorId())
                    && targetAccess.canView(actor.get(), type, targetId);
        }
        if (!targetAccess.canView(actor.get(), type, targetId)) {
            return false;
        }
        // 评论不可用（已删除或历史停用）时目标内容不可达，资格不成立。
        if (event.getCommentId() != null && !comments.contains(type, targetId, event.getCommentId())) {
            return false;
        }
        if (event.getEventType() == NotificationEventType.TASK_ASSIGNED
                || event.getEventType() == NotificationEventType.TASK_CONTENT_UPDATED) {
            // 时点候选不可重算：本人未删除关系即历史候选凭据。
            return true;
        }
        return belongsToCurrentCandidates(user, type, targetId);
    }

    /** 结果与评论类的当前候选：资源创建者 ∪（任务）有效关联人 ∪ 有效评论作者 ∪（日志）创建者。 */
    private boolean belongsToCurrentCandidates(long user, TargetType type, long targetId) {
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
        return candidates.contains(user);
    }
}
