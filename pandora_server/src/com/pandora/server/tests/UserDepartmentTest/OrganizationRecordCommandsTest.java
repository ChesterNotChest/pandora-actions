package com.pandora.server.tests.UserDepartmentTest;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.CurrentOperatorProvider;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.tests.shared.OrganizationFixtures;



import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.*;
import org.springframework.test.util.ReflectionTestUtils;
import java.util.*;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;

/** Record creation/rename boundaries, independently of appointment and affiliation commands. */
public class OrganizationRecordCommandsTest {
    DepartmentRepository departments;TeamRepository teams;UserFacts users;
    PermissionService permissions;CurrentOperatorProvider current;OrganizationPersonnelOperations personnel;
    DepartmentService departmentService;TeamService teamService;
    UserFact actor;Department department;Team team;
    @BeforeEach void setup(){
        departments=mock(DepartmentRepository.class);teams=mock(TeamRepository.class);users=mock(UserFacts.class);
        permissions=mock(PermissionService.class);current=mock(CurrentOperatorProvider.class);personnel=mock(OrganizationPersonnelOperations.class);
        actor=new UserFact(1L,Role.ADMIN);when(current.currentOperator()).thenAnswer(a->actor);
        when(personnel.begin(any(UserFact.class))).thenAnswer(a->a.getArgument(0));
        when(personnel.refreshLocked(any())).thenAnswer(a->a.getArgument(0));
        department=OrganizationFixtures.department(10,"D",null);team=OrganizationFixtures.team(11,"T",10,null);
        when(departments.findByDeptIdAndStatus(eq(10),eq(RecordStatus.ENABLED))).thenReturn(Optional.of(department));
        when(teams.findByTeamIdAndStatus(eq(11),eq(RecordStatus.ENABLED))).thenReturn(Optional.of(team));
        when(departments.lockByDeptIdAndStatus(eq(10),any())).thenReturn(1);
        when(departments.save(any())).thenAnswer(a->{Department d=a.getArgument(0);ReflectionTestUtils.setField(d,"deptId",10);return d;});
        when(teams.save(any())).thenAnswer(a->{Team t=a.getArgument(0);ReflectionTestUtils.setField(t,"teamId",11);return t;});
        departmentService=new DepartmentService(departments,users,permissions,current,personnel,new OrganizationCommandPermission(),AdminAuditRecorder.NOOP);
        teamService=new TeamService(teams,departmentService,users,permissions,current,personnel,new OrganizationCommandPermission(),AdminAuditRecorder.NOOP);
    }
    @Test void founderCreatesDepartmentWithoutAppointment(){
        actor=new UserFact(1L,Role.FOUNDER);
        var result=departmentService.createDepartment(new CreateDepartmentRequest(" New "));
        assertThat(result.deptName()).isEqualTo("New");assertThat(result.leaderId()).isNull();
        verify(personnel).organizationChanged(actor,Set.of(),Set.of(10));
        verify(personnel,never()).appointDepartmentLeader(any(),any(),any());
    }
    @Test void namesAndMissingDepartmentValidateBeforePermissionOrLookup(){
        actor=new UserFact(1L,Role.EMPLOYEE);
        assertThatThrownBy(()->departmentService.createDepartment(new CreateDepartmentRequest(" "))).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("VALIDATION_FAILED");
        assertThatThrownBy(()->teamService.createTeam(new CreateTeamRequest("T",null))).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("VALIDATION_FAILED");
        verifyNoInteractions(departments,teams,personnel);
    }
    @Test void unauthorizedCreationDoesNotReadTargets(){
        actor=new UserFact(1L,Role.EMPLOYEE);
        assertThatThrownBy(()->departmentService.createDepartment(new CreateDepartmentRequest("D"))).isInstanceOf(BusinessException.class);
        assertThatThrownBy(()->teamService.createTeam(new CreateTeamRequest("T",10))).isInstanceOf(BusinessException.class);
        verifyNoInteractions(departments,teams,personnel);
    }
    @Test void departmentHeadCreatesOnlyInOwnDepartmentAndNoLeader(){
        actor=new UserFact(1L,Role.DEPARTMENT_HEAD);department.setLeaderId(1L);
        var result=teamService.createTeam(new CreateTeamRequest(" New ",10));
        assertThat(result.teamName()).isEqualTo("New");assertThat(result.deptId()).isEqualTo(10);assertThat(result.leaderId()).isNull();
        verify(personnel).organizationChanged(actor,Set.of(),Set.of(10));
        clearInvocations(teams);department.setLeaderId(2L);
        assertThatThrownBy(()->teamService.createTeam(new CreateTeamRequest("Other",10))).isInstanceOf(BusinessException.class);
        verify(teams,never()).save(any());
    }
    @Test void missingWriteTargetsDistinguishGlobalAndScopedActors(){
        when(departments.findByDeptIdAndStatus(eq(99),any())).thenReturn(Optional.empty());
        assertThatThrownBy(()->departmentService.updateDepartment(99,new UpdateDepartmentRequest("D"))).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("NOT_FOUND");
        actor=new UserFact(1L,Role.DEPARTMENT_HEAD);
        assertThatThrownBy(()->departmentService.updateDepartment(99,new UpdateDepartmentRequest("D"))).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("FORBIDDEN");
    }
    @Test void nameOnlyRenamePreservesAppointmentsAndDoesNotCorrectResources(){
        actor=new UserFact(1L,Role.DEPARTMENT_HEAD);department.setLeaderId(1L);team.setLeaderId(2L);
        departmentService.updateDepartment(10,new UpdateDepartmentRequest("Renamed"));
        teamService.updateTeam(11,new UpdateTeamRequest("Renamed team"));
        assertThat(department.getLeaderId()).isEqualTo(1L);assertThat(team.getLeaderId()).isEqualTo(2L);
        assertThat(team.getDeptId()).isEqualTo(10);
        verify(personnel,never()).organizationChanged(any(),any(),any());
    }
    @Test void teamLeadRenamesOwnTeamButCannotRenameForeignTeamOrAppoint(){
        actor=new UserFact(1L,Role.TEAM_LEAD);team.setLeaderId(1L);
        teamService.updateTeam(11,new UpdateTeamRequest("Own"));assertThat(team.getTeamName()).isEqualTo("Own");
        team.setLeaderId(2L);
        assertThatThrownBy(()->teamService.updateTeam(11,new UpdateTeamRequest("Foreign"))).isInstanceOf(BusinessException.class);
        assertThat(team.getTeamName()).isEqualTo("Own");
    }
}
