package com.pandora.server.tests;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.PermissionGate;
import com.pandora.server.services.PermissionModule;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 团队服务的行为。
 *
 * <p>部门模块与用户—部门模块被模拟：它们的事实由本测试直接给出，
 * 这样「团队负责人必须属于团队所属部门」这类跨模块约束才能在不受另一模块实现影响的情况下被验证。
 */
@ExtendWith(MockitoExtension.class)
class TeamServiceTest {

    private static final int OPERATOR_ID = 100;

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
    private CurrentOperatorProvider currentOperatorProvider;

    private TeamService teamService;

    @BeforeEach
    void setUp() {
        PermissionGate permissionGate = new PermissionModule(rolePermissionRepository, userFacts);
        teamService = new TeamService(teamRepository, departmentService, userDepartmentService,
                userFacts, permissionGate, currentOperatorProvider);
    }

    private void givenOperator(PositionName positionName) {
        when(currentOperatorProvider.currentOperator())
                .thenReturn(OrganizationFixtures.operator(OPERATOR_ID, positionName));
    }

    private void givenConfig(PositionName roleName, String teamEdit) {
        // 先造好配置再打桩：夹具内部会创建并打桩模拟对象，放进 thenReturn 参数里会与
        // 外层打桩交错，被 Mockito 判为「未完成的打桩」。
        java.util.List<com.pandora.server.schema.RolePermission> configs =
                OrganizationFixtures.deptAndTeamConfig(roleName, "mng:edit:dept", teamEdit);
        when(rolePermissionRepository.findByRoleNameAndStatus(roleName, RecordStatus.ENABLED))
                .thenReturn(configs);
    }

    private Department givenDepartmentLedBy(Integer leaderId) {
        Department department = OrganizationFixtures.department(DEPARTMENT_ID, "研发部", leaderId);
        when(departmentService.requireEnabledDepartment(DEPARTMENT_ID)).thenReturn(department);
        return department;
    }

    @Test
    @DisplayName("创建团队：缺少所属部门时拒绝，并指明字段")
    void createTeamRequiresDepartment() {
        givenOperator(PositionName.ADMIN);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", null, null)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo(ErrorCode.VALIDATION_FAILED))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("deptId"));
    }

    @Test
    @DisplayName("创建团队：部门不存在时拒绝")
    void createTeamInMissingDepartmentIsRejected() {
        givenOperator(PositionName.ADMIN);
        when(departmentService.requireEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException(ErrorCode.NOT_FOUND, "部门不存在"));

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.NOT_FOUND);
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队：员工被拦截，不因其关联部门而放行")
    void staffCannotCreateTeam() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, OPERATOR_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队：部门老总不能在别人负责的部门下建团队")
    void departmentHeadCannotCreateTeamInForeignDepartment() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "mng:edit:team");
        givenDepartmentLedBy(200);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    @Test
    @DisplayName("创建团队：负责人不属于团队所属部门时拒绝")
    void createTeamRejectsLeaderOutsideDepartment() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "mng:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(77)).thenReturn(true);
        when(userDepartmentService.userBelongsToDepartment(77, DEPARTMENT_ID)).thenReturn(false);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo(ErrorCode.VALIDATION_FAILED))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("leaderId"));
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("创建团队：负责人不存在时拒绝")
    void createTeamRejectsUnknownLeader() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:team");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(77)).thenReturn(false);

        assertThatThrownBy(() -> teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.NOT_FOUND);
    }

    @Test
    @DisplayName("创建团队：负责人已属该部门时写入成功")
    void departmentHeadCreatesTeam() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "mng:edit:team");
        Department department = givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(77)).thenReturn(true);
        when(userDepartmentService.userBelongsToDepartment(77, DEPARTMENT_ID)).thenReturn(true);
        Team persisted = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, 77);
        when(teamRepository.save(any(Team.class))).thenReturn(persisted);
        when(userFacts.realNameOf(77)).thenReturn(Optional.of("王五"));
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID)).thenReturn(Optional.of(department));

        TeamDetail detail = teamService.createTeam(new CreateTeamRequest("研发一队", DEPARTMENT_ID, 77));

        assertThat(detail.teamId()).isEqualTo(21);
        assertThat(detail.deptId()).isEqualTo(DEPARTMENT_ID);
        assertThat(detail.deptName()).isEqualTo("研发部");
        assertThat(detail.leaderName()).isEqualTo("王五");
    }

    @Test
    @DisplayName("修改团队：请求携带部门标识按改属拒绝，管理员也不例外")
    void updateTeamRejectsDepartmentChange() {
        givenOperator(PositionName.ADMIN);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED))
                .thenReturn(Optional.of(OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID)));

        assertThatThrownBy(() -> teamService.updateTeam(21, new UpdateTeamRequest("研发一队", null, 9)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
        verify(teamRepository, never()).save(any(Team.class));
    }

    @Test
    @DisplayName("修改团队：团队长即便是本团队负责人也不放行")
    void teamLeaderCannotUpdateOwnTeam() {
        givenOperator(PositionName.TEAM_LEADER);
        givenConfig(PositionName.TEAM_LEADER, "crt:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED)).thenReturn(Optional.of(team));
        givenDepartmentLedBy(200);

        assertThatThrownBy(() -> teamService.updateTeam(21, new UpdateTeamRequest("研发二队", null, null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
        assertThat(team.getTeamName()).isEqualTo("研发一队");
    }

    @Test
    @DisplayName("修改团队：管理员更新名称与负责人成功，所属部门不变")
    void adminUpdatesTeam() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED)).thenReturn(Optional.of(team));
        Department department = givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(77)).thenReturn(true);
        when(userDepartmentService.userBelongsToDepartment(77, DEPARTMENT_ID)).thenReturn(true);
        when(teamRepository.save(team)).thenReturn(team);
        when(userFacts.realNameOf(77)).thenReturn(Optional.of("王五"));
        when(departmentService.findEnabledDepartment(DEPARTMENT_ID)).thenReturn(Optional.of(department));

        TeamDetail detail = teamService.updateTeam(21, new UpdateTeamRequest("研发二队", 77, null));

        assertThat(detail.teamName()).isEqualTo("研发二队");
        assertThat(detail.leaderId()).isEqualTo(77);
        assertThat(team.getDeptId()).isEqualTo(DEPARTMENT_ID);
    }

    @Test
    @DisplayName("删除团队：置为停用，不做物理删除")
    void deleteTeamDisablesIt() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:team");
        Team team = OrganizationFixtures.team(21, "研发一队", DEPARTMENT_ID, OPERATOR_ID);
        when(teamRepository.findByTeamIdAndStatus(21, RecordStatus.ENABLED)).thenReturn(Optional.of(team));
        givenDepartmentLedBy(OPERATOR_ID);

        teamService.deleteTeam(21);

        assertThat(team.getStatus()).isEqualTo(RecordStatus.DISABLED);
        verify(teamRepository).save(team);
    }

    @Test
    @DisplayName("团队数：取真实计数")
    void countTeamsReturnsRealCount() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:team");
        when(teamRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(7L);

        CountResult result = teamService.countTeams();

        assertThat(result.count()).isEqualTo(7L);
    }
}
