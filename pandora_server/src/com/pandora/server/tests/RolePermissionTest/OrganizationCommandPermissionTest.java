package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 组织命令资格的逐职位对照：管理员/创始人全局放行，部门老总与团队长按源、目标
 * 负责人槽和候选池事实收紧。旧的 {@code UserTeamPermission} 独立关系维护入口已
 * 随多值关系模型退役，本测试把其有效授权边界迁到当前权威组织命令资格上。
 */
public class OrganizationCommandPermissionTest {

    private final OrganizationCommandPermission permission = new OrganizationCommandPermission();

    private static UserFact actor(long id, Role role) {
        return new UserFact(id, role);
    }

    @Test
    @DisplayName("管理员与创始人可维护任意团队任命范围")
    void globalRolesCanAssignAnyTeam() {
        assertTrue(permission.isGlobal(actor(1L, Role.ADMIN)));
        assertTrue(permission.isGlobal(actor(2L, Role.FOUNDER)));
        assertTrue(permission.canAssignTeam(actor(1L, Role.ADMIN), 9L, 8L, 7L, 6L, false));
        assertTrue(permission.canAssignTeam(actor(2L, Role.FOUNDER), 9L, 8L, 7L, 6L, false));
    }

    @Test
    @DisplayName("部门老总只在本人为源/目标部门负责人时放行")
    void departmentHeadIsScopedToOwnDepartment() {
        assertTrue(permission.canAssignTeam(actor(3L, Role.DEPARTMENT_HEAD), 3L, null, 3L, null, false),
                "本人负责的源和目标部门");
        assertTrue(permission.canAssignTeam(actor(3L, Role.DEPARTMENT_HEAD), null, null, 3L, null, true),
                "候选池来源可进入本人负责部门");
        assertFalse(permission.canAssignTeam(actor(3L, Role.DEPARTMENT_HEAD), 9L, null, 3L, null, false),
                "源负责人不是本人时拒绝");
        assertFalse(permission.canAssignTeam(actor(3L, Role.DEPARTMENT_HEAD), 3L, null, 7L, null, false),
                "目标部门不由本人负责时拒绝");
    }

    @Test
    @DisplayName("部门老总未负责该部门时，不因职位名称放行")
    void departmentHeadWithoutLeaderFactIsDenied() {
        assertFalse(permission.canAssignTeam(actor(7L, Role.DEPARTMENT_HEAD), 3L, null, 3L, null, false));
    }

    @Test
    @DisplayName("团队长只在本人为源/目标团队负责人时放行，同部门其他团队也不放宽")
    void teamLeadIsScopedToOwnedTeam() {
        assertTrue(permission.canAssignTeam(actor(4L, Role.TEAM_LEAD), null, 4L, 3L, 4L, false));
        assertTrue(permission.canAssignTeam(actor(4L, Role.TEAM_LEAD), null, null, 3L, 4L, true));
        assertFalse(permission.canAssignTeam(actor(4L, Role.TEAM_LEAD), null, 6L, 3L, 4L, false),
                "源团队负责人不是本人时拒绝");
        assertFalse(permission.canAssignTeam(actor(4L, Role.TEAM_LEAD), null, 4L, 3L, 6L, false),
                "目标团队负责人不是本人时拒绝");
    }

    @Test
    @DisplayName("员工即使被列为团队负责人也不获得团队命令资格")
    void employeeOwnerDoesNotGainTeamPermission() {
        assertFalse(permission.isGlobal(actor(5L, Role.EMPLOYEE)));
        assertFalse(permission.canAssignTeam(actor(5L, Role.EMPLOYEE), null, 5L, 3L, 5L, false));
        assertFalse(permission.canAssignTeam(actor(5L, Role.EMPLOYEE), null, null, 3L, 5L, true));
    }

    @Test
    @DisplayName("未登记/空操作者按拒绝处理，不比员工更宽")
    void unknownActorIsDenied() {
        assertFalse(permission.isGlobal(null));
        assertFalse(permission.canAssignTeam(null, null, null, 3L, 4L, true));
    }
}
