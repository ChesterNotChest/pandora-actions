package com.pandora.server.services;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.TaskStatus;
import org.springframework.stereotype.Component;

/**
 * 任务被编辑之后的统一审核接缝：内容、关联人与标签都算编辑。
 *
 * <p>需要上级审核的创建者，实际编辑将任务从进行中改为待审核并发布一轮审核请求；
 * 免审创建者或最高层操作者保持进行中，并发布一条即时审核通过结果。最高层有权
 * 实际编辑待审核任务时直接通过；普通待审核编辑不重复请求。已驳回走「修改并重新
 * 提交」，待验收与已完成不可编辑。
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
    @Deprecated
    public void afterEdit(long taskId) {
        evaluate(taskId, -1, false);
    }

    /** 带操作者的实际编辑接缝；最高层操作者的有权编辑免审核。 */
    public void afterEdit(long taskId, long actorId) {
        if (TaskRestoreContext.active()) return;
        evaluate(taskId, actorId, true);
    }

    /** 同一次恢复的内容、关系、标签写完后只做一次重判。 */
    public void afterRestore(long taskId, long actorId) { evaluate(taskId, actorId, true); }

    private void evaluate(long taskId, long actorId, boolean notify) {
        TaskAccessSnapshot task = repository.findAccessSnapshotByIdForUpdate(taskId)
                .orElseThrow(ApiException::taskNotFound);
        boolean exemptActor = reviewPolicy.isExemptActor(actorFacts, actorId);
        if (task.status() == TaskStatus.PENDING_REVIEW && exemptActor) {
            int updated = repository.updateStatusIfCurrent(
                    taskId, TaskStatus.PENDING_REVIEW, TaskStatus.IN_PROGRESS, null);
            if (updated == 0) {
                throw ApiException.stateConflict("任务状态已变化，变更未生效");
            }
            if (notify && notifications != null) notifications.approveImmediately(taskId, actorId);
            return;
        }
        if (task.status() != TaskStatus.IN_PROGRESS) {
            return;
        }
        if (!reviewPolicy.requiresReview(actorFacts, task.creatorId(), actorId)) {
            if (notify && notifications != null) notifications.approveImmediately(taskId, actorId);
            return;
        }
        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.IN_PROGRESS, TaskStatus.PENDING_REVIEW, null);
        if (updated == 0) {
            throw ApiException.stateConflict("任务状态已变化，变更未生效");
        }
        if (notify && notifications != null) notifications.request(taskId, actorId, false);
    }
}
