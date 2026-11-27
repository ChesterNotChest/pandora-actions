package com.pandora.server.services;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * 部门归档事务内的窄个人顺序清理能力。
 *
 * <p>只清空指定部门任务在 {@code task_user.display_order} 上的非空值，不删除或失效关系，
 * 不写任务、历史、审核或通知。调用方必须已经持有部门归档事务/锁；本服务不自行开启事务，
 * 也不提供读取或 no-op 回退路径。
 */
@Service
public class TaskTopOrderService {

    private final TaskUserRepository relations;

    public TaskTopOrderService(TaskUserRepository relations) {
        this.relations = relations;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public int clearArchivedDepartment(int departmentId) {
        return relations.clearDisplayOrdersForDepartment(departmentId);
    }
}
