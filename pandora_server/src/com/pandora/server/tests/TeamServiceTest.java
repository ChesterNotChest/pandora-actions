package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Team;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationLifecycleService;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InOrder;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * 团队服务的行为。
 *
 * <p>部门模块与用户—部门模块被模拟：它们的事实由本测试直接给出，
 * 这样「团队负责人必须属于团队所属部门」这类跨模块约束才能在不受另一模块实现影响的情况下被验证。
 */
@ExtendWith(MockitoExtension.class)
class TeamServiceTest {

    private static final long OPERATOR_ID = 100;

    private static final int DEPARTMENT_ID = 3;

    @Mock
    private TeamRepository teamRepository;

    @Mock
    private DepartmentService departmentService;

    @Mock
    private UserDepartmentService userDepartmentService;

    @Mock
    private UserFacts userFacts;

    @Mock
    private RolePermissionRepository rolePermissionRepository;

    @Mock
    private CurrentActorPort currentActorPort;

    @Mock
    private UserFactsPort userFactsPort;

    @Mock
    private CurrentOperatorProvider currentOperatorProvider;

    @Mock
    private UserLifecycleLockPort userLifecycleLock;

    @Mock
    private RelationLifecycleService relationLifecycle;

    private TeamService teamService;

    @BeforeEach
    void setUp() {
        PermissionService permissions =
                new PermissionService(rolePermissionRepository, currentActorPort, userFactsPort);
        teamService = new TeamService(teamRepository, departmentService, userDepartmentService,
                userFacts, permissions, currentOperatorProvider, userLifecycleLock, relationLifecycle);
    }

    private void givenOperator(Role role) {
        when(currentOperatorProvider.currentOperator())
                .thenReturn(OrganizationFixtures.userFact(OPERATOR_ID, role));
    }

    private void givenCriterion(Role role, PermissionOperation operation,
                                PermissionResource resource, String entity) {
        when(rolePermissionRepository.findActive(role, operation.name(), resource.name()))
                .thenReturn(Optional.of(OrganizationFixtures.config(role, entity)));
    }

    private void givenUserFact(long userId, Role role) {
        when(userFacts.findUserFact(userId))
                .thenReturn(Optional.of(OrganizationFixtures.userFact(userId, role)));
    }

