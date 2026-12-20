package com.pandora.server.services.TaskModule;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.services.*;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import org.springframework.stereotype.Component;
import com.pandora.server.requests.TaskAccessSnapshot;

import java.util.Collection;
import java.util.Objects;
import java.util.Set;
import java.util.TreeSet;
import java.util.function.Supplier;

/**
 * 任务写事务的部门 -> 任务锁序协调器。
 *
 * <p>部门行锁只在真实 DepartmentRepository 中执行；TaskRepository 只提供只读的
 * active 任务访问快照来定位部门，不新增无过滤任务 getter。这里不缓存事务内
 * “已锁部门”：每次任务写入口都在任务锁之前重新执行当前部门的锁定查询，避免
 * REQUIRES_NEW 挂起/恢复时把外事务状态带进内事务。同一事务重复取得同一部门共享锁
 * 由数据库按重入处理，不会反向到任务锁之后。
 *
 * <p>普通任务写不再取得组织写门闩：锁集合只包含当前负责人、任务所属部门当前负责人
 * 和调用方显式传入的用户（操作者、目标、关联人等），按用户标识升序取得用户行锁后，
 * 再由调用方取得部门共享锁和任务行锁；取得任务行后必须用 {@link #requireCurrentLocked}
 * 复核负责人仍在已锁集合内，否则拒绝写入。
 */
@Component
public class TaskWriteDepartmentLock {

    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.UserModule.UserLifecycleLockPort users;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.RolePermissionModule.OrganizationHierarchy hierarchy;

    private final TaskRepository tasks;
    private final DepartmentRepository departments;

    public TaskWriteDepartmentLock(TaskRepository tasks, DepartmentRepository departments) {
        this.tasks = tasks;
        this.departments = departments;
    }

    /** 任务写入口在用户锁与部门共享锁之前准备好的覆盖集合。 */
    public record PreparedTaskWrite(long taskId, Integer departmentId,
                                    long responsibleUserId, Set<Long> lockedUserIds) {
        public PreparedTaskWrite {
            lockedUserIds = Set.copyOf(lockedUserIds);
        }
    }

    /** 在任何部门/任务锁之前预锁负责人、可能接任人及本次关联写入涉及的人员。 */
    public PreparedTaskWrite prepareTaskWrite(long taskId, Collection<Long> additionalUsers) {
        return prepareTaskWrite(taskId, () -> additionalUsers);
    }

    public PreparedTaskWrite tryPrepareTaskWrite(long taskId, Collection<Long> additionalUsers) {
        return tryPrepareTaskWrite(taskId, () -> additionalUsers);
    }

    public PreparedTaskWrite prepareTaskWrite(long taskId, Supplier<Collection<Long>> additionalUsers) {
        PreparedTaskWrite prepared = tryPrepareTaskWrite(taskId, additionalUsers);
        if (prepared == null) throw ApiException.taskNotFound();
        return prepared;
    }

    public PreparedTaskWrite tryPrepareTaskWrite(long taskId,
                                                 Supplier<Collection<Long>> extra) {
        TaskAccessSnapshot snapshot = tasks.findAccessSnapshotById(taskId).orElse(null);
        if (snapshot == null) return null;
        java.util.Set<Long> ids = new TreeSet<>();
        Collection<Long> additionalUsers = extra.get();
        if (additionalUsers != null) additionalUsers.stream().filter(Objects::nonNull).forEach(ids::add);
        ids.add(snapshot.responsibleUserId());
        hierarchy.activeDepartment(snapshot.departmentId()).map(TaskOrganizationFacts.DepartmentFact::leaderId)
                .ifPresent(ids::add);
        ids.forEach(users::lock);
        return new PreparedTaskWrite(taskId, snapshot.departmentId(),
                snapshot.responsibleUserId(), ids);
    }

    /**
     * 任务行锁后的覆盖复核：负责人仍在已锁用户集合内且部门未变化，才允许继续写入。
     */
    public void requireCurrentLocked(PreparedTaskWrite prepared, TaskAccessSnapshot current) {
        if (current == null) throw ApiException.taskNotFound();
        requireCovered(prepared, current.id(), current.departmentId(), current.responsibleUserId());
    }

    public void requireCurrentLocked(PreparedTaskWrite prepared, Task current) {
        if (current == null) throw ApiException.taskNotFound();
        requireCovered(prepared, current.getId(), current.getDepartmentId(),
                current.getResponsibleUserId());
    }

    private static void requireCovered(PreparedTaskWrite prepared, long taskId,
                                       Integer departmentId, long responsibleUserId) {
        if (prepared == null || prepared.taskId() != taskId
                || !Objects.equals(prepared.departmentId(), departmentId)
                || !prepared.lockedUserIds().contains(responsibleUserId)) {
            throw ApiException.stateConflict("任务负责人已变化，请刷新后重试");
        }
    }

    /** 创建任务时，已知目标部门；须在用户锁之后、任务写入之前调用。 */
    public void lockDepartmentForWrite(int departmentId) {
        if (departments.lockByDeptIdAndStatusForShare(departmentId, RecordStatus.ENABLED)
                .isEmpty()) {
            throw ApiException.stateConflict("部门已归档，写操作未生效");
        }
    }

    /**
     * 现存任务写入口。返回 false 表示任务不存在或部门已归档，供“尝试修正”路径
     * 按 skipped 合同处理；普通写路径用 {@link #lockTaskForWrite(long)} 抛错。
     */
    public boolean tryLockTaskForWrite(long taskId) {
        Integer departmentId = tasks.findAccessSnapshotById(taskId)
                .map(com.pandora.server.requests.TaskAccessSnapshot::departmentId)
                .orElse(null);
        return departmentId != null
                && departments.lockByDeptIdAndStatusForShare(departmentId, RecordStatus.ENABLED)
                .isPresent();
    }

    public void lockTaskForWrite(long taskId) {
        if (!tryLockTaskForWrite(taskId)) throw ApiException.taskNotFound();
    }
}
