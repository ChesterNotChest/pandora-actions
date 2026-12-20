package com.pandora.server.services;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.TaskUserRepository.TaskPinRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.TaskPin;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
public class TaskPinService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private final TaskPinRepository pins;
    private final TaskRepository tasks;
    private final TaskPermission permission;
    private final UserLifecycleLockPort users;
    private final TaskWriteDepartmentLock writeLock;

    public TaskPinService(TaskPinRepository pins, TaskRepository tasks,
                          TaskPermission permission, UserLifecycleLockPort users,
                          TaskWriteDepartmentLock writeLock) {
        this.pins = pins; this.tasks = tasks; this.permission = permission; this.users = users;
        this.writeLock = writeLock;
    }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public boolean setPinned(long actorId, long taskId, boolean pinned) {
        var prepared = writeLock.prepareTaskWrite(taskId, List.of(actorId));
        writeLock.lockTaskForWrite(taskId);
        var task = tasks.findAccessSnapshotByIdForUpdate(taskId)
                .orElseThrow(ApiException::taskNotFound);
        writeLock.requireCurrentLocked(prepared, task);
        if (!permission.canView(actorId, taskId, task.departmentId(), task.responsibleUserId())) {
            throw ApiException.forbidden();
        }
        var existing = pins.findByUserIdAndTaskId(actorId, taskId);
        // 取消一个从未置顶的任务不必制造一条停用记录。
        if (existing.isEmpty() && !pinned) return false;
        var pin = existing.orElseGet(() -> TaskPin.create(actorId, taskId));
        pin.setPinned(pinned);
        pins.save(pin);
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS);
        return pinned;
    }
}
