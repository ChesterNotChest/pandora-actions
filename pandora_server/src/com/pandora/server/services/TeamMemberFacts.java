package com.pandora.server.services;

/**
 * 团队成员与团队负责人事实的窄接口。
 *
 * <p><b>⚠️ 归属 {@code backend--user-team} 与 {@code backend--team}。</b>
 * 两处需要它：
 * <ul>
 *   <li>用户—部门关系被移除时，要判断会不会破坏「团队成员必须属于团队所在部门」</li>
 *   <li>团队负责人被任命时，要判断该用户是否已在团队所属部门内</li>
 * </ul>
 * 团队成员模块落地后替换实现。
 */
public interface TeamMemberFacts {

    /** 该用户是否为该部门下属某个有效团队的有效负责人或成员。 */
    boolean userInvolvedInDepartmentTeams(Integer userId, Integer deptId);

    /** 该用户是否为该部门下属某个有效团队的有效负责人。 */
    boolean userLeadsTeamOfDepartment(Integer userId, Integer deptId);
}
