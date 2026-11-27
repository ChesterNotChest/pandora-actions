package com.pandora.server.services.UserDepartmentModule;
import com.pandora.server.services.UserDepartmentModule.UserAffiliationFacts;
import com.pandora.server.repositories.*;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.services.RolePermissionModule.OrganizationPositionLimits;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
@Component
@Transactional(readOnly=true)
public class OrganizationAffiliationFacts implements UserAffiliationFacts {
    private final UserRepository users; private final DepartmentRepository departments; private final TeamRepository teams;
    public OrganizationAffiliationFacts(UserRepository users,DepartmentRepository departments,TeamRepository teams){this.users=users;this.departments=departments;this.teams=teams;}
    public Affiliations find(long id){
        var user=users.findById(id).filter(User::isActive).orElse(null);if(user==null)return Affiliations.empty();
        var d=user.getDepartmentId()==null?null:departments.findByDeptIdAndStatus(user.getDepartmentId(),RecordStatus.ENABLED).orElse(null);
        var t=d==null||user.getTeamId()==null?null:teams.findByTeamIdAndStatus(user.getTeamId(),RecordStatus.ENABLED).filter(v->Objects.equals(v.getDeptId(),d.getDeptId())).orElse(null);
        return new Affiliations(d==null?List.of():List.of(new DepartmentSummary(d.getDeptId(),d.getDeptName(),d.getLeaderId())),
            t==null?List.of():List.of(new TeamSummary(t.getTeamId(),t.getTeamName(),t.getDeptId(),t.getLeaderId())),
            d!=null&&Objects.equals(d.getLeaderId(),id)?List.of(d.getDeptId()):List.of(),
            t!=null&&Objects.equals(t.getLeaderId(),id)?List.of(t.getTeamId()):List.of());
    }
    public boolean fitsPosition(long id,Position position){
        var facts=find(id);
        return (facts.departments().isEmpty()||OrganizationPositionLimits.allowsDepartmentMember(position.role()))
            &&(facts.teams().isEmpty()||OrganizationPositionLimits.allowsTeamMember(position.role()))
            &&(facts.ledDepartmentIds().isEmpty()||position==Position.DEPT_HEAD)
            &&(facts.ledTeamIds().isEmpty()||position==Position.TEAM_LEAD);
    }
}
