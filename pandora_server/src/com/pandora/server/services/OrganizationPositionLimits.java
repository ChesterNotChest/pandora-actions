package com.pandora.server.services;

import com.pandora.server.schema.Role;

/**
 * 组织层级对成员的职位上限。
 *
 * <p>这里只回答「某职位能否成为该层级的成员或负责人」，不回答操作者能否维护组织，
 * 也不把组织归属当成权限来源。部门上限为部门老总，团队上限为团队长；低于上限的
 * 职位可以进入，任命或加入不改变其职位与权限矩阵行。
 */
final class OrganizationPositionLimits {

    private OrganizationPositionLimits() {
    }

    /** 部门成员/负责人不得超过部门老总：排除管理员与创始人。 */
    static boolean allowsDepartmentMemberOrLeader(Role role) {
        return switch (role) {
            case ADMIN, FOUNDER -> false;
            case DEPARTMENT_HEAD, TEAM_LEAD, EMPLOYEE -> true;
        };
    }

    /** 团队成员/负责人不得超过团队长：排除管理员、创始人与部门老总。 */
    static boolean allowsTeamMemberOrLeader(Role role) {
        return switch (role) {
            case ADMIN, FOUNDER, DEPARTMENT_HEAD -> false;
            case TEAM_LEAD, EMPLOYEE -> true;
        };
    }
}
