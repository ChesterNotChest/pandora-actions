package com.pandora.server.services.NotificationModule;

import java.util.Set;

/** C分工提供的事务内资源修正：负责人顺延、审核资格、通知收件资格，严格按此顺序。
 * 实现必须参与调用方事务，异常向上传播。没有默认实现，缺少实现不能开放组织写入。
 * 部门删除集合是排除上下文，绝不是要求修复归档任务。普通任务 getter 仅排除归档，
 * 已完成任务仍可读取，但不能成为修正候选或被顺延。C 不得调用管理员归档 getter，
 * 不得对归档任务写关联、通知、版本或状态；仍须修正其他有效资源和相关日志。
 * 组织写门闩先于用户→部门→团队→任务升序锁取得，C 不得反向重新取得组织锁。
 */
public interface OrganizationResourceRepairPort {
    @org.springframework.transaction.annotation.Transactional(propagation=org.springframework.transaction.annotation.Propagation.MANDATORY)
    void repair(Change change);

    /**
     * 修正上下文：受影响人员/部门、归档部门排除集合，以及触发本次变化的真实操作者。
     * 操作者用于 B 的任务版本记录，不接受从用户集合或请求上下文猜测。
     */
    record Change(long actorId, Set<Long> userIds, Set<Integer> departmentIds,
                  Set<Integer> archivedDepartmentIds) {
        public Change {
            if (actorId <= 0) {
                throw new IllegalArgumentException("修正操作者标识无效");
            }
            userIds = Set.copyOf(userIds);
            departmentIds = Set.copyOf(departmentIds);
            archivedDepartmentIds = Set.copyOf(archivedDepartmentIds);
        }
    }
}