    private Department givenDepartmentLedBy(Long leaderId) {
        Department department = OrganizationFixtures.department(DEPARTMENT_ID, "研发部", leaderId);
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID)).thenReturn(department);
        return department;
    }

    /** 团队修改：先按 teamId 锁定部门，再标量取部门 id，Team 实体锁后首次载入。 */
    private Team givenUpdateTeam(Team team) {
        when(departmentService.lockDepartmentOfTeam(team.getTeamId())).thenReturn(1);
        when(teamRepository.findDeptIdByTeamIdAndStatus(team.getTeamId(), RecordStatus.ENABLED))
                .thenReturn(Optional.of(team.getDeptId()));
        when(teamRepository.findByTeamIdAndStatus(team.getTeamId(), RecordStatus.ENABLED))
                .thenReturn(Optional.of(team));
        return team;
    }

    private Department givenDepartmentForUpdate(Long leaderId) {
        Department department = OrganizationFixtures.department(DEPARTMENT_ID, "研发部", leaderId);
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID)).thenReturn(Optional.of(department));
        return department;
    }

    @Test
    @DisplayName("创建团队：缺少所属部门时拒绝，并指明字段")
    void createTeamRequiresDepartment() {
        givenOperator(Role.ADMIN);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", null, null)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("deptId"));
    }

    @Test
    @DisplayName("创建团队：无资格员工缺所属部门时仍先报字段校验")
    void employeeMissingDepartmentGetsValidationBeforeForbidden() {
        givenOperator(Role.EMPLOYEE);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", null, null)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("deptId"));
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("创建团队：部门不存在时拒绝")
    void createTeamInMissingDepartmentIsRejected() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队任命负责人：先锁被任命用户，再锁所属部门")
    void createTeamLocksLeaderBeforeDepartment() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);
        givenUserFact(77L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(any(Team.class)))
                .thenAnswer(invocation -> OrganizationFixtures.savedTeam(invocation.getArgument(0), 21));

        teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77L));

        InOrder order = inOrder(userLifecycleLock, departmentService);
        order.verify(userLifecycleLock).lock(77L);
        order.verify(departmentService).lockEnabledDepartment(DEPARTMENT_ID);
    }

    @Test
    @DisplayName("修改团队任命负责人：先锁被任命用户，再按团队锁部门")
    void updateTeamLocksLeaderBeforeDepartment() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 88L);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(OPERATOR_ID);
        givenUserFact(77L, Role.TEAM_LEAD);
        givenUserFact(88L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(team)).thenReturn(team);

        teamService.updateTeam(21, new UpdateTeamRequest("研发二队", 77L, null));

        InOrder order = inOrder(userLifecycleLock, departmentService);
        order.verify(userLifecycleLock).lock(77L);
        order.verify(departmentService).lockDepartmentOfTeam(21);
    }

    @Test
    @DisplayName("创建团队：员工被拦截，不因其关联部门而放行")
    void staffCannotCreateTeam() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.team, "stp:edit:team");

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, OPERATOR_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队：部门老总不能在别人负责的部门下建团队")
    void departmentHeadCannotCreateTeamInForeignDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenDepartmentLedBy(200L);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
    }

    @Test
    @DisplayName("创建团队：负责人不属于团队所属部门时拒绝")
    void createTeamRejectsLeaderOutsideDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);
        givenUserFact(77L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(false);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77L)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("leaderId"));
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队：负责人不存在时拒绝")
    void createTeamRejectsUnknownLeader() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.findUserFact(77L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77L)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
    }

    @Test
    @DisplayName("创建团队：负责人已属该部门时写入成功")
    void departmentHeadCreatesTeam() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Department department = givenDepartmentLedBy(OPERATOR_ID);
        givenUserFact(77L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(true);
        Team persisted = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 77L);
        when(teamRepository.save(any(Team.class))).thenReturn(persisted);
        when(userFacts.realNameOf(77L)).thenReturn(Optional.of("王五"));
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID)).thenReturn(Optional.of(department));

        TeamDetail detail = teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77L));

        assertThat(detail.teamId()).isEqualTo(21);
        assertThat(detail.deptId()).isEqualTo(DEPARTMENT_ID);
        assertThat(detail.deptName()).isEqualTo("研发部");
        assertThat(detail.leaderName()).isEqualTo("王五");
    }

    @Test
    @DisplayName("创建团队：员工基准无权时先 FORBIDDEN，不读部门")
    void employeeCreateDeniedBeforeDepartmentRead() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.team, "stp:edit:team");

        assertThatThrownBy(() -> teamService.createTeam(
                new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentService, teamRepository);
    }

    @Test
    @DisplayName("创建团队：团队长基准无权时先 FORBIDDEN，不读部门")
    void teamLeadCreateDeniedBeforeDepartmentRead() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, "crt:edit:team");

        assertThatThrownBy(() -> teamService.createTeam(
                new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentService, teamRepository);
    }

    @Test
    @DisplayName("创建团队：部门老总遇不存在部门先 FORBIDDEN，不泄露 404")
    void departmentHeadCreateMissingDepartmentIsForbidden() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        assertThatThrownBy(() -> teamService.createTeam(
                new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
    }

    @Test
    @DisplayName("修改团队：员工基准无权时先 FORBIDDEN，不读团队")
    void employeeUpdateDeniedBeforeTeamRead() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.team, "stp:edit:team");

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", OPERATOR_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("修改团队：团队长遇不存在团队先 FORBIDDEN")
    void teamLeadUpdateMissingTeamIsForbidden() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, "crt:edit:team");
        when(departmentService.lockDepartmentOfTeam(21)).thenReturn(0);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", OPERATOR_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(teamRepository, never()).findByTeamIdAndStatus(any(), any());
    }

    @Test
    @DisplayName("修改团队：部门老总遇不存在团队先 FORBIDDEN")
    void departmentHeadUpdateMissingTeamIsForbidden() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        when(departmentService.lockDepartmentOfTeam(21)).thenReturn(0);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", OPERATOR_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(teamRepository, never()).findByTeamIdAndStatus(any(), any());
    }

    @Test
    @DisplayName("修改团队：管理员遇不存在团队返回 404")
    void adminUpdateMissingTeamIsNotFound() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        when(departmentService.lockDepartmentOfTeam(21)).thenReturn(0);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", null, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
    }

    @Test
    @DisplayName("创建团队：负责人缺省或为 null 时允许暂不任命")
    void createTeamWithoutLeaderIsAllowed() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Department department = givenDepartmentLedBy(OPERATOR_ID);
        when(teamRepository.save(any(Team.class)))
                .thenAnswer(invocation -> OrganizationFixtures.savedTeam(invocation.getArgument(0), 21));
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID)).thenReturn(Optional.of(department));

        TeamDetail detail = teamService.createTeam(
                new CreateTeamRequest("研发一队", DEPARTMENT_ID, null));

        assertThat(detail.leaderId()).isNull();
        assertThat(detail.leaderName()).isNull();
        verify(teamRepository).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：暂不任命后可再指定负责人，并校验其职位与部门归属")
    void updateTeamCanAssignLeaderAfterCreationWithoutOne() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, null);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(OPERATOR_ID);
        givenUserFact(77L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(team)).thenReturn(team);
        when(userFacts.realNameOf(77L)).thenReturn(Optional.of("王五"));

        TeamDetail detail = teamService.updateTeam(21,
                new UpdateTeamRequest("研发一队", 77L, null));

        assertThat(detail.leaderId()).isEqualTo(77L);
        assertThat(team.getLeaderId()).isEqualTo(77L);
    }

    @Test
    @DisplayName("创建团队：非团队长不能作为负责人，失败零写")
    void createTeamRejectsNonTeamLeadLeaders() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);
        Role[] roles = {Role.ADMIN, Role.FOUNDER, Role.DEPARTMENT_HEAD, Role.EMPLOYEE};
        long[] leaderIds = {81L, 82L, 83L, 84L};
        for (int i = 0; i < leaderIds.length; i++) {
            givenUserFact(leaderIds[i], roles[i]);
        }

        for (long leaderId : leaderIds) {
            assertThatThrownBy(() -> teamService.createTeam(
                    new CreateTeamRequest("研发一队", DEPARTMENT_ID, leaderId)))
                    .isInstanceOf(BusinessException.class)
                    .satisfies(ex -> assertThat(((BusinessException) ex).code())
                            .isEqualTo("VALIDATION_FAILED"))
                    .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                            .containsKey("leaderId"));
        }
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队：团队长可作为负责人")
    void createTeamAllowsTeamLeadLeader() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Department department = givenDepartmentLedBy(OPERATOR_ID);
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID)).thenReturn(Optional.of(department));
        long leaderId = 85L;
        givenUserFact(leaderId, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(leaderId, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(any(Team.class)))
                .thenAnswer(invocation -> OrganizationFixtures.savedTeam(invocation.getArgument(0), 21));

        TeamDetail detail = teamService.createTeam(
                new CreateTeamRequest("研发一队", DEPARTMENT_ID, leaderId));

        assertThat(detail.leaderId()).isEqualTo(leaderId);
        verify(teamRepository).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：非团队长不能作为负责人，失败零写")
    void updateTeamRejectsNonTeamLeadLeader() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenUserFact(55L, Role.EMPLOYEE);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(OPERATOR_ID);

        assertThatThrownBy(() -> teamService.updateTeam(21, new UpdateTeamRequest("研发二队", 55L, null)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code())
                        .isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                        .containsKey("leaderId"));
        assertThat(team.getTeamName()).isEqualTo("研发一队");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：请求携带部门标识按改属拒绝，管理员也不例外")
    void updateTeamRejectsDepartmentChange() {
        givenOperator(Role.ADMIN);

        assertThatThrownBy(() -> teamService.updateTeam(21, new UpdateTeamRequest("研发一队", null, 9)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝")
    void teamLeaderRenamesOwnTeam() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, "crt:edit:team");
        givenUserFact(OPERATOR_ID, Role.TEAM_LEAD);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(200L);
        when(teamRepository.save(team)).thenReturn(team);
        when(userFacts.realNameOf(OPERATOR_ID)).thenReturn(Optional.of("队长"));

        TeamDetail detail = teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", OPERATOR_ID, null));

        assertThat(detail.teamName()).isEqualTo("研发二队");
        assertThat(detail.leaderId()).isEqualTo(OPERATOR_ID);
        assertThat(detail.deptId()).isEqualTo(DEPARTMENT_ID);
        verify(teamRepository).save(team);
    }

    @Test
    @DisplayName("修改团队：团队长改任负责人被拒绝，不查询目标用户")
    void teamLeaderCannotChangeLeader() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, "crt:edit:team");
        givenUserFact(OPERATOR_ID, Role.TEAM_LEAD);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(200L);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", 88L, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(team.getTeamName()).isEqualTo("研发一队");
        verify(teamRepository, never()).save(any(Team.class));
        verify(userFacts, never()).findUserFact(88L);
    }

    @Test
    @DisplayName("修改团队：团队长清空负责人被拒绝")
    void teamLeaderCannotClearLeader() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, "crt:edit:team");
        givenUserFact(OPERATOR_ID, Role.TEAM_LEAD);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(200L);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", null, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(team.getLeaderId()).isEqualTo(OPERATOR_ID);
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：团队长不能修改其他团队")
    void teamLeaderCannotUpdateOtherTeam() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, "crt:edit:team");
        givenUserFact(88L, Role.TEAM_LEAD);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 88L);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(200L);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", 88L, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(team.getTeamName()).isEqualTo("研发一队");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：团队长不能改属")
    void teamLeaderCannotChangeDepartment() {
        givenOperator(Role.TEAM_LEAD);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", OPERATOR_ID, 9)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：员工被拦截")
    void employeeCannotUpdateTeam() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.team, "stp:edit:team");

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", OPERATOR_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：部门老总不能修改其他部门团队")
    void departmentHeadCannotUpdateForeignDepartmentTeam() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        givenUserFact(88L, Role.TEAM_LEAD);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 88L);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(200L);

        assertThatThrownBy(() -> teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", 88L, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(team.getTeamName()).isEqualTo("研发一队");
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：部门老总可在本人负责部门内任命负责人")
    void departmentHeadUpdatesOwnDepartmentTeam() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 88L);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(OPERATOR_ID);
        givenUserFact(88L, Role.TEAM_LEAD);
        givenUserFact(77L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(team)).thenReturn(team);
        when(userFacts.realNameOf(77L)).thenReturn(Optional.of("王五"));

        TeamDetail detail = teamService.updateTeam(21,
                new UpdateTeamRequest("研发二队", 77L, null));

        assertThat(detail.teamName()).isEqualTo("研发二队");
        assertThat(detail.leaderId()).isEqualTo(77L);
        assertThat(team.getDeptId()).isEqualTo(DEPARTMENT_ID);
    }

    @Test
    @DisplayName("修改团队：管理员更新名称与负责人成功，所属部门不变")
    void adminUpdatesTeam() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        givenUpdateTeam(team);
        givenDepartmentForUpdate(OPERATOR_ID);
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenUserFact(77L, Role.TEAM_LEAD);
        when(userDepartmentService.lockActiveMembership(77L, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(team)).thenReturn(team);
        when(userFacts.realNameOf(77L)).thenReturn(Optional.of("王五"));

        TeamDetail detail = teamService.updateTeam(21, new UpdateTeamRequest("研发二队", 77L, null));

        assertThat(detail.teamName()).isEqualTo("研发二队");
        assertThat(detail.leaderId()).isEqualTo(77);
        assertThat(team.getDeptId()).isEqualTo(DEPARTMENT_ID);
    }

    @Test
    @DisplayName("删除团队：置为停用，不做物理删除")
    void deleteTeamDisablesIt() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        when(teamRepository.findDeptIdByTeamIdAndStatus(21, RecordStatus.ENABLED))
                .thenReturn(Optional.of(DEPARTMENT_ID));
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenReturn(OrganizationFixtures.department(DEPARTMENT_ID, "研发部", OPERATOR_ID));
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED)).thenReturn(Optional.of(team));

        teamService.deleteTeam(21);

        assertThat(team.getStatus()).isEqualTo(RecordStatus.DISABLED);
        verify(teamRepository).save(team);
        verify(relationLifecycle).disableTeamRelationsForTeam(21, OPERATOR_ID);
    }

    @Test
    @DisplayName("团队数：取真实计数")
    void countTeamsReturnsRealCount() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        when(teamRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(7L);

        CountResult result = teamService.countTeams();

        assertThat(result.count()).isEqualTo(7L);
    }

    @Test
    @DisplayName("团队数：零就是零，不伪造占位")
    void countTeamsReturnsZeroForEmptyTable() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        when(teamRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(0L);

        assertThat(teamService.countTeams().count()).isZero();
    }

    @Test
    @DisplayName("团队数：没有查看准则时拒绝且不读取计数")
    void countTeamsRequiresView() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "stp:view:team");

        assertThatThrownBy(() -> teamService.countTeams())
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("内部事实：读取有效团队不触发鉴权，且只返回窄记录")
    void enabledTeamFactNeedsNoAuthorization() {
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 77L);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED))
                .thenReturn(Optional.of(team));

        TeamService.TeamFact fact = teamService.findEnabledTeamFact(21).orElseThrow();

        assertThat(fact.teamId()).isEqualTo(21);
        assertThat(fact.deptId()).isEqualTo(DEPARTMENT_ID);
        assertThat(fact.leaderId()).isEqualTo(77L);
        verifyNoInteractions(currentOperatorProvider, rolePermissionRepository);
    }

    @Test
    @DisplayName("内部事实：按部门只返回有效团队标识，不触发鉴权")
    void departmentTeamIdsNeedNoAuthorization() {
        Team first = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 77L);
        Team second = OrganizationFixtures.team(22, "研发二队", DEPARTMENT_ID, 78L);
        when(teamRepository.findByDeptIdAndStatus(DEPARTMENT_ID, RecordStatus.ENABLED))
                .thenReturn(List.of(first, second));

        assertThat(teamService.enabledTeamIdsOfDepartment(DEPARTMENT_ID))
                .containsExactly(21, 22);
        verifyNoInteractions(currentOperatorProvider, rolePermissionRepository);
    }

    @Test
    @DisplayName("内部事实：不存在的团队返回空，不伪造定位")
    void missingEnabledTeamFactIsEmpty() {
        when(teamRepository.findByTeamIdAndStatus(404, RecordStatus.ENABLED))
                .thenReturn(Optional.empty());

        assertThat(teamService.findEnabledTeamFact(404)).isEmpty();
        verifyNoInteractions(currentOperatorProvider, rolePermissionRepository);
    }

    @Test
    @DisplayName("内部事实：空部门下的有效团队标识集合为空")
    void enabledTeamIdsOfEmptyDepartmentAreEmpty() {
        when(teamRepository.findByDeptIdAndStatus(DEPARTMENT_ID, RecordStatus.ENABLED))
                .thenReturn(List.of());

        assertThat(teamService.enabledTeamIdsOfDepartment(DEPARTMENT_ID)).isEmpty();
        verifyNoInteractions(currentOperatorProvider, rolePermissionRepository);
    }

    @Test
    @DisplayName("内部事实：无效标识不查询团队仓储")
    void invalidTeamFactIdIsEmpty() {
        assertThat(teamService.findEnabledTeamFact(0)).isEmpty();
        assertThat(teamService.findEnabledTeamFact(null)).isEmpty();
        assertThat(teamService.enabledTeamIdsOfDepartment(0)).isEmpty();
        assertThat(teamService.enabledTeamIdsOfDepartment(null)).isEmpty();
        verifyNoInteractions(teamRepository);
    }

    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 50, 99, 100})
    @DisplayName("团队集合：页大小五点原样传给仓储，名称归一化且总数不变")
    void readTeamsAcceptsFivePointPageSizes(int size) {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        when(teamRepository.findSummaries(eq(RecordStatus.ENABLED), eq("研发"), any(Pageable.class)))
                .thenAnswer(invocation -> new PageImpl<>(
                        List.of(new TeamSummary(21, "研发一队", DEPARTMENT_ID, 77L)),
                        invocation.getArgument(2), 100));

        PageResult<TeamSummary> result = teamService.readTeams(" 研发 ", 0, size);

        assertThat(result.items()).containsExactly(new TeamSummary(21, "研发一队", DEPARTMENT_ID, 77L));
        assertThat(result.page()).isZero();
        assertThat(result.size()).isEqualTo(size);
        assertThat(result.total()).isEqualTo(100);
        assertThat(result.last()).isEqualTo(size == 100);
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(teamRepository).findSummaries(eq(RecordStatus.ENABLED), eq("研发"), captor.capture());
        assertThat(captor.getValue().getPageSize()).isEqualTo(size);
    }

    @Test
    @DisplayName("集合读取：名称 trim，缺省页码/页大小取 0/20")
    void readTeamsTrimsNameAndUsesDefaultPaging() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        when(teamRepository.findSummaries(eq(RecordStatus.ENABLED), eq("研发"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new TeamSummary(21, "研发一队", DEPARTMENT_ID, 77L)),
                        PageRequest.of(0, 20), 1));

        PageResult<TeamSummary> result = teamService.readTeams(" 研发 ", null, null);

        assertThat(result.page()).isZero();
        assertThat(result.size()).isEqualTo(20);
        assertThat(result.total()).isEqualTo(1);
        assertThat(result.last()).isTrue();
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(teamRepository).findSummaries(eq(RecordStatus.ENABLED), eq("研发"), captor.capture());
        assertThat(captor.getValue().getPageNumber()).isZero();
        assertThat(captor.getValue().getPageSize()).isEqualTo(20);
    }

    @Test
    @DisplayName("集合读取：页大小上限 100 可用且空结果为末页")
    void readTeamsAcceptsMaximumPageSizeAndEmptyResult() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        when(teamRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(), PageRequest.of(0, 100), 0));

        PageResult<TeamSummary> result = teamService.readTeams(null, 0, 100);

        assertThat(result.page()).isZero();
        assertThat(result.size()).isEqualTo(100);
        assertThat(result.total()).isZero();
        assertThat(result.last()).isTrue();
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(teamRepository).findSummaries(eq(RecordStatus.ENABLED), eq(""), captor.capture());
        assertThat(captor.getValue().getPageSize()).isEqualTo(100);
    }
    @Test
    @DisplayName("集合读取：负页码与 1..100 之外的页大小在查询前拒绝")
    void readTeamsRejectsInvalidPagingBeforeQuery() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");

        assertThatThrownBy(() -> teamService.readTeams(null, -1, 20))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("page"));
        assertThatThrownBy(() -> teamService.readTeams(null, 0, 0))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("size"));
        assertThatThrownBy(() -> teamService.readTeams(null, 0, 101))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("size"));
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("集合读取：无查看准则时在分页查询前拒绝")
    void readTeamsRejectsWithoutViewBeforeQuery() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "stp:view:team");

        assertThatThrownBy(() -> teamService.readTeams(null, 0, 20))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("详情读取：无查看准则时在读取团队前拒绝")
    void readTeamRejectsWithoutViewBeforeLookup() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "stp:view:team");

        assertThatThrownBy(() -> teamService.readTeam(21))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("详情读取：返回团队、所属部门与负责人姓名")
    void readTeamReturnsDetail() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 77L);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED)).thenReturn(Optional.of(team));
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID))
                .thenReturn(Optional.of(OrganizationFixtures.department(DEPARTMENT_ID, "研发部", 100L)));
        when(userFacts.realNameOf(77L)).thenReturn(Optional.of("张三"));

        TeamDetail detail = teamService.readTeam(21);

        assertThat(detail.teamId()).isEqualTo(21);
        assertThat(detail.teamName()).isEqualTo("研发一队");
        assertThat(detail.deptName()).isEqualTo("研发部");
        assertThat(detail.leaderName()).isEqualTo("张三");
    }

    @Test
    @DisplayName("详情读取：不存在或 null 标识返回 NOT_FOUND")
    void readTeamRejectsMissingOrNullId() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team, "mng:view:team");
        when(teamRepository.findByTeamIdAndStatus(404, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> teamService.readTeam(404))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        assertThatThrownBy(() -> teamService.readTeam(null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verify(teamRepository, never()).findByTeamIdAndStatus(null, RecordStatus.ENABLED);
    }

    @Test
    @DisplayName("删除团队：目标不存在时返回 NOT_FOUND，不进入授权判定")
    void deleteTeamMissingIsNotFound() {
        givenOperator(Role.EMPLOYEE);
        when(teamRepository.findDeptIdByTeamIdAndStatus(404, RecordStatus.ENABLED))
                .thenReturn(Optional.empty());

        assertThatThrownBy(() -> teamService.deleteTeam(404))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verifyNoInteractions(departmentService, relationLifecycle);
    }

    @Test
    @DisplayName("删除团队：null 标识与已停用目标按 NOT_FOUND 处理，不进入部门锁")
    void deleteTeamNullAndAlreadyDisabledAreNotFound() {
        givenOperator(Role.EMPLOYEE);
        when(teamRepository.findDeptIdByTeamIdAndStatus(null, RecordStatus.ENABLED))
                .thenReturn(Optional.empty());
        when(teamRepository.findDeptIdByTeamIdAndStatus(41, RecordStatus.ENABLED))
                .thenReturn(Optional.empty());

        for (Integer teamId : new Integer[]{null, 41}) {
            assertThatThrownBy(() -> teamService.deleteTeam(teamId))
                    .isInstanceOf(BusinessException.class)
                    .extracting(ex -> ((BusinessException) ex).code())
                    .isEqualTo("NOT_FOUND");
        }
        verifyNoInteractions(departmentService, relationLifecycle);
    }

    @Test
    @DisplayName("删除团队：员工在现有团队上被维护资格拒绝且不改状态")
    void deleteTeamWithoutMaintainerIsForbidden() {
        givenOperator(Role.EMPLOYEE);
        Department department = OrganizationFixtures.department(DEPARTMENT_ID, "研发部", 100L);
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 77L);
        when(teamRepository.findDeptIdByTeamIdAndStatus(21, RecordStatus.ENABLED))
                .thenReturn(Optional.of(DEPARTMENT_ID));
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID)).thenReturn(department);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED)).thenReturn(Optional.of(team));

        assertThatThrownBy(() -> teamService.deleteTeam(21))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(team.getStatus()).isEqualTo(RecordStatus.ENABLED);
        verify(teamRepository, never()).save(any(Team.class));
        verifyNoInteractions(relationLifecycle);
    }

    @Test
    @DisplayName("内部事实：标量定位有效团队，null 与非正标识不查仓储")
    void findEnabledTeamLocationReturnsFactAndRejectsInvalidIds() {
        TeamRepository.TeamLocation location = org.mockito.Mockito.mock(TeamRepository.TeamLocation.class);
        when(location.getTeamId()).thenReturn(21);
        when(location.getDeptId()).thenReturn(DEPARTMENT_ID);
        when(location.getLeaderId()).thenReturn(77L);
        when(teamRepository.findLocationByTeamIdAndStatus(21, RecordStatus.ENABLED))
                .thenReturn(Optional.of(location));
        when(teamRepository.findLocationByTeamIdAndStatus(404, RecordStatus.ENABLED))
                .thenReturn(Optional.empty());

        TeamService.TeamFact fact = teamService.findEnabledTeamLocation(21).orElseThrow();

        assertThat(fact.teamId()).isEqualTo(21);
        assertThat(fact.deptId()).isEqualTo(DEPARTMENT_ID);
        assertThat(fact.leaderId()).isEqualTo(77L);
        assertThat(teamService.findEnabledTeamLocation(404)).isEmpty();
        assertThat(teamService.findEnabledTeamLocation(null)).isEmpty();
        assertThat(teamService.findEnabledTeamLocation(0)).isEmpty();
        verify(teamRepository, never()).findLocationByTeamIdAndStatus(null, RecordStatus.ENABLED);
    }
}
