package com.pandora.server.services.TaskModule;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.services.*;
import com.pandora.server.schema.RecordStatus;
import org.springframework.stereotype.Component;
import com.pandora.server.requests.TaskAccessSnapshot;

/**
 * 任务写事务的部门 -> 任务锁序协调器。
 *
 * <p>部门行锁只在真实 DepartmentRepository 中执行；TaskRepository 只提供只读的
 * active 任务访问快照来定位部门，不新增无过滤任务 getter。这里不缓存事务内
 * “已锁部门”：每次任务写入口都在任务锁之前重新执行当前部门的锁定查询，避免
 * REQUIRES_NEW 挂起/恢复时把外事务状态带进内事务。同一事务重复取得同一部门共享锁
 * 由数据库按重入处理，不会反向到任务锁之后。
 */
@Component
public class TaskWriteDepartmentLock {

    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository guard;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.UserModule.UserLifecycleLockPort users;
    @org.springframework.beans.factory.annotation.Autowired
    private TaskOrganizationFacts facts;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.RolePermissionModule.OrganizationHierarchy hierarchy;

    /** 在任何部门/任务锁之前预锁负责人、可能接任人及本次关联写入涉及的人员。 */
    public void prepareTaskWrite(long taskId, java.util.Collection<Long> additionalUsers) {
        if (!tryPrepareTaskWrite(taskId, () -> additionalUsers)) throw ApiException.taskNotFound();
    }

    public boolean tryPrepareTaskWrite(long taskId, java.util.Collection<Long> additionalUsers) {
        return tryPrepareTaskWrite(taskId, () -> additionalUsers);
    }

    public void prepareTaskWrite(long taskId, java.util.function.Supplier<java.util.Collection<Long>> additionalUsers) {
        if (!tryPrepareTaskWrite(taskId, additionalUsers)) throw ApiException.taskNotFound();
    }

    private boolean tryPrepareTaskWrite(long taskId, java.util.function.Supplier<java.util.Collection<Long>> extra) {
        if (guard == null) return true; // 直接构造的单元测试替身
        if (guard.lock() != 1) throw new IllegalStateException("组织写门闩缺失");
        TaskAccessSnapshot snapshot = tasks.findAccessSnapshotById(taskId).orElse(null);
        if (snapshot == null) return false;
        java.util.Set<Long> ids = new java.util.TreeSet<>();
        java.util.Collection<Long> additionalUsers = extra.get();
        if (additionalUsers != null) additionalUsers.stream().filter(java.util.Objects::nonNull).forEach(ids::add);
        ids.add(snapshot.responsibleUserId());
        hierarchy.activeDepartment(snapshot.departmentId()).map(TaskOrganizationFacts.DepartmentFact::leaderId)
                .ifPresent(ids::add);
        facts.founderId().ifPresent(ids::add);
        ids.forEach(users::lock);
        return true;
    }

    private final TaskRepository tasks;
    private final DepartmentRepository departments;

    public TaskWriteDepartmentLock(TaskRepository tasks, DepartmentRepository departments) {
        this.tasks = tasks;
        this.departments = departments;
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
