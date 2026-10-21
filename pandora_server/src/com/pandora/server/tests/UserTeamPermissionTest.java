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
 * 团队维护资格的逐职位对照：权限矩阵先判定，组织范围再收紧。
 *
 * <p>特别固定三条容易在「优化权限判断」时被合并掉的差异：
 * 管理员与创始人也必须经过矩阵，矩阵为 {@code stp} 时同样拒绝；
 * 部门老总只维护本人负责部门内的团队，不再被额外职位禁令拒绝；
 * 团队长只维护本人负责团队，且任命/归属不改变其职位。
 *
 * <p>矩阵取值来自 {@link FakePermissionCriteria#authoritativeMatrix()}，职位来自
 * {@link FakeActorFacts}，团队与部门负责人事实来自 {@link FakeOrganizationFacts}。
 */
class UserTeamPermissionTest {

    private static final int 本部门 = 100;
    private static final int 其他部门 = 200;
    private static final int 本部门团队 = 10;
    private static final int 本部门其他团队 = 20;
    private static final int 其他部门团队 = 30;
    private static final int 员工负责团队 = 40;

    private final FakeActorFacts actors = new FakeActorFacts()
            .admin(1L)
            .founder(2L)
            .departmentHead(3L)
            .teamLead(4L)
            .employee(5L)
            .teamLead(6L)
            .departmentHead(7L);

    private final FakeOrganizationFacts organization = new FakeOrganizationFacts()
            .role(1L, Role.ADMIN)
            .role(2L, Role.FOUNDER)
            .role(3L, Role.DEPARTMENT_HEAD)
            .role(4L, Role.TEAM_LEAD)
            .role(5L, Role.EMPLOYEE)
            .role(6L, Role.TEAM_LEAD)
            .role(7L, Role.DEPARTMENT_HEAD)
            .department(本部门, 3L)
            .department(其他部门, 6L)
            .team(本部门团队, 4L, 本部门)
            .team(本部门其他团队, 6L, 本部门)
            .team(其他部门团队, 6L, 其他部门)
            .team(员工负责团队, 5L, 本部门);

    private final UserTeamPermission permission = new UserTeamPermission(
            actors, FakePermissionCriteria.authoritativeMatrix(), organization);

    @Test
    @DisplayName("管理员与创始人经矩阵完全放行，可维护任意团队")
    void adminsMaintainAnyTeamThroughMatrix() {
        assertTrue(permission.canMaintainMembers(1L, 本部门团队));
        assertTrue(permission.canMaintainMembers(1L, 其他部门团队));
        assertTrue(permission.canMaintainMembers(2L, 本部门团队));
        assertTrue(permission.canMaintainMembers(2L, 其他部门团队));
    }

    @Test
    @DisplayName("部门老总只维护本人负责部门内的团队，可维护普通成员所在团队")
    void departmentHeadIsScopedToOwnDepartment() {
        assertTrue(permission.canMaintainMembers(3L, 本部门团队));
        assertTrue(permission.canMaintainMembers(3L, 本部门其他团队),
                "部门老总不再因职位被额外拒绝维护普通成员");
        assertFalse(permission.canMaintainMembers(3L, 其他部门团队));
    }

    @Test
    @DisplayName("部门老总未负责该部门时，不因职位名称放行")
    void departmentHeadWithoutDepartmentFactIsDenied() {
        assertFalse(permission.canMaintainMembers(7L, 本部门团队));
    }

    @Test
    @DisplayName("团队长只在本人负责团队上放行")
    void teamLeadIsScopedToOwnedTeam() {
        assertTrue(permission.canMaintainMembers(4L, 本部门团队));
        assertFalse(permission.canMaintainMembers(4L, 本部门其他团队),
                "同一部门内的其它团队也不放宽范围");
        assertFalse(permission.canMaintainMembers(4L, 其他部门团队));
    }

    @Test
    @DisplayName("员工即使被设为团队负责人，也不因组织归属获得团队长权限")
    void employeeOwnerDoesNotGainTeamLeadPermission() {
        assertFalse(permission.canMaintainMembers(5L, 员工负责团队));
        assertFalse(permission.canMaintainMembers(5L, 本部门团队));
    }

    @Test
    @DisplayName("矩阵先判定：管理员、创始人与部门老总为 stp 时同样拒绝")
    void matrixPrecedesOrganizationScope() {
        FakePermissionCriteria noTeamEdit = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.stp)
                .put(Role.FOUNDER, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.stp)
                .put(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.stp);
        UserTeamPermission guarded = new UserTeamPermission(actors, noTeamEdit, organization);

        assertFalse(guarded.canMaintainMembers(1L, 本部门团队),
                "管理员也必须经过矩阵，不能写死绕过");
        assertFalse(guarded.canMaintainMembers(2L, 本部门团队),
                "创始人同样不能写死绕过");
        assertFalse(guarded.canMaintainMembers(3L, 本部门团队));
        assertTrue(guarded.canMaintainMembers(4L, 本部门团队),
                "团队长的 crt 未被改动，仍按本人负责团队放行");
    }

    @Test
    @DisplayName("团队长矩阵放宽为 mng 时，组织范围仍只限本人负责团队")
    void matrixCannotWidenTeamLeadScope() {
        FakePermissionCriteria mngTeamLead = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team,
                        PermissionCriterion.mng);
        UserTeamPermission widened = new UserTeamPermission(actors, mngTeamLead, organization);

        assertTrue(widened.canMaintainMembers(4L, 本部门团队));
        assertFalse(widened.canMaintainMembers(4L, 本部门其他团队));
        assertFalse(widened.canMaintainMembers(4L, 其他部门团队));
    }

    @Test
    @DisplayName("未登记的用户按员工处理，不比员工更宽")
    void unknownUserFallsBackToEmployee() {
        assertFalse(permission.canMaintainMembers(99L, 本部门团队));
    }
}
