package com.pandora.server.services.UserTeamModule;
/** 团队成员模块提供有效成员在部门团队中的归属事实。 */
public interface TeamMembershipPort {
    boolean memberOfDepartmentTeam(Long userId, Integer deptId);

    /** 锁定并回答该用户是否仍是该部门下有效团队的成员。 */
    int lockMemberOfDepartmentTeam(Long userId, Integer deptId);
}
