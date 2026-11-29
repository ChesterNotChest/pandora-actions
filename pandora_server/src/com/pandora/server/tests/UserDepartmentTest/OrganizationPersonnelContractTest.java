package com.pandora.server.tests.UserDepartmentTest;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.tests.shared.OrganizationFixtures;



import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import jakarta.persistence.EntityManager;
import jakarta.persistence.TypedQuery;
import org.junit.jupiter.api.*;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.test.util.ReflectionTestUtils;
import java.util.*;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;

/** Atomic command contracts; repository maps model current facts, not legacy relationship rows. */
public class OrganizationPersonnelContractTest {
    UserRepository users; DepartmentRepository departments; TeamRepository teams;
    OrganizationWriteGuardRepository guard; UserLifecycleLockPort locks;
    OrganizationResourceRepairPort repair; SessionRevocation sessions; EntityManager em;
    TaskTopOrderService cleaner;
    TypedQuery<Long> responsibilityQuery;
    OrganizationPersonnelService service;
    Map<Long,User> people; Map<Integer,Department> ds; Map<Integer,Team> ts;
    UserFact admin = new UserFact(1L,Role.ADMIN);
    @BeforeEach void setup() {
        users=mock(UserRepository.class); departments=mock(DepartmentRepository.class); teams=mock(TeamRepository.class);
        guard=mock(OrganizationWriteGuardRepository.class); locks=mock(UserLifecycleLockPort.class);
        repair=mock(OrganizationResourceRepairPort.class);sessions=mock(SessionRevocation.class);em=mock(EntityManager.class);
        responsibilityQuery=mock(TypedQuery.class);
        when(em.createQuery(anyString(),eq(Long.class))).thenReturn(responsibilityQuery);
        when(responsibilityQuery.setParameter(anyString(),any())).thenReturn(responsibilityQuery);
        when(responsibilityQuery.setMaxResults(anyInt())).thenReturn(responsibilityQuery);
        when(responsibilityQuery.getResultList()).thenReturn(List.of());
        TypedQuery<Integer> departmentQuery = mock(TypedQuery.class);
        when(em.createQuery(anyString(),eq(Integer.class))).thenReturn(departmentQuery);
        when(departmentQuery.setParameter(anyString(),any())).thenReturn(departmentQuery);
        when(departmentQuery.getResultList()).thenReturn(List.of());
        cleaner=mock(TaskTopOrderService.class);
        people=new HashMap<>();ds=new HashMap<>();ts=new HashMap<>();
        add(1,Position.ADMIN,null,null);add(2,Position.FOUNDER,null,null);add(3,Position.STAFF,null,null);
        ds.put(10,OrganizationFixtures.department(10,"A",null));ds.put(20,OrganizationFixtures.department(20,"B",null));
        ts.put(11,OrganizationFixtures.team(11,"A1",10,null));ts.put(21,OrganizationFixtures.team(21,"B1",20,null));
        when(guard.lock()).thenReturn(1);
        when(users.findById(anyLong())).thenAnswer(a->Optional.ofNullable(people.get(a.getArgument(0))));
        when(users.save(any())).thenAnswer(a->a.getArgument(0));
        when(users.findByDepartmentIdOrderByIdAsc(anyInt())).thenAnswer(a->people.values().stream().filter(u->Objects.equals(u.getDepartmentId(),a.getArgument(0))).sorted(Comparator.comparing(User::getId)).toList());
        when(users.findByTeamIdOrderByIdAsc(anyInt())).thenAnswer(a->people.values().stream().filter(u->Objects.equals(u.getTeamId(),a.getArgument(0))).sorted(Comparator.comparing(User::getId)).toList());
        when(departments.findByDeptId(anyInt())).thenAnswer(a->Optional.ofNullable(ds.get(a.getArgument(0))));
        when(departments.findByDeptIdAndStatus(anyInt(),any())).thenAnswer(a->Optional.ofNullable(ds.get(a.getArgument(0))).filter(d->d.getStatus()==a.getArgument(1)));
        when(teams.findByTeamId(anyInt())).thenAnswer(a->Optional.ofNullable(ts.get(a.getArgument(0))));
        when(teams.findByTeamIdAndStatus(anyInt(),any())).thenAnswer(a->Optional.ofNullable(ts.get(a.getArgument(0))).filter(t->t.getStatus()==a.getArgument(1)));
        when(teams.findByDeptIdOrderByTeamIdAsc(anyInt())).thenAnswer(a->ts.values().stream().filter(t->Objects.equals(t.getDeptId(),a.getArgument(0))).toList());
        when(departments.findDeptIdsByLeaderId(anyLong())).thenAnswer(a->ds.values().stream().filter(d->Objects.equals(d.getLeaderId(),a.getArgument(0))).map(Department::getDeptId).sorted().toList());
        when(teams.findTeamIdsByLeaderId(anyLong())).thenAnswer(a->ts.values().stream().filter(t->Objects.equals(t.getLeaderId(),a.getArgument(0))).map(Team::getTeamId).sorted().toList());
        when(teams.findDeptIdsByTeamIdIn(any())).thenAnswer(a->((Collection<Integer>)a.getArgument(0)).stream().map(ts::get).map(Team::getDeptId).toList());
        when(departments.clearLeaderByLeaderId(anyLong())).thenAnswer(a->{int n=0;for(var d:ds.values())if(Objects.equals(d.getLeaderId(),a.getArgument(0))){d.setLeaderId(null);n++;}return n;});
        when(teams.clearLeaderByLeaderId(anyLong())).thenAnswer(a->{int n=0;for(var t:ts.values())if(Objects.equals(t.getLeaderId(),a.getArgument(0))){t.setLeaderId(null);n++;}return n;});
        service=new OrganizationPersonnelService(new OrganizationPersonnelOperations(users,departments,teams,guard,locks, new com.pandora.server.repositories.shared.PersistenceContextRepository(em),new OrganizationCommandPermission(),repair,sessions,AdminAuditRecorder.NOOP,cleaner));
    }
    User add(long id,Position p,Integer d,Integer t){var u=new User("u"+id,"人员",p);ReflectionTestUtils.setField(u,"id",id);u.setDepartmentId(d);u.setTeamId(t);people.put(id,u);return u;}
    void state(long id,Integer d,Integer t,Position p){var u=people.get(id);assertThat(u.getDepartmentId()).isEqualTo(d);assertThat(u.getTeamId()).isEqualTo(t);assertThat(u.getPosition()).isEqualTo(p);}
    void repairedOnce(){verify(repair).repair(any());}

