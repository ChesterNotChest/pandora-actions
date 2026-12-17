package com.pandora.server.services;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskResponsibleSuccession;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.TaskStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/**
 * 负责人失效顺延的唯一 B 侧实现。
 *
 * <p>只处理未完成且未归档任务；当前负责人在职且属于任务部门或位于其上时原样返回。
 * 失效时只把 `responsible_user_id` 换成任务原部门当前有效负责人，部门无负责人时
 * 换为创始人；不写状态、完成时间、内容、关联、标签、通知轮次、组织事实或审核。
 *
 * <p>实际替换与一条不可变任务版本在同一事务完成。条件更新失败、版本写入失败或
 * 无可用接任人时整体回滚。重复/并发调用在任务行锁后重新读取事实，已有效或已被
 * 另一事务替换的负责人不会再次追加版本。
 */
@Service
public class TaskResponsibleSuccessionService implements TaskResponsibleSuccession {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    @org.springframework.beans.factory.annotation.Autowired(required = false)
    private com.pandora.server.repositories.TaskRepository.TaskHandoverRepository handovers;
    private final TaskRepository tasks;
    private final TaskOrganizationFacts facts;
    private final OrganizationHierarchy hierarchy;
    private final TaskVersionRecorder versions;
    private final TaskWriteDepartmentLock writeLock;

    public TaskResponsibleSuccessionService(TaskRepository tasks,
                                            TaskOrganizationFacts facts,
                                            OrganizationHierarchy hierarchy,
                                            TaskVersionRecorder versions,
                                            TaskWriteDepartmentLock writeLock) {
        this.tasks = tasks;
        this.facts = facts;
        this.hierarchy = hierarchy;
        this.versions = versions;
        this.writeLock = writeLock;
    }

    @Override
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Result succeedIfInvalid(long taskId, long triggerActorId) {
        var prepared = writeLock.tryPrepareTaskWrite(taskId, java.util.List.of());
        if (prepared == null) {
            return Result.skipped(taskId, null);
        }
        if (!writeLock.tryLockTaskForWrite(taskId)) {
            return Result.skipped(taskId, null);
        }
        TaskAccessSnapshot snapshot = tasks.findAccessSnapshotByIdForUpdate(taskId).orElse(null);
        if (snapshot == null) {
            // 不存在或所属部门已归档：普通 getter 不返回，也不得据此写负责人/版本。
            return Result.skipped(taskId, null);
        }
        writeLock.requireCurrentLocked(prepared, snapshot);
        if (snapshot.status() == TaskStatus.CLOSED) {
            return Result.skipped(taskId, snapshot.responsibleUserId());
        }

        TaskOrganizationFacts.Person current =
                facts.findPerson(snapshot.responsibleUserId()).orElse(null);
        if (hierarchy.belongsToDepartmentOrAbove(current, snapshot.departmentId())) {
            return Result.unchanged(taskId, snapshot.responsibleUserId());
        }

        TaskOrganizationFacts.DepartmentFact department =
                hierarchy.activeDepartment(snapshot.departmentId()).orElse(null);
        if (department == null) {
            return Result.skipped(taskId, snapshot.responsibleUserId());
        }

        Long successor = successor(department);
        if (successor == null) {
            throw ApiException.stateConflict("任务所属部门没有有效负责人且没有创始人可接任");
        }
        if (successor == snapshot.responsibleUserId()) {
            return Result.unchanged(taskId, snapshot.responsibleUserId());
        }

        int updated = tasks.updateResponsibleIfCurrent(
                taskId, snapshot.responsibleUserId(), successor);
        if (updated == 0) {
            throw ApiException.stateConflict("任务负责人已被其他事务改变，顺延未生效");
        }
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS);
        // 负责人已实际变化；同事务只追加一条不可变版本。版本失败会回滚上面的更新。
        if (handovers != null) handovers.lockPendingByTaskId(taskId).ifPresent(h -> h.invalidate(java.time.Instant.now()));
        versions.record(triggerActorId, AuditAction.TASK_RESPONSIBLE_SUCCESSION, taskId, null);
        return Result.changed(taskId, snapshot.responsibleUserId(), successor);
    }

    private Long successor(TaskOrganizationFacts.DepartmentFact department) {
        Long leader = department.leaderId();
        if (leader != null && hierarchy.validDepartmentLeader(department, leader)) {
            return leader;
        }
        return facts.founderId().orElse(null);
    }
}
