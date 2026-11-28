package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

/** 组织命令资格独立于可编辑权限组；目标范围来自锁后当前负责人事实。纯判断、无写入。 */
@Component
public class OrganizationCommandPermission {
    public boolean isGlobal(UserFact actor) {
        return actor != null && (actor.role() == Role.ADMIN || actor.role() == Role.FOUNDER);
    }

    public boolean canAssignDepartment(UserFact actor, Long sourceLeader, Long targetLeader) {
        return isGlobal(actor) || actor != null && actor.role() == Role.DEPARTMENT_HEAD
                && (sourceLeader == null || sourceLeader.equals(actor.id()))
                && (targetLeader == null || targetLeader.equals(actor.id()));
    }

    public boolean canAssignTeam(UserFact actor, Long sourceDepartmentLeader, Long sourceTeamLeader,
                                 Long targetDepartmentLeader, Long targetTeamLeader,
                                 boolean sourceInPool) {
        if (isGlobal(actor)) return true;
        if (actor == null) return false;
        if (actor.role() == Role.DEPARTMENT_HEAD) {
            return (sourceInPool || java.util.Objects.equals(sourceDepartmentLeader, actor.id()))
                    && java.util.Objects.equals(targetDepartmentLeader, actor.id());
        }
        return actor.role() == Role.TEAM_LEAD
                && (sourceInPool || java.util.Objects.equals(sourceTeamLeader, actor.id()))
                && java.util.Objects.equals(targetTeamLeader, actor.id());
    }

    public void requireDepartmentBase(UserFact actor) {
        if (!isGlobal(actor) && (actor == null || actor.role() != Role.DEPARTMENT_HEAD)) {
            throw BusinessException.forbidden();
        }
    }

    public void requireTeamBase(UserFact actor) {
        if (!isGlobal(actor) && (actor == null || actor.role() != Role.DEPARTMENT_HEAD
                && actor.role() != Role.TEAM_LEAD)) throw BusinessException.forbidden();
    }
}
