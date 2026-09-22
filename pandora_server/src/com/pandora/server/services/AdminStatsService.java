package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.TaskDtos;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 管理端首页的统计。
 *
 * <p>{@code admin-console-shell} 只要求「首页 SHALL 展示统计信息」，未列举指标。
 * 取值见仓库根 {@code QUESTIONS.md} 的 Q-45。
 *
 * <p>口径与规格的措辞保持一致，不引入规格未提及的度量：
 * 用「已关闭」而不是「已完成」（任务没有独立于「已关闭」的完成态），
 * 用「在岗人员数」且不计 {@code DISABLED} 者（离职以 DISABLED 表达）。
 * 尤其是<b>不设效率指标</b> —— {@code scope-boundaries} 已明确不设量化指标。
 */
@Service
public class AdminStatsService {

    private final TaskRepository taskRepository;
    private final UserRepository userRepository;
    private final DepartmentRepository departmentRepository;
    private final TeamRepository teamRepository;
    private final PermissionService permissionService;

    public AdminStatsService(TaskRepository taskRepository,
                             UserRepository userRepository,
                             DepartmentRepository departmentRepository,
                             TeamRepository teamRepository,
                             PermissionService permissionService) {
        this.taskRepository = taskRepository;
        this.userRepository = userRepository;
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.permissionService = permissionService;
    }

    @Transactional(readOnly = true)
    public TaskDtos.AdminStats overview(User actor) {
        // 统计按全员口径给出，故要求「用户 看」放行 —— 矩阵里五行都是完全放行，
        // 走一次判定是为了让「放行由矩阵决定」在这里也成立。
        permissionService.require(actor, com.pandora.server.schema.PermissionEntity.PermissionResource.USER,
                com.pandora.server.schema.PermissionEntity.PermissionOp.VIEW, null, "查看统计信息");

        return new TaskDtos.AdminStats(
                taskRepository.countByRecordStatus(RecordStatus.ACTIVE),
                taskRepository.countByRecordStatusAndStatus(RecordStatus.ACTIVE, TaskStatus.IN_PROGRESS),
                taskRepository.countByRecordStatusAndStatus(RecordStatus.ACTIVE, TaskStatus.CLOSED),
                userRepository.countByRecordStatus(RecordStatus.ACTIVE),
                departmentRepository.countByRecordStatus(RecordStatus.ACTIVE),
                teamRepository.countByRecordStatus(RecordStatus.ACTIVE));
    }
}
