package com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.services.UserTeamModule.TeamMembershipPort;
import com.pandora.server.repositories.*;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import java.util.Objects;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
/** Narrow effective-membership fact from the sole user affiliation; no relationship-table fallback. */
@Component
public class UserTeamMembershipAdapter implements TeamMembershipPort {
    private final UserRepository users;private final DepartmentRepository departments;private final TeamRepository teams;
    public UserTeamMembershipAdapter(UserRepository users,DepartmentRepository departments,TeamRepository teams){this.users=users;this.departments=departments;this.teams=teams;}
    public boolean memberOfDepartmentTeam(Long userId,Integer deptId){
        if(userId==null||deptId==null)return false;
        return users.effectiveTeamIdInDepartment(userId,deptId).isPresent();
    }
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY) public int lockMemberOfDepartmentTeam(Long userId,Integer deptId){
        if(userId==null||deptId==null)return 0;
        users.lockById(userId);departments.lockByDeptId(deptId);
        users.effectiveTeamIdInDepartment(userId,deptId).ifPresent(teams::lockByTeamId);
        return memberOfDepartmentTeam(userId,deptId)?1:0;
    }
}