    @Test void openResponsibilitiesBlockDepartureAndMovesBeforeAnyMutation() {
        people.get(3L).setDepartmentId(10);
        when(responsibilityQuery.getResultList()).thenReturn(List.of(42L));
        for (Runnable command : List.<Runnable>of(
                () -> service.disable(admin, 3L),
                () -> service.assignDepartment(admin, 3L, 20),
                () -> service.clearDepartment(admin, 3L),
                () -> service.assignTeam(admin, 3L, 21),
                () -> service.appointDepartmentLeader(admin, 20, 3L),
                () -> service.appointTeamLeader(admin, 21, 3L))) {
            assertThatThrownBy(command::run).isInstanceOf(BusinessException.class)
                    .extracting(e -> ((BusinessException)e).code()).isEqualTo("STATE_CONFLICT");
            state(3,10,null,Position.STAFF);
        }
        verifyNoInteractions(repair, sessions);
        service.assignTeam(admin, 3L, 11);
        state(3,10,11,Position.STAFF);
    }

    @Test void successionCandidatesAreLockedBeforeDepartments() {
        people.get(3L).setDepartmentId(10);
        User head = add(4, Position.DEPT_HEAD, 10, null);
        ds.get(10).setLeaderId(4L);
        TypedQuery<Integer> query = em.createQuery("unused", Integer.class);
        when(query.getResultList()).thenReturn(List.of(10));
        when(users.findByPosition(Position.FOUNDER)).thenReturn(List.of(people.get(2L)));
        service.clearDepartment(admin, 3L);
        var order = inOrder(locks, departments);
        order.verify(locks).lock(2L);
        order.verify(locks).lock(3L);
        order.verify(locks).lock(head.getId());
        order.verify(departments).lockByDeptId(10);
    }

