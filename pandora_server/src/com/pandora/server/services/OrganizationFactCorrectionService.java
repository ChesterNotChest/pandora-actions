package com.pandora.server.services;

import com.pandora.server.ports.OrganizationFactCorrection;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.schema.Task;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.Optional;
import java.util.Set;

/**
 * {@link OrganizationFactCorrection} 的 C 侧实现：统一修正编排入口。
 *
 * <p>调用方（组织人事命令、离职级联、任务写命令）已在本事务内完成事实写入；
 * 本实现按 D8 固定顺序编排。B 的「负责人顺延」「唯一审核人解析」端口尚未落地，
 * 接入位固定在本类编排头部，落地后在此接入；在此之前，通知刷新按当前权威事实
 * 定位受影响集合（变化用户 ∪ 开放请求事件的当前合格者；任务写命令按
 * 创建者 ∪ 当前有效关联人），与发布候选同一判定，不做全库重算。
 * {@code MANDATORY} 传播拒绝只读事务里的假写，保证普通读取无法触发修正。
 */
@Service
public class OrganizationFactCorrectionService implements OrganizationFactCorrection {

    private final NotificationDeliveryCorrectionService notifications;
    private final TaskRepository tasks;
    private final TaskUserRepository taskUsers;

    public OrganizationFactCorrectionService(NotificationDeliveryCorrectionService notifications,
                                             TaskRepository tasks,
                                             TaskUserRepository taskUsers) {
        this.notifications = notifications;
        this.tasks = tasks;
        this.taskUsers = taskUsers;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(long userId) {
        // 编排：负责人顺延（B 端口待落地）→ 唯一审核人解析（B 端口待落地）→ 收件关系刷新。
        notifications.refreshForUser(userId);
        // 变更用户之外的新合格者：对全部开放请求事件按当前事实重判（与发布同一候选枚举），
        // 覆盖调岗/任命后新获得审核资格的上级（如员工调入新团队后的新团队长）。
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(Collection<Long> userIds) {
        notifications.refreshForUsers(userIds);
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userDeparted(long userId) {
        // 离职用户由刷新入口按在职事实跳过补齐；其余在职人员中当前仍合格者
        // 对开放请求事件补齐（如原审核人离职后其余严格上级仍可受理）。
        // 顺延后的新唯一审核人定位依赖 B 端口，尚未落地，如实记录未完成。
        notifications.refreshForUser(userId);
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void taskWritten(long taskId) {
        Optional<Task> task = tasks.findByIdAndDisabledFalse(taskId);
        if (task.isEmpty()) {
            return;
        }
        Set<Long> affected = new LinkedHashSet<>();
        affected.add(task.get().getCreatorId());
        taskUsers.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId)
                .forEach(relation -> affected.add(relation.getUserId()));
        notifications.refreshForTask(taskId, affected);
    }
}
