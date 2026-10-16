package com.pandora.server.tests;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.Team;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.Operator;
import com.pandora.server.services.PermissionGate;
import com.pandora.server.services.PermissionModule;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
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
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * 部门服务的行为。
 *
 * <p>权限判定用真实的 {@code PermissionModule} 加模拟的配置仓储，而不是把权限门也模拟掉 ——
 * 后者会让「无权时被拦住」这类用例变成在验证模拟对象自己。
 *
 * <p>全程不连数据库。
 */
@ExtendWith(MockitoExtension.class)
class DepartmentServiceTest {

    private static final int OPERATOR_ID = 100;

    @Mock
    private DepartmentRepository departmentRepository;

    @Mock
    private TeamRepository teamRepository;

    @Mock
    private UserFacts userFacts;

    @Mock
    private RolePermissionRepository rolePermissionRepository;

    @Mock
    private CurrentOperatorProvider currentOperatorProvider;

    private DepartmentService departmentService;

    @BeforeEach
    void setUp() {
        PermissionGate permissionGate = new PermissionModule(rolePermissionRepository, userFacts);
        departmentService = new DepartmentService(
                departmentRepository, teamRepository, userFacts, permissionGate, currentOperatorProvider);
    }

    private void givenOperator(PositionName positionName) {
        when(currentOperatorProvider.currentOperator())
                .thenReturn(OrganizationFixtures.operator(OPERATOR_ID, positionName));
    }

    private void givenConfig(PositionName roleName, String deptEdit, String teamEdit) {
        // 先造好配置再打桩：夹具内部会创建并打桩模拟对象，放进 thenReturn 参数里会与
        // 外层打桩交错，被 Mockito 判为「未完成的打桩」。
        List<RolePermission> configs = OrganizationFixtures.deptAndTeamConfig(roleName, deptEdit, teamEdit);
        when(rolePermissionRepository.findByRoleNameAndStatus(roleName, RecordStatus.ENABLED))
                .thenReturn(configs);
    }

    @Test
    @DisplayName("集合读取：返回摘要，页码按 1 起对外，并明示还有下一页")
    void readDepartmentsReturnsPagedSummaries() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", 9);
        when(departmentRepository.findByStatusAndDeptNameContaining(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(department), PageRequest.of(0, 20), 40));

        PageResult<DepartmentSummary> result = departmentService.readDepartments(null, null, null);

