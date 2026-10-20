package com.pandora.server.adapters;

import com.pandora.server.ports.TeamMembershipPort;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.services.TeamService;
import org.springframework.context.annotation.Lazy;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * {@link TeamMembershipPort} 的生产实现：团队模块给出部门下的有效团队，
 * 用户—团队模块给出其中是否存在该用户的有效成员关系。
 *
 * <p>跨领域调用走 {@link TeamService#enabledTeamIdsOfDepartment(Integer)} 这一窄事实入口，
 * 不直接读团队仓储；用户—团队关系属于本领域，仍由 {@link UserTeamRepository} 读取。
 * 本适配器不复制团队归属，也不把团队负责人身份当成成员关系。
 *
 * <p>团队服务依赖用户—部门服务，而用户—部门服务又会调用本端口；对团队服务使用惰性代理，
 * 只打断构造期的循环依赖，不改变任何调用时的鉴权或业务行为。
 *
 * <p>供用户—部门关系移除时的一致性校验使用：如果移除归属会破坏团队成员的部门
 * 一致性，就拒绝移除，而不是自动补建或默默放任。见 {@code backend--user-department}
 * 与 {@code backend--team} 的归属一致性要求。
 */
@Component
@Transactional(readOnly = true)
public class UserTeamMembershipAdapter implements TeamMembershipPort {

    private final TeamService teams;
    private final UserTeamRepository memberships;

    public UserTeamMembershipAdapter(@Lazy TeamService teams, UserTeamRepository memberships) {
        this.teams = teams;
        this.memberships = memberships;
    }

    @Override
    public boolean memberOfDepartmentTeam(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        List<Integer> teamIds = teams.enabledTeamIdsOfDepartment(deptId);
        if (teamIds.isEmpty()) {
            return false;
        }
        return memberships.existsByUserIdAndTeamIdInAndDisabledFalse(userId, teamIds);
    }

    @Override
    public int lockMemberOfDepartmentTeam(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return 0;
        }
        return memberships.lockActiveByUserIdAndDepartmentId(userId, deptId);
    }
}
