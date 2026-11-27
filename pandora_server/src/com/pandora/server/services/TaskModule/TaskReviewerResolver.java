package com.pandora.server.services.TaskModule;

import com.pandora.server.services.*;

import com.pandora.server.services.TaskModule.TaskOrganizationFacts;

import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import org.springframework.stereotype.Component;

import java.util.Objects;
import java.util.Optional;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;

/**
 * 唯一当前审核人解析。
 *
 * <p>输入是任务当前负责人、任务所属部门与当前组织事实。从负责人实际节点向上：
 * 团队负责人 → 部门负责人 → 创始人；空缺/离职/非负责人槽跳过，负责人本人不作为
 * 自己的上级。管理员负责人由创始人审核；创始人负责人没有其他上级时允许创始人
 * 本人作为兜底审核人。
 *
 * <p>只读。负责人为空、离职、跨部门或组织上级缺失时不猜人、不写库；调用方按
 * {@code false}/明确错误处理。
 */
@Component
public class TaskReviewerResolver {

    private final TaskOrganizationFacts facts;
    private final OrganizationHierarchy hierarchy;

    public TaskReviewerResolver(TaskOrganizationFacts facts, OrganizationHierarchy hierarchy) {
        this.facts = facts;
        this.hierarchy = hierarchy;
    }

    public Optional<Long> resolve(Task task) {
        if (task == null) {
            return Optional.empty();
        }
        return resolve(task.getDepartmentId(), task.getResponsibleUserId());
    }

    public Optional<Long> resolve(Integer taskDepartmentId, Long taskResponsibleUserId) {
        if (taskDepartmentId == null || taskResponsibleUserId == null) {
            return Optional.empty();
        }
        int departmentId = taskDepartmentId;
        TaskOrganizationFacts.Person responsible =
                facts.findPerson(taskResponsibleUserId).orElse(null);
        if (!hierarchy.belongsToDepartmentOrAbove(responsible, departmentId)) {
            return Optional.empty();
        }

        // 根负责人：创始人自身兜底；管理员由创始人审核。
        if (OrganizationHierarchy.isRootRole(responsible.role())) {
            if (responsible.role() == Role.FOUNDER) {
                return Optional.of(responsible.id());
            }
            return facts.founderId().filter(id -> id != responsible.id());
        }

        TaskOrganizationFacts.DepartmentFact department =
                hierarchy.activeDepartment(departmentId).orElse(null);
        if (department == null) {
            return Optional.empty();
        }

        if (responsible.teamId() != null) {
            TaskOrganizationFacts.TeamFact team =
                    hierarchy.activeTeam(responsible.teamId()).orElse(null);
            if (team != null
                    && team.departmentId() == departmentId
                    && hierarchy.validTeamLeader(team, team.leaderId() == null ? -1 : team.leaderId())
                    && !Objects.equals(team.leaderId(), responsible.id())) {
                return Optional.of(team.leaderId());
            }
        }

        if (hierarchy.validDepartmentLeader(department, department.leaderId() == null ? -1 : department.leaderId())
                && !Objects.equals(department.leaderId(), responsible.id())) {
            return Optional.of(department.leaderId());
        }

        return facts.founderId();
    }

    public boolean isCurrentReviewer(long actorId, Task task) {
        return resolve(task).filter(reviewer -> reviewer == actorId).isPresent();
    }
}
