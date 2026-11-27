package com.pandora.server.services.UserTeamModule;

import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.services.UserTeamModule.TeamMembershipPort;
import com.pandora.server.schema.RecordStatus;
import org.springframework.stereotype.Component;

/** 团队负责人由团队模块查询，成员归属通过外部端口取得。 */
@Component
public class TeamMemberFactsAdapter implements TeamMemberFacts {

    private final TeamRepository teamRepository;

    private final TeamMembershipPort membership;

    public TeamMemberFactsAdapter(TeamRepository teamRepository, TeamMembershipPort membership) {
        this.teamRepository = teamRepository;
        this.membership = membership;
    }

    @Override
    public boolean userInvolvedInDepartmentTeams(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return isMemberOfDepartmentTeam(userId, deptId);
    }

    @Override
    public boolean lockInvolvementInDepartmentTeams(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return membership.lockMemberOfDepartmentTeam(userId, deptId) > 0;
    }

    @Override
    public boolean userLeadsTeamOfDepartment(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return membership.memberOfDepartmentTeam(userId, deptId)
                && teamRepository.existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED);
    }

    private boolean isMemberOfDepartmentTeam(Long userId, Integer deptId) {
        return membership.memberOfDepartmentTeam(userId, deptId);
    }
}