    @Test void departmentAssignments(){service.assignTeam(admin,3L,11);service.assignDepartment(admin,3L,20);state(3,20,null,Position.STAFF);verify(repair,times(2)).repair(any());}
    @Test void departmentAssignmentsSameDepartmentDemotes(){service.appointDepartmentLeader(admin,10,3L);clearInvocations(repair);service.assignDepartment(admin,3L,10);state(3,10,null,Position.STAFF);assertThat(ds.get(10).getLeaderId()).isNull();repairedOnce();}
    @Test void departmentAssignmentsNoop(){service.assignDepartment(admin,3L,10);clearInvocations(repair);service.assignDepartment(admin,3L,10);state(3,10,null,Position.STAFF);verifyNoInteractions(repair);}
    @Test void departmentAssignmentsPoolAndNoop(){service.assignDepartment(admin,3L,10);service.clearDepartment(admin,3L);clearInvocations(repair);service.clearDepartment(admin,3L);state(3,null,null,Position.STAFF);verifyNoInteractions(repair);}
    @Test void teamAssignments(){service.assignTeam(admin,3L,11);service.assignTeam(admin,3L,21);state(3,20,21,Position.STAFF);verify(repair,times(2)).repair(any());}
    @Test void teamAssignmentsRemovalRetainsDepartment(){service.appointTeamLeader(admin,11,3L);clearInvocations(repair);service.clearTeam(admin,3L);state(3,10,null,Position.STAFF);assertThat(ts.get(11).getLeaderId()).isNull();repairedOnce();}
    @Test void teamAssignmentsSameTeamDemotes(){service.appointTeamLeader(admin,11,3L);service.assignTeam(admin,3L,11);state(3,10,11,Position.STAFF);assertThat(ts.get(11).getLeaderId()).isNull();}
    @Test void teamAssignmentsNoopDoesNotRepair(){service.assignTeam(admin,3L,11);clearInvocations(repair);service.assignTeam(admin,3L,11);verifyNoInteractions(repair);}
    @Test void teamRemovalDoesNotDemoteDepartmentHead(){service.appointDepartmentLeader(admin,10,3L);clearInvocations(repair);service.clearTeam(admin,3L);state(3,10,null,Position.DEPT_HEAD);verifyNoInteractions(repair);}
    @Test void teamRemovalRejectsEmptyFieldWithResidualLeaderSlot(){
        people.get(3L).setDepartmentId(10);people.get(3L).setPosition(Position.TEAM_LEAD);
        ts.get(11).setLeaderId(3L);
        assertThatThrownBy(()->service.clearTeam(admin,3L)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).code()).isEqualTo("STATE_CONFLICT");
        assertThat(ts.get(11).getLeaderId()).isEqualTo(3L);state(3,10,null,Position.TEAM_LEAD);
        verify(locks).lock(3L);verifyNoInteractions(repair,sessions);
    }
    @Test void teamRemovalRejectsRoleWithoutSlot(){
        people.get(3L).setPosition(Position.TEAM_LEAD);
        assertThatThrownBy(()->service.clearTeam(admin,3L)).isInstanceOf(BusinessException.class);
        state(3,null,null,Position.TEAM_LEAD);verifyNoInteractions(repair);
    }
    @Test void departmentCommands(){service.appointTeamLeader(admin,11,3L);service.appointDepartmentLeader(admin,20,3L);state(3,20,null,Position.DEPT_HEAD);assertThat(ts.get(11).getLeaderId()).isNull();assertThat(ds.get(20).getLeaderId()).isEqualTo(3L);}
    @Test void departmentCommandsReplacement(){add(4,Position.STAFF,null,null);service.appointDepartmentLeader(admin,10,3L);service.appointDepartmentLeader(admin,10,4L);state(3,10,null,Position.STAFF);state(4,10,null,Position.DEPT_HEAD);}
    @Test void departmentCommandsClearAndNoop(){service.appointDepartmentLeader(admin,10,3L);service.clearDepartmentLeader(admin,10);clearInvocations(repair);service.clearDepartmentLeader(admin,10);state(3,10,null,Position.STAFF);verifyNoInteractions(repair);}
    @Test void departmentCommandsAppointmentNoop(){service.appointDepartmentLeader(admin,10,3L);clearInvocations(repair);service.appointDepartmentLeader(admin,10,3L);verifyNoInteractions(repair);}
    @Test void teamCommands(){service.appointDepartmentLeader(admin,20,3L);service.appointTeamLeader(admin,11,3L);state(3,10,11,Position.TEAM_LEAD);assertThat(ds.get(20).getLeaderId()).isNull();}
    @Test void teamCommandsReplacement(){add(4,Position.STAFF,null,null);service.appointTeamLeader(admin,11,3L);service.appointTeamLeader(admin,11,4L);state(3,10,11,Position.STAFF);state(4,10,11,Position.TEAM_LEAD);}
    @Test void teamCommandsClearAndNoop(){service.appointTeamLeader(admin,11,3L);service.clearTeamLeader(admin,11);clearInvocations(repair);service.clearTeamLeader(admin,11);state(3,10,11,Position.STAFF);verifyNoInteractions(repair);}
    @Test void teamCommandsAppointmentNoop(){service.appointTeamLeader(admin,11,3L);clearInvocations(repair);service.appointTeamLeader(admin,11,3L);verifyNoInteractions(repair);}
    @Test void userLifecycle(){service.appointTeamLeader(admin,11,3L);service.disable(admin,3L);state(3,10,11,Position.STAFF);assertThat(people.get(3L).isActive()).isFalse();assertThat(ts.get(11).getLeaderId()).isNull();service.restore(admin,3L);state(3,null,null,Position.STAFF);assertThat(people.get(3L).isActive()).isTrue();verify(sessions,times(2)).revokeAllOf(3L);}
    @Test void userLifecycleRepeatedRestoreDoesNotUndoAppointment(){service.disable(admin,3L);service.restore(admin,3L);service.appointTeamLeader(admin,11,3L);clearInvocations(repair,sessions);service.restore(admin,3L);state(3,10,11,Position.TEAM_LEAD);verifyNoInteractions(repair,sessions);}
    @Test void restorePreservesPasswordAndClearsHistoryAffiliation(){
        people.get(3L).setPasswordHash("existing-hash");
        service.appointTeamLeader(admin,11,3L);service.disable(admin,3L);
        assertThat(people.get(3L).getTeamId()).isEqualTo(11);
        clearInvocations(repair,sessions);service.restore(admin,3L);
        state(3,null,null,Position.STAFF);
        assertThat(people.get(3L).getPasswordHash()).isEqualTo("existing-hash");
        assertThat(ts.get(11).getLeaderId()).isNull();
        verify(sessions).revokeAllOf(3L);repairedOnce();
    }
    @Test void userLifecycleRepeatedDisableClearsResidualSlot(){service.disable(admin,3L);ds.get(10).setLeaderId(3L);clearInvocations(repair);service.disable(admin,3L);assertThat(ds.get(10).getLeaderId()).isNull();repairedOnce();}
    @Test void userLifecycleDepartedCannotBeAssigned(){service.disable(admin,3L);clearInvocations(repair);assertThatThrownBy(()->service.assignTeam(admin,3L,11)).isInstanceOf(BusinessException.class);verifyNoInteractions(repair);}
    @Test void departmentCommandsArchiveIncludesDeparted(){service.assignTeam(admin,3L,11);add(4,Position.STAFF,10,11).setStatus(AccountStatus.DISABLED);clearInvocations(repair);service.archiveDepartment(admin,10);state(3,null,null,Position.STAFF);state(4,null,null,Position.STAFF);assertThat(people.get(4L).isActive()).isFalse();assertThat(ds.get(10).getStatus()).isEqualTo(RecordStatus.DISABLED);assertThat(ts.get(11).getStatus()).isEqualTo(RecordStatus.DISABLED);assertThat(ds.get(20).getStatus()).isEqualTo(RecordStatus.ENABLED);verify(repair).repair(new OrganizationResourceRepairPort.Change(admin.id(),Set.of(3L,4L),Set.of(10),Set.of(10)));}
    @Test void teamCommandsDeleteIncludesDeparted(){service.assignTeam(admin,3L,11);add(4,Position.STAFF,10,11).setStatus(AccountStatus.DISABLED);service.disableTeam(admin,11);state(3,10,null,Position.STAFF);state(4,10,null,Position.STAFF);assertThat(ts.get(11).getStatus()).isEqualTo(RecordStatus.DISABLED);assertThat(ds.get(10).getStatus()).isEqualTo(RecordStatus.ENABLED);}
    @Test void organizationAuthorizationDepartmentHeadOwnScope(){
        add(4,Position.DEPT_HEAD,10,null);ds.get(10).setLeaderId(4L);var head=new UserFact(4L,Role.DEPARTMENT_HEAD);
        service.assignDepartment(head,3L,10);state(3,10,null,Position.STAFF);service.appointTeamLeader(head,11,3L);state(3,10,11,Position.TEAM_LEAD);
        assertThatThrownBy(()->service.assignDepartment(head,3L,20)).isInstanceOf(BusinessException.class);state(3,10,11,Position.TEAM_LEAD);
    }
    @Test void organizationAuthorizationTeamLeadOwnAndForeign(){
        service.appointTeamLeader(admin,11,3L);add(4,Position.STAFF,null,null);var lead=new UserFact(3L,Role.TEAM_LEAD);
        service.assignTeam(lead,4L,11);state(4,10,11,Position.STAFF);
        assertThatThrownBy(()->service.assignTeam(lead,4L,21)).isInstanceOf(BusinessException.class);state(4,10,11,Position.STAFF);
        service.clearTeam(lead,4L);state(4,10,null,Position.STAFF);
    }
    @Test void organizationAuthorizationDirtySlotRejectedWithoutRepair(){
        add(4,Position.DEPT_HEAD,10,null);ds.get(20).setLeaderId(4L);
        assertThatThrownBy(()->service.assignDepartment(new UserFact(4L,Role.DEPARTMENT_HEAD),3L,20)).isInstanceOf(BusinessException.class);verifyNoInteractions(repair);
    }
    @Test void organizationAuthorizationSourceAndTarget(){add(4,Position.DEPT_HEAD,10,null);ds.get(10).setLeaderId(4L);add(5,Position.DEPT_HEAD,20,null);ds.get(20).setLeaderId(5L);service.assignDepartment(admin,3L,20);clearInvocations(repair);assertThatThrownBy(()->service.assignDepartment(new UserFact(4L,Role.DEPARTMENT_HEAD),3L,10)).isInstanceOf(BusinessException.class);state(3,20,null,Position.STAFF);verifyNoInteractions(repair);}
    @Test void organizationAuthorizationTeamLeadCannotAppoint(){service.appointTeamLeader(admin,11,3L);assertThatThrownBy(()->service.appointTeamLeader(new UserFact(3L,Role.TEAM_LEAD),11,3L)).isInstanceOf(BusinessException.class);}
    @ParameterizedTest @EnumSource(value=Position.class,names={"ADMIN","FOUNDER"}) void organizationAuthorizationTopExcluded(Position p){add(9,p,null,null);assertThatThrownBy(()->service.assignDepartment(admin,9L,10)).isInstanceOf(BusinessException.class);assertThatThrownBy(()->service.disable(admin,9L)).isInstanceOf(BusinessException.class);assertThatThrownBy(()->service.assignTeam(admin,9L,11)).isInstanceOf(BusinessException.class);assertThatThrownBy(()->service.appointDepartmentLeader(admin,10,9L)).isInstanceOf(BusinessException.class);assertThatThrownBy(()->service.appointTeamLeader(admin,11,9L)).isInstanceOf(BusinessException.class);state(9,null,null,p);verifyNoInteractions(repair);}
    @Test void organizationAuthorizationUsesCurrentActor(){people.get(1L).setPosition(Position.STAFF);assertThatThrownBy(()->service.assignDepartment(admin,3L,10)).isInstanceOf(BusinessException.class);verifyNoInteractions(repair);}
    @Test void organizationAuthorizationMissingTargets(){
        assertThatThrownBy(()->service.assignDepartment(admin,999L,10)).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("NOT_FOUND");
        assertThatThrownBy(()->service.assignDepartment(admin,3L,999)).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("NOT_FOUND");
        assertThatThrownBy(()->service.assignTeam(admin,3L,999)).isInstanceOf(BusinessException.class).extracting(e->((BusinessException)e).code()).isEqualTo("NOT_FOUND");
        verifyNoInteractions(repair);state(3,null,null,Position.STAFF);
    }
    @ParameterizedTest @EnumSource(value=Role.class,names={"TEAM_LEAD","EMPLOYEE"}) void baseNoPermissionReadsNothing(Role role){
        assertThatThrownBy(()->service.assignDepartment(new UserFact(99L,role),3L,10)).isInstanceOf(BusinessException.class);
        verifyNoInteractions(users,departments,teams,guard,repair);
    }
    @Test void organizationAuthorizationInvalidIdBeforeLookup(){assertThatThrownBy(()->service.assignDepartment(admin,3L,-1)).isInstanceOf(BusinessException.class);verifyNoInteractions(guard,repair);}
    @Test void organizationAuthorizationLocksBeforeChanges(){service.assignTeam(admin,3L,11);var order=inOrder(guard,locks,departments,teams,users,em,repair);order.verify(guard).lock();order.verify(locks).lock(3L);order.verify(departments).lockByDeptId(10);order.verify(teams).lockByTeamId(11);order.verify(users).save(people.get(3L));order.verify(em).flush();order.verify(em).clear();order.verify(repair).repair(any());}
    @Test void missingWriteGuardFailsClosed(){when(guard.lock()).thenReturn(0);assertThatThrownBy(()->service.assignDepartment(admin,3L,10)).isInstanceOf(IllegalStateException.class);verifyNoInteractions(repair);state(3,null,null,Position.STAFF);}
    @Test void missingRepairAdapterFailsClosed(){
        try(var context=new org.springframework.context.annotation.AnnotationConfigApplicationContext()){
            context.registerBean(UserRepository.class,()->users);context.registerBean(DepartmentRepository.class,()->departments);
            context.registerBean(TeamRepository.class,()->teams);context.registerBean(OrganizationWriteGuardRepository.class,()->guard);
            context.registerBean(UserLifecycleLockPort.class,()->locks);context.registerBean(EntityManager.class,()->em);
            context.registerBean(OrganizationCommandPermission.class);context.registerBean(SessionRevocation.class,()->sessions);
            context.registerBean(AdminAuditRecorder.class,()->AdminAuditRecorder.NOOP);context.register(com.pandora.server.repositories.shared.PersistenceContextRepository.class, OrganizationPersonnelOperations.class, OrganizationPersonnelService.class);
            context.registerBean(TaskTopOrderService.class,()->cleaner);
            assertThatThrownBy(context::refresh).isInstanceOf(org.springframework.beans.factory.UnsatisfiedDependencyException.class)
                    .hasMessageContaining("OrganizationResourceRepairPort");
        }
    }
    @Test void repairFailurePropagatesForTransactionRollback(){doThrow(new IllegalStateException("C failed")).when(repair).repair(any());assertThatThrownBy(()->service.assignDepartment(admin,3L,10)).isInstanceOf(IllegalStateException.class);}
    @Test void founderMayTransferAppointmentsButCannotBecomeMember(){
        var founder=new UserFact(2L,Role.FOUNDER);
        service.appointDepartmentLeader(founder,10,3L);service.appointTeamLeader(founder,21,3L);
        state(3,20,21,Position.TEAM_LEAD);assertThat(ds.get(10).getLeaderId()).isNull();
        assertThatThrownBy(()->service.assignTeam(founder,2L,11)).isInstanceOf(BusinessException.class);
        state(2,null,null,Position.FOUNDER);
    }
    @Test void departmentHeadCannotTransferForeignLeaderOrMember(){
        add(4,Position.DEPT_HEAD,10,null);ds.get(10).setLeaderId(4L);
        service.appointTeamLeader(admin,21,3L);clearInvocations(repair);
        var head=new UserFact(4L,Role.DEPARTMENT_HEAD);
        assertThatThrownBy(()->service.appointDepartmentLeader(head,10,3L)).isInstanceOf(BusinessException.class);
        assertThatThrownBy(()->service.appointTeamLeader(head,11,3L)).isInstanceOf(BusinessException.class);
        state(3,20,21,Position.TEAM_LEAD);assertThat(ts.get(21).getLeaderId()).isEqualTo(3L);
        verifyNoInteractions(repair);
    }
    @Test void dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation(){
        add(4,Position.STAFF,10,null);ds.get(10).setLeaderId(4L);
        assertThatThrownBy(()->service.appointDepartmentLeader(admin,10,3L)).isInstanceOf(BusinessException.class);
        state(3,null,null,Position.STAFF);assertThat(ds.get(10).getLeaderId()).isEqualTo(4L);
        assertThatThrownBy(()->service.assignDepartment(admin,4L,20)).isInstanceOf(BusinessException.class);
        state(4,10,null,Position.STAFF);verifyNoInteractions(repair);
    }
    @Test void archivedTargetsAreNotAssignableAndNoopDeletionDoesNotDispatch(){
        service.assignTeam(admin,3L,11);service.disableTeam(admin,11);clearInvocations(repair);
        service.disableTeam(admin,11);verifyNoInteractions(repair);
        assertThatThrownBy(()->service.assignTeam(admin,3L,11)).isInstanceOf(BusinessException.class);
        service.archiveDepartment(admin,10);clearInvocations(repair);service.archiveDepartment(admin,10);
        verifyNoInteractions(repair);state(3,null,null,Position.STAFF);
        assertThatThrownBy(()->service.assignDepartment(admin,3L,10)).isInstanceOf(BusinessException.class);
    }
    @Test void explicitCommandReplacesInactiveAffiliationWithoutSlot(){
        people.get(3L).setDepartmentId(10);people.get(3L).setTeamId(11);
        ts.get(11).setStatus(RecordStatus.DISABLED);
        service.clearTeam(admin,3L);state(3,10,null,Position.STAFF);repairedOnce();
        people.get(3L).setTeamId(11);clearInvocations(repair);
        service.assignTeam(admin,3L,21);state(3,20,21,Position.STAFF);repairedOnce();
        ds.get(10).setStatus(RecordStatus.DISABLED);
        people.get(3L).setDepartmentId(10);people.get(3L).setTeamId(11);clearInvocations(repair);
        service.clearDepartment(admin,3L);state(3,null,null,Position.STAFF);repairedOnce();
        people.get(3L).setDepartmentId(10);clearInvocations(repair);
        service.assignDepartment(admin,3L,20);state(3,20,null,Position.STAFF);repairedOnce();
        people.get(3L).setDepartmentId(10);people.get(3L).setTeamId(11);ts.get(11).setLeaderId(3L);
        service.assignTeam(admin,3L,21);
        state(3,20,21,Position.STAFF);assertThat(ts.get(11).getLeaderId()).isNull();
    }
    @Test void teamBaseNoPermissionReadsNothing(){
        var employee=new UserFact(99L,Role.EMPLOYEE);
        assertThatThrownBy(()->service.assignTeam(employee,3L,11)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).status()).isEqualTo(403);
        assertThatThrownBy(()->service.clearTeam(employee,3L)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).status()).isEqualTo(403);
        verifyNoInteractions(users,departments,teams,guard,repair);
    }
    @Test void emptyLeaderDoesNotGrantMaintenance(){
        add(4,Position.TEAM_LEAD,20,21);ts.get(21).setLeaderId(4L);
        var lead=new UserFact(4L,Role.TEAM_LEAD);
        assertThat(ts.get(11).getLeaderId()).isNull();
        assertThatThrownBy(()->service.assignTeam(lead,3L,11)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).status()).isEqualTo(403);
        assertThatThrownBy(()->service.appointTeamLeader(lead,11,3L)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).status()).isEqualTo(403);
        assertThatThrownBy(()->service.assignTeam(new UserFact(3L,Role.EMPLOYEE),3L,11)).isInstanceOf(BusinessException.class);
        state(3,null,null,Position.STAFF);assertThat(ts.get(11).getLeaderId()).isNull();verifyNoInteractions(repair);
    }

    @Test void assignmentRepairsDanglingSourceAndReleasesSlots(){
        for(Integer source:Arrays.asList(null,999,10)) {
            ds.get(10).setStatus(RecordStatus.DISABLED);
            people.get(3L).setDepartmentId(source);people.get(3L).setTeamId(999);
            people.get(3L).setPosition(Position.TEAM_LEAD);ts.get(11).setLeaderId(3L);
            clearInvocations(repair);
            service.assignDepartment(admin,3L,20);
            state(3,20,null,Position.STAFF);assertThat(ts.get(11).getLeaderId()).isNull();repairedOnce();
            clearInvocations(repair);service.assignDepartment(admin,3L,20);verifyNoInteractions(repair);
        }
        ds.get(10).setStatus(RecordStatus.ENABLED);
        people.get(3L).setDepartmentId(10);people.get(3L).setTeamId(999);
        people.get(3L).setPosition(Position.TEAM_LEAD);ts.get(11).setLeaderId(3L);
        clearInvocations(repair);service.assignTeam(admin,3L,21);
        state(3,20,21,Position.STAFF);assertThat(ts.get(11).getLeaderId()).isNull();repairedOnce();
        people.get(3L).setDepartmentId(999);people.get(3L).setTeamId(999);
        clearInvocations(repair);service.assignTeam(admin,3L,11);
        state(3,10,11,Position.STAFF);repairedOnce();
    }
    @Test void repairStillChecksEffectiveSourceAndTarget(){
        add(4,Position.DEPT_HEAD,20,null);ds.get(20).setLeaderId(4L);
        var head=new UserFact(4L,Role.DEPARTMENT_HEAD);
        people.get(3L).setDepartmentId(10);people.get(3L).setTeamId(999);
        assertThatThrownBy(()->service.assignTeam(head,3L,21)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).status()).isEqualTo(403);
        state(3,10,999,Position.STAFF);verifyNoInteractions(repair);
        people.get(3L).setDepartmentId(999);
        service.assignTeam(head,3L,21);state(3,20,21,Position.STAFF);
        add(5,Position.TEAM_LEAD,10,11);ts.get(11).setLeaderId(5L);
        var lead=new UserFact(5L,Role.TEAM_LEAD);
        people.get(3L).setTeamId(999);clearInvocations(repair);
        assertThatThrownBy(()->service.assignTeam(lead,3L,11)).isInstanceOf(BusinessException.class);
        state(3,20,999,Position.STAFF);verifyNoInteractions(repair);
        people.get(3L).setDepartmentId(999);
        assertThatThrownBy(()->service.assignTeam(head,3L,11)).isInstanceOf(BusinessException.class);
        state(3,999,999,Position.STAFF);verifyNoInteractions(repair);
        ds.get(10).setStatus(RecordStatus.DISABLED);
        assertThatThrownBy(()->service.assignTeam(admin,3L,11)).isInstanceOf(BusinessException.class)
                .extracting(e->((BusinessException)e).status()).isEqualTo(404);
        state(3,999,999,Position.STAFF);verifyNoInteractions(repair);
    }

}
