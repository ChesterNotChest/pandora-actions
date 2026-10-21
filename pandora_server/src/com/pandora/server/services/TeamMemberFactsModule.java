package com.pandora.server.services;

import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.ports.TeamMembershipPort;
import com.pandora.server.schema.RecordStatus;
import org.springframework.stereotype.Component;

/** 团队负责人由团队模块查询，成员归属通过外部端口取得。 */
@Component
public class TeamMemberFactsModule implements TeamMemberFacts {

    private final TeamRepository teamRepository;

    private final TeamMembershipPort membership;

    public TeamMemberFactsModule(TeamRepository teamRepository, TeamMembershipPort membership) {
        this.teamRepository = teamRepository;
        this.membership = membership;
    }

    @Override
    public boolean userInvolvedInDepartmentTeams(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        if (userLeadsTeamOfDepartment(userId, deptId)) {
            return true;
        }
        return isMemberOfDepartmentTeam(userId, deptId);
    }

    @Override
    public boolean lockInvolvementInDepartmentTeams(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        if (teamRepository.lockByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED) > 0) {
            return true;
        }
        return membership.lockMemberOfDepartmentTeam(userId, deptId) > 0;
    }

    @Override
    public boolean userLeadsTeamOfDepartment(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return teamRepository.existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED);
    }

    private boolean isMemberOfDepartmentTeam(Long userId, Integer deptId) {
        return membership.memberOfDepartmentTeam(userId, deptId);
    }
}
