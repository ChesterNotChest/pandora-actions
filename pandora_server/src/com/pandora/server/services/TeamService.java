package com.pandora.server.services;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.CurrentOperatorProvider;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.shared.BusinessException;



import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.data.domain.PageRequest;
import java.util.*;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;

@Service
public class TeamService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private void invalidateAuthorization() {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.AUTHORIZATION);
    }
    private final TeamRepository teams;
    private final DepartmentService departments;
    private final UserFacts users;
    private final PermissionService permissions;
    private final CurrentOperatorProvider current;
    private final OrganizationPersonnelOperations personnel;
    private final OrganizationCommandPermission commandPermission;
    private final AdminAuditRecorder audit;
    public TeamService(TeamRepository teams,DepartmentService departments,UserFacts users,PermissionService permissions,
            CurrentOperatorProvider current,OrganizationPersonnelOperations personnel,OrganizationCommandPermission commandPermission, AdminAuditRecorder audit) {
        this.teams=teams;this.departments=departments;this.users=users;this.permissions=permissions;
        this.current=current;this.personnel=personnel;this.commandPermission=commandPermission;this.audit=audit;
    }
    @Transactional(readOnly=true)
    public PageResult<TeamSummary> readTeams(String name,Integer page,Integer size){
        view(); int safePage=DepartmentService.page(page); int safeSize=DepartmentService.size(size);
        Paging.requireSafeOffset(safePage, safeSize);
        var request=PageRequest.of(safePage, safeSize);
        var result=teams.findSummaries(RecordStatus.ENABLED,name==null?"":name.trim(),request);
        return PageResult.of(result.getContent(),request.getPageNumber(),request.getPageSize(),result.getTotalElements());
    }
    @Transactional(readOnly=true)
    public CountResult countTeams(){view();return new CountResult(teams.countByStatus(RecordStatus.ENABLED));}
    @Transactional(readOnly=true)
    public TeamDetail readTeam(Integer id){view();return detail(enabled(id).orElseThrow(BusinessException::notFound));}
    @Transactional
    public TeamDetail createTeam(CreateTeamRequest request){
        invalidateAuthorization();
        var auditActor=current.currentOperator();
        var failure=AuditEvent.failure(auditActor.id(),AuditAction.TEAM_CREATE,null,AuditSnapshot.empty());
        try {
            String name=name(request.teamName());
            if(request.deptId()==null||request.deptId()<=0)throw BusinessException.invalid("deptId","请选择部门");
            var actor=current.currentOperator();commandPermission.requireDepartmentBase(actor);actor=personnel.begin(actor);commandPermission.requireDepartmentBase(actor);
            var lockedActor=actor; Department d=departments.findEnabledDepartment(request.deptId()).orElseThrow(()->missing(lockedActor));
            manage(actor,d);d=personnel.refreshLocked(departments.lockEnabledDepartment(d.getDeptId()));manage(actor,d);
            var t=teams.save(new Team(name,d.getDeptId(),null));
            personnel.organizationChanged(actor,Set.of(),Set.of(d.getDeptId()));
            audit.record(actor.id(),AuditAction.TEAM_CREATE,t.getTeamId().longValue(),AuditSnapshots.team(t));return detail(t);
        } catch(RuntimeException ex){audit.failure(failure,ex);throw ex;}
    }
    @Transactional
    public TeamDetail updateTeam(Integer id,UpdateTeamRequest request){
        invalidateAuthorization();
        var auditActor=current.currentOperator();
        var failure=AuditEvent.failure(auditActor.id(),AuditAction.TEAM_UPDATE,id==null?null:id.longValue(),AuditSnapshot.empty());
        try {
            String name=name(request.teamName());var actor=current.currentOperator();commandPermission.requireTeamBase(actor);
            actor=personnel.begin(actor);commandPermission.requireTeamBase(actor);var lockedActor=actor;var t=enabled(id).orElseThrow(()->missing(lockedActor));
            Department d=departments.findEnabledDepartment(t.getDeptId()).orElseThrow(()->missing(lockedActor));
            if(actor.role()==Role.TEAM_LEAD){
                if(!Objects.equals(t.getLeaderId(),actor.id()))throw BusinessException.forbidden();
                permissions.require(actor,PermissionOperation.edit,PermissionResource.team,
                    new ResourceFacts(users.findUserFact(actor.id()).orElse(null),List.of()));
            }else manage(actor,d);
            departments.lockEnabledDepartment(d.getDeptId());teams.lockByTeamId(id);
            t=personnel.refreshLocked(t);d=personnel.refreshLocked(d);
            if(actor.role()==Role.TEAM_LEAD){if(!Objects.equals(t.getLeaderId(),actor.id()))throw BusinessException.forbidden();}else manage(actor,d);
            if(!Objects.equals(name,t.getTeamName())){var before=AuditSnapshots.team(t);t.setTeamName(name);teams.save(t);audit.record(actor.id(),AuditAction.TEAM_UPDATE,t.getTeamId().longValue(),before,AuditSnapshots.team(t));}return detail(t);
        } catch(RuntimeException ex){audit.failure(failure,ex);throw ex;}
    }
    @Transactional public void deleteTeam(Integer id){personnel.disableTeam(current.currentOperator(),id);}
    @Transactional public void appointLeader(Integer id,Long userId){personnel.appointTeamLeader(current.currentOperator(),id,userId);}
    @Transactional public void clearLeader(Integer id){personnel.clearTeamLeader(current.currentOperator(),id);}
    @Transactional(readOnly=true)
    public Optional<TeamFact> findEnabledTeamFact(Integer id){return enabled(id).filter(t->departments.findEnabledDepartment(t.getDeptId()).isPresent()).map(t->new TeamFact(t.getTeamId(),t.getDeptId(),t.getLeaderId()));}
    @Transactional(readOnly=true)
    public Optional<TeamFact> findEnabledTeamLocation(Integer id){return id==null||id<=0?Optional.empty():teams.findLocationByTeamIdAndStatus(id,RecordStatus.ENABLED).map(t->new TeamFact(t.getTeamId(),t.getDeptId(),t.getLeaderId()));}
    @Transactional(readOnly=true)
    public List<Integer> enabledTeamIdsOfDepartment(Integer id){return departments.findEnabledDepartment(id).isEmpty()?List.of():teams.findByDeptIdAndStatus(id,RecordStatus.ENABLED).stream().map(Team::getTeamId).toList();}
    public record TeamFact(int teamId,int deptId,Long leaderId){}
    private Optional<Team> enabled(Integer id){return id==null||id<=0?Optional.empty():teams.findByTeamIdAndStatus(id,RecordStatus.ENABLED);}
    private void manage(UserFact actor,Department d){if(!commandPermission.isGlobal(actor)&&!Objects.equals(actor.id(),d.getLeaderId()))throw BusinessException.forbidden();}
    private BusinessException missing(UserFact actor){return commandPermission.isGlobal(actor)?BusinessException.notFound():BusinessException.forbidden();}
    private void view(){permissions.require(current.currentOperator(),PermissionOperation.view,PermissionResource.team,new ResourceFacts(null,List.of()));}
    private TeamDetail detail(Team t){return new TeamDetail(t.getTeamId(),t.getTeamName(),t.getDeptId(),departments.findEnabledDepartment(t.getDeptId()).map(Department::getDeptName).orElse(null),t.getLeaderId(),t.getLeaderId()==null?null:users.realNameOf(t.getLeaderId()).orElse(null),t.getStatus().name(),t.getCreatedAt());}
    private static String name(String value){if(value==null||value.isBlank()||value.trim().length()>64)throw BusinessException.invalid("teamName","名称须为1至64个字符");return value.trim();}
}
