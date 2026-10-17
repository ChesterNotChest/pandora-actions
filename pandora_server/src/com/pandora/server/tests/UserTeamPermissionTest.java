package com.pandora.server.tests;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.UserTeamPermission;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 团队维护资格的逐职位对照：矩阵基础准则与组织维护边界缺一不可。
 *
 * <p>特别固定两条容易在「优化权限判断」时被合并掉的差异：
 * 部门老总在矩阵上是团队增改完全放行，却<b>不</b>能直接维护普通成员；
 * 团队长的负责人准则只在本人负责团队上成立，同部门的其它团队同样拒绝。
 *
 * <p>矩阵取值来自 {@link FakePermissionCriteria#authoritativeMatrix()}，职位来自
 * {@link FakeActorFacts}，团队负责人事实来自 {@link FakeOrganizationFacts}。
 */
class UserTeamPermissionTest {

    private static final long 团队 = 10L;
    private static final long 本人负责团队 = 20L;

    private final FakeActorFacts actors = new FakeActorFacts()
            .admin(1L)
            .founder(2L)
            .departmentHead(3L)
            .teamLead(4L)
            .employee(5L)
            .teamLead(6L);

    private final FakeOrganizationFacts organization = new FakeOrganizationFacts()
            .user(1L).user(2L).user(3L).user(4L).user(5L).user(6L)
            .team(团队, 6L, 100L)
            .team(本人负责团队, 4L, 100L);

    private final UserTeamPermission permission = new UserTeamPermission(
            actors, FakePermissionCriteria.authoritativeMatrix(), organization);

    @Test
    @DisplayName("管理员与创始人全局放行")
    void adminsMaintainAnyTeam() {
        assertTrue(permission.canMaintainMembers(1L, 团队));
        assertTrue(permission.canMaintainMembers(2L, 团队));
    }

    @Test
    @DisplayName("部门老总被组织边界拒绝，即使完全放行也不能维护普通成员")
    void departmentHeadIsDeniedByOrganizationBoundary() {
        assertFalse(permission.canMaintainMembers(3L, 团队));
    }

    @Test
    @DisplayName("团队长只在本人负责团队上放行")
    void teamLeadIsScopedToOwnedTeam() {
        assertTrue(permission.canMaintainMembers(4L, 本人负责团队));
        assertFalse(permission.canMaintainMembers(4L, 团队),
                "两张团队同属一个部门，也不放宽范围");
        assertFalse(permission.canMaintainMembers(5L, 团队));
    }

    @Test
    @DisplayName("员工一律拒绝")
    void employeeIsDenied() {
        assertFalse(permission.canMaintainMembers(5L, 团队));
    }

    @Test
    @DisplayName("管理员与创始人的全局能力是职位保证，不因矩阵格被改而消失")
    void adminGlobalCapabilityIsRoleGuarantee() {
        FakePermissionCriteria noTeamEdit = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.stp)
                .put(Role.FOUNDER, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.stp)
                .put(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.stp);
        UserTeamPermission guarded = new UserTeamPermission(actors, noTeamEdit, organization);

        assertTrue(guarded.canMaintainMembers(1L, 团队));
        assertTrue(guarded.canMaintainMembers(2L, 团队));
        assertFalse(guarded.canMaintainMembers(4L, 本人负责团队),
                "团队长仍受矩阵拦截约束");
    }

    @Test
    @DisplayName("未登记的用户按员工处理，不比员工更宽")
    void unknownUserFallsBackToEmployee() {
        assertFalse(permission.canMaintainMembers(99L, 团队));
    }
}
