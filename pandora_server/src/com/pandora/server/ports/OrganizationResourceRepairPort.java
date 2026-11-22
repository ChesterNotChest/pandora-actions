package com.pandora.server.ports;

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

    record Change(Set<Long> userIds, Set<Integer> departmentIds,
                  Set<Integer> archivedDepartmentIds) {
        public Change {
            userIds = Set.copyOf(userIds);
            departmentIds = Set.copyOf(departmentIds);
            archivedDepartmentIds = Set.copyOf(archivedDepartmentIds);
        }
    }
}
