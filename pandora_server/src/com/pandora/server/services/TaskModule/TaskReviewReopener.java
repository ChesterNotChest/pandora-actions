package com.pandora.server.services.TaskModule;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.services.*;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import org.springframework.stereotype.Component;

/**
 * 任务实际编辑后的统一审核重判：内容、关联人与标签都走这里。
 *
 * <p>当前负责人编辑进行中任务时，若实际操作者就是当前唯一审核人，即时通过并保持
 * 进行中；否则进入待审核。待审核任务只有当前审核人实际编辑时才即时通过，其他
 * 编辑保持待审核。已驳回走「修改并重新提交」入口，待验收与已完成不允许实际编辑。
 */
@Component
public class TaskReviewReopener {

    private final TaskRepository repository;
    private final TaskPermission permission;
    private final NotificationOperations notifications;
    private final TaskWriteDepartmentLock writeLock;

    @org.springframework.beans.factory.annotation.Autowired
    public TaskReviewReopener(TaskRepository repository,
                              TaskPermission permission,
                              NotificationOperations notifications,
                              TaskWriteDepartmentLock writeLock) {
        this.repository = repository;
        this.permission = permission;
        this.notifications = notifications;
        this.writeLock = writeLock;
    }

    public void afterEdit(long taskId, long actorId) {
        evaluate(taskId, actorId);
    }

    /** 恢复在内容、关联、标签写完后只重判一次。 */
    public void afterRestore(long taskId, long actorId) {
        evaluate(taskId, actorId);
    }

    private void evaluate(long taskId, long actorId) {
        writeLock.lockTaskForWrite(taskId);
        Task task = repository.findByIdForUpdate(taskId).orElseThrow(ApiException::taskNotFound);
        TaskStatus current = task.getStatus();
        if (current != TaskStatus.PENDING_REVIEW && current != TaskStatus.IN_PROGRESS) {
            return;
        }
        if (!permission.canEdit(actorId, task)) {
            throw ApiException.forbidden();
        }
        boolean selfReview = permission.currentReviewer(task)
                .filter(reviewer -> reviewer == actorId)
                .isPresent();
        if (current == TaskStatus.PENDING_REVIEW) {
            if (!selfReview) {
                return;
            }
            int updated = repository.updateStatusIfCurrent(
                    taskId, TaskStatus.PENDING_REVIEW, TaskStatus.IN_PROGRESS, null);
            if (updated == 0) {
                throw ApiException.stateConflict("任务状态已变化，变更未生效");
            }
            if (notifications != null) {
                notifications.approveImmediately(taskId, actorId);
            }
            return;
        }
        if (selfReview) {
            if (notifications != null) {
                notifications.approveImmediately(taskId, actorId);
            }
            return;
        }
        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.IN_PROGRESS, TaskStatus.PENDING_REVIEW, null);
        if (updated == 0) {
            throw ApiException.stateConflict("任务状态已变化，变更未生效");
        }
        if (notifications != null) {
            notifications.request(taskId, actorId, false);
        }
    }
}
