package com.pandora.server.services;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.TaskStatus;
import org.springframework.stereotype.Component;

/**
 * 任务被编辑之后的统一重新判定入口：内容、关联人与标签都算编辑。
 *
 * <p>规则只有一个方向：<b>进行中 → 待审核</b>。创建者按当前职位需要上级审核时，
 * 任何一次实际发生的编辑都必须重新审核；不需要审核的创建者（管理员与创始人）
 * 维持进行中。待审核已在审核中、已驳回走「修改并重新提交」、待关闭与已关闭不可编辑，
 * 这三类在这里都不改变状态。
 *
 * <p>为什么单独成类：内容编辑在 {@link TaskService}，关联人同样在 {@link TaskService}，
 * 而标签写入在 {@link TagService}。三处各写一遍判定，迟早出现「改标签可以绕过审核」
 * 这类旁路；状态写入又必须统一走 {@link TaskRepository#updateStatusIfCurrent}
 * 的条件更新，所以收成一个接缝。
 *
 * <p>条件更新返回 0 行表示读取与写入之间有别的状态动作先提交了：调用方应当整次失败，
 * 让内容、关联或标签写入一起回滚，而不是留下「改了内容但没有重审」的半成品。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「编辑后重新判定审核」。
 */
@Component
public class TaskReviewReopener {

    private final TaskRepository repository;
    private final TaskActorFacts actorFacts;
    private final TaskReviewPolicy reviewPolicy;
    private final TaskNotificationService notifications;

    public TaskReviewReopener(TaskRepository repository,
                              TaskActorFacts actorFacts,
                              TaskReviewPolicy reviewPolicy) {
        this(repository,actorFacts,reviewPolicy,null);
    }

    @org.springframework.beans.factory.annotation.Autowired
    public TaskReviewReopener(TaskRepository repository, TaskActorFacts actorFacts,
                              TaskReviewPolicy reviewPolicy, TaskNotificationService notifications) {
        this.repository = repository;
        this.actorFacts = actorFacts;
        this.reviewPolicy = reviewPolicy;
        this.notifications = notifications;
    }

    /**
     * 一次实际发生的编辑之后重新判定状态。
     *
     * <p>调用方必须已在自己的写事务里完成内容／关联／标签写入；本方法只做状态判定，
     * 不改动其它列，也不写完成时间。
     *
     * <p><b>读取用加锁投影</b>：MySQL 默认 REPEATABLE READ，调用方在锁前做过的普通
     * 读取已经建立事务快照；此时再用普通读取任务，可能仍看到等锁前的旧状态。
     * 例如关联人替换在等锁期间任务被审核通过（待审核 → 进行中），普通读仍返回待审核，
     * 重判会误以为无需重审而直接跳过。加锁读是当前读，绕过旧快照；投影也避免复用
     * 持久化上下文中的旧实体。
     *
     * @param taskId 被编辑的任务
     * @throws ApiException 任务不存在（{@code TASK_NOT_FOUND}）或状态已被并发改变
     *                      （{@code STATE_CONFLICT}）
     */
    public void afterEdit(long taskId) {
        reopen(taskId);
    }

    public void afterEdit(long taskId, long actorId) {
        if (reopen(taskId) && notifications != null) notifications.request(taskId,actorId,false);
    }

    private boolean reopen(long taskId) {
        TaskAccessSnapshot task = repository.findAccessSnapshotByIdForUpdate(taskId)
                .orElseThrow(ApiException::taskNotFound);
        if (task.status() != TaskStatus.IN_PROGRESS) {
            return false;
        }
        if (!reviewPolicy.requiresReview(actorFacts, task.creatorId())) {
            return false;
        }
        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.IN_PROGRESS, TaskStatus.PENDING_REVIEW, null);
        if (updated == 0) {
            throw ApiException.stateConflict("任务状态已变化，变更未生效");
        }
        return true;
    }
}