        assertThat(result.items()).containsExactly(new DepartmentSummary(3, "研发部", 9));
        assertThat(result.page()).isEqualTo(1);
        assertThat(result.size()).isEqualTo(20);
        assertThat(result.total()).isEqualTo(40);
        assertThat(result.hasNext()).isTrue();
    }

    @Test
    @DisplayName("集合读取：末页明示没有下一页，客户端据此停止翻页")
    void readDepartmentsReportsLastPage() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", 9);
        when(departmentRepository.findByStatusAndDeptNameContaining(eq(RecordStatus.ENABLED), eq("研发"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(department), PageRequest.of(2, 1), 3));

        PageResult<DepartmentSummary> result = departmentService.readDepartments("研发", 3, 1);

        assertThat(result.page()).isEqualTo(3);
        assertThat(result.hasNext()).isFalse();
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(departmentRepository).findByStatusAndDeptNameContaining(eq(RecordStatus.ENABLED), eq("研发"), captor.capture());
        assertThat(captor.getValue().getPageNumber()).isEqualTo(2);
        assertThat(captor.getValue().getPageSize()).isEqualTo(1);
    }

    @Test
    @DisplayName("部门数为真实计数，零就是零")
    void countDepartmentsReturnsRealCount() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        when(departmentRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(0L);

        CountResult result = departmentService.countDepartments();

        assertThat(result.count()).isZero();
    }

    @Test
    @DisplayName("创建部门：部门老总即便有增改准则也不被放行")
    void departmentHeadCannotCreateDepartment() {
        givenOperator(PositionName.DEPARTMENT_HEAD);

        assertThatThrownBy(() -> departmentService.createDepartment(new CreateDepartmentRequest("研发部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("创建部门：负责人不是有效用户时拒绝写入")
    void createDepartmentWithUnknownLeaderIsRejected() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept", "mng:edit:team");
        when(userFacts.exists(55)).thenReturn(false);

        assertThatThrownBy(() -> departmentService.createDepartment(new CreateDepartmentRequest("研发部", 55)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.NOT_FOUND);
        verify(departmentRepository, never()).save(any(Department.class));
    }

    @Test
    @DisplayName("创建部门：管理员放行，并返回负责人姓名")
    void adminCreatesDepartment() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept", "mng:edit:team");
        when(userFacts.exists(55)).thenReturn(true);
        when(userFacts.realNameOf(55)).thenReturn(Optional.of("张三"));
        when(departmentRepository.save(any(Department.class)))
                .thenReturn(OrganizationFixtures.department(8, "研发部", 55));

        DepartmentDetail detail = departmentService.createDepartment(new CreateDepartmentRequest("研发部", 55));

        assertThat(detail.deptId()).isEqualTo(8);
        assertThat(detail.deptName()).isEqualTo("研发部");
        assertThat(detail.leaderName()).isEqualTo("张三");
        assertThat(detail.status()).isEqualTo(RecordStatus.ENABLED.name());
    }

    @Test
    @DisplayName("修改部门：部门老总改自己负责的部门被放行")
    void departmentHeadUpdatesOwnDepartment() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "crt:edit:dept", "mng:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));
        when(departmentRepository.save(department)).thenReturn(department);
        when(userFacts.exists(OPERATOR_ID)).thenReturn(true);
        when(userFacts.realNameOf(OPERATOR_ID)).thenReturn(Optional.of("李四"));

        DepartmentDetail detail = departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", OPERATOR_ID));

        assertThat(detail.deptName()).isEqualTo("研发一部");
        assertThat(department.getDeptName()).isEqualTo("研发一部");
    }

    @Test
    @DisplayName("修改部门：部门老总改别人负责的部门被拒绝")
    void departmentHeadCannotUpdateOthersDepartment() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "crt:edit:dept", "mng:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", 200);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
        assertThat(department.getDeptName()).isEqualTo("研发部");
    }

    @Test
    @DisplayName("修改部门：员工被拦截")
    void staffCannotUpdateDepartment() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", 200);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    @Test
    @DisplayName("读取详情：不存在的部门返回 NOT_FOUND，不返回空对象")
    void readMissingDepartmentIsNotFound() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        when(departmentRepository.findByDeptIdAndStatus(404, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.readDepartment(404))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.NOT_FOUND);
    }

    @Test
    @DisplayName("读取详情：未任命负责人时不编造负责人")
    void detailWithoutLeaderHasNoFabricatedName() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", null);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        DepartmentDetail detail = departmentService.readDepartment(3);

        assertThat(detail.leaderId()).isNull();
        assertThat(detail.leaderName()).isNull();
    }

    @Test
    @DisplayName("删除部门：级联停用下属团队，不影响其它部门")
    void deleteDepartmentCascadesToSubordinateTeams() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept", "mng:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));
        Team first = OrganizationFixtures.team(11, "一队", 3, OPERATOR_ID);
        Team second = OrganizationFixtures.team(12, "二队", 3, 101);
        when(teamRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(List.of(first, second));

        departmentService.deleteDepartment(3);

        assertThat(department.getStatus()).isEqualTo(RecordStatus.DISABLED);
        assertThat(first.getStatus()).isEqualTo(RecordStatus.DISABLED);
        assertThat(second.getStatus()).isEqualTo(RecordStatus.DISABLED);
        verify(teamRepository, times(2)).save(any(Team.class));
    }

    @Test
    @DisplayName("删除部门：无权者不改动任何记录")
    void deleteDepartmentWithoutPermissionChangesNothing() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.deleteDepartment(3)).isInstanceOf(BusinessException.class);

        assertThat(department.getStatus()).isEqualTo(RecordStatus.ENABLED);
        verify(departmentRepository, never()).save(any(Department.class));
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("跨模块读取：不存在的部门给出 NOT_FOUND")
    void requireEnabledDepartmentRejectsUnknownId() {
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.requireEnabledDepartment(9))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.NOT_FOUND);
    }

    @Test
    @DisplayName("跨模块读取：展示路径对不存在的部门给空，而不是把详情请求变成 404")
    void findEnabledDepartmentGivesEmptyForMissing() {
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThat(departmentService.findEnabledDepartment(9)).isEmpty();
        assertThat(departmentService.findEnabledDepartment(null)).isEmpty();
    }
}
