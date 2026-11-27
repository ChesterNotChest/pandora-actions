package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.schema.Role;

/**
 * 组织层级对成员与负责人的职位规则。
 *
 * <p>成员只受上限约束：部门成员不得为管理员或创始人，团队成员不得为管理员、
 * 创始人或部门老总。负责人则必须与组织层级对应：部门负责人只能是部门老总，
 * 团队负责人只能是团队长。负责人可为空；任命或加入都不改变用户职位与权限矩阵。
 *
 * <p>这里不回答操作者能否维护组织，也不把组织归属当成权限来源。
 */
public final class OrganizationPositionLimits {

    private OrganizationPositionLimits() {
    }

    /** 部门成员上限：排除管理员与创始人，其余职位均可作为普通成员。 */
    public static boolean allowsDepartmentMember(Role role) {
        return switch (role) {
            case ADMIN, FOUNDER -> false;
            case DEPARTMENT_HEAD, TEAM_LEAD, EMPLOYEE -> true;
        };
    }

    /** 部门负责人必须恰好是部门老总；空负责人由调用方在解析前放行。 */
    public static boolean allowsDepartmentLeader(Role role) {
        return role == Role.DEPARTMENT_HEAD;
    }

    /** 团队成员上限：排除管理员、创始人与部门老总，团队长与员工可作为普通成员。 */
    public static boolean allowsTeamMember(Role role) {
        return switch (role) {
            case ADMIN, FOUNDER, DEPARTMENT_HEAD -> false;
            case TEAM_LEAD, EMPLOYEE -> true;
        };
    }

    /** 团队负责人必须恰好是团队长；空负责人由调用方在解析前放行。 */
    public static boolean allowsTeamLeader(Role role) {
        return role == Role.TEAM_LEAD;
    }

    /**
     * 兼容旧调用：仅表达部门成员上限，不表达负责人对应关系。
     *
     * @deprecated 由 {@code backend--user} 的职位变更护栏使用；新代码请改用
     * {@link #allowsDepartmentMember(Role)}，负责人请用 {@link #allowsDepartmentLeader(Role)}。
     */
    @Deprecated
    public static boolean allowsDepartmentMemberOrLeader(Role role) {
        return allowsDepartmentMember(role);
    }

    /**
     * 兼容旧调用：仅表达团队成员上限，不表达负责人对应关系。
     *
     * @deprecated 由 {@code backend--user} 的职位变更护栏使用；新代码请改用
     * {@link #allowsTeamMember(Role)}，负责人请用 {@link #allowsTeamLeader(Role)}。
     */
    @Deprecated
    public static boolean allowsTeamMemberOrLeader(Role role) {
        return allowsTeamMember(role);
    }
}
