package com.pandora.server.services;

import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserTeam;
import org.springframework.stereotype.Component;

import java.util.List;

/**
 * {@link TeamMemberFacts} 的临时实现。
 *
 * <p>只读。成员一侧先取该用户的全部团队关系、再按团队反查部门归属，
 * 而不是用一段自定义连接查询：这样一次查询只碰一张表，出问题时定位到的也是具体哪一步。
 */
@Component
public class TeamMemberFactsModule implements TeamMemberFacts {

    private final TeamRepository teamRepository;

    private final UserTeamRepository userTeamRepository;

    public TeamMemberFactsModule(TeamRepository teamRepository, UserTeamRepository userTeamRepository) {
        this.teamRepository = teamRepository;
        this.userTeamRepository = userTeamRepository;
    }

    @Override
    public boolean userInvolvedInDepartmentTeams(Integer userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        if (userLeadsTeamOfDepartment(userId, deptId)) {
            return true;
        }
        return isMemberOfDepartmentTeam(userId, deptId);
    }

    @Override
    public boolean userLeadsTeamOfDepartment(Integer userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return teamRepository.existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED);
    }

    private boolean isMemberOfDepartmentTeam(Integer userId, Integer deptId) {
        List<Integer> teamIds = userTeamRepository.findByUserIdAndStatus(userId, RecordStatus.ENABLED).stream()
                .map(UserTeam::getTeamId)
                .toList();
        if (teamIds.isEmpty()) {
            return false;
        }
        for (Team team : teamRepository.findByTeamIdInAndStatus(teamIds, RecordStatus.ENABLED)) {
            if (deptId.equals(team.getDeptId())) {
                return true;
            }
        }
        return false;
    }
}
