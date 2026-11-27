package com.pandora.server.services.shared.organization;


import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.schema.Department;
import com.pandora.server.repositories.*;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.RecordStatus;
import java.util.Objects;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TeamService.TeamFact;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Team;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.services.TeamService;
import com.pandora.server.schema.User;

/** Read-only organization facts from current single affiliations and effective appointments. */
@Component
@Transactional(readOnly = true)
public class OrganizationModuleFacts implements OrganizationFacts {

    private final UserFacts users;
    private final TeamRepository teams;
    private final UserRepository userDepartments;
    private final DepartmentRepository departments;

    public OrganizationModuleFacts(UserFacts users,
                                   TeamRepository teams,
                                   UserRepository userDepartments,
                                   DepartmentRepository departments) {
        this.users = users;
        this.teams = teams;
        this.userDepartments = userDepartments;
        this.departments = departments;
    }

    @Override
    public boolean userExists(long userId) {
        return users.exists(userId);
    }

    @Override
    public Optional<UserFact> findUserFact(long userId) {
        return users.findUserFact(userId);
    }

    @Override
    public boolean teamExists(int teamId) {
        return teamFact(teamId).isPresent();
    }

    @Override
    public Integer departmentOfTeam(int teamId) {
        return teamFact(teamId).map(TeamFact::deptId).orElse(null);
    }

    @Override
    public Optional<TeamLocation> teamLocation(int teamId) {
        if (teamId <= 0) {
            return Optional.empty();
        }
        // 成员维护的锁前/锁后探测都走这条标量入口；不能让 Team 实体进入一级缓存。
        return teams.findLocationByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                .map(fact -> new TeamLocation(fact.getTeamId(), fact.getDeptId(), fact.getLeaderId()));
    }

    @Override
    public boolean userInDepartment(long userId, int departmentId) {
        return userDepartments.findById(userId).filter(com.pandora.server.schema.User::isActive).filter(u -> Objects.equals(u.getDepartmentId(), departmentId)).filter(u -> departments.findByDeptIdAndStatus(departmentId, RecordStatus.ENABLED).isPresent()).isPresent();
    }

    @Override
    public boolean leadsDepartment(int departmentId, long userId) {
        return userDepartments.findById(userId).filter(com.pandora.server.schema.User::isActive)
                .filter(u -> u.getPosition()==com.pandora.server.schema.Position.DEPT_HEAD && Objects.equals(u.getDepartmentId(),departmentId) && u.getTeamId()==null)
                .flatMap(u -> departments.findByDeptIdAndStatus(departmentId, RecordStatus.ENABLED))
                .map(Department::getLeaderId)
                .filter(leaderId -> leaderId != null && leaderId == userId)
                .isPresent();
    }

    @Override
    public boolean ownsTeam(int teamId, long userId) {
        return userDepartments.findById(userId).filter(com.pandora.server.schema.User::isActive)
                .filter(u -> u.getPosition()==com.pandora.server.schema.Position.TEAM_LEAD && Objects.equals(u.getTeamId(),teamId))
                .flatMap(u -> teamFact(teamId).filter(t -> Objects.equals(u.getDepartmentId(),t.deptId())))
                .map(TeamFact::leaderId)
                .filter(leaderId -> leaderId == userId)
                .isPresent();
    }

    private Optional<TeamFact> teamFact(int teamId) {
        if (teamId <= 0) {
            return Optional.empty();
        }
        return teams.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                .filter(t -> departments.findByDeptIdAndStatus(t.getDeptId(), RecordStatus.ENABLED).isPresent())
                .map(t -> new TeamFact(t.getTeamId(), t.getDeptId(), t.getLeaderId()));
    }
}
