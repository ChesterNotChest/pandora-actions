package com.pandora.server.services.UserTeamModule;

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
    boolean userInvolvedInDepartmentTeams(Long userId, Integer deptId);

    /**
     * 锁定并回答该用户是否为该部门下属有效团队的负责人或成员。
     *
     * <p>用于用户—部门关系移除：在锁住部门后以数据库当前读判断，避免旧快照漏掉
     * 刚提交的团队负责人或成员关系。
     */
    boolean lockInvolvementInDepartmentTeams(Long userId, Integer deptId);

    /** 该用户是否为该部门下属某个有效团队的有效负责人。 */
    boolean userLeadsTeamOfDepartment(Long userId, Integer deptId);
}
