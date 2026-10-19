package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UpdateDepartmentRequest;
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
 * <p>权限判定用真实的 {@link PermissionService} 加模拟的配置仓储，而不是把权限服务也模拟掉 ——
 * 后者会让「无权时被拦住」这类用例变成在验证模拟对象自己。
 *
 * <p>全程不连数据库。
 */
@ExtendWith(MockitoExtension.class)
class DepartmentServiceTest {

    private static final long OPERATOR_ID = 100;

    @Mock
    private DepartmentRepository departmentRepository;

    @Mock
    private TeamRepository teamRepository;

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

    private DepartmentService departmentService;

    @BeforeEach
    void setUp() {
        PermissionService permissions =
                new PermissionService(rolePermissionRepository, currentActorPort, userFactsPort);
        departmentService = new DepartmentService(
                departmentRepository, teamRepository, userFacts, permissions, currentOperatorProvider);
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

    @Test
    @DisplayName("集合读取：仓储直接给出摘要，页码按 0 起对外，并明示还有下一页")
    void readDepartmentsReturnsPagedSummaries() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new DepartmentSummary(3, "研发部", 9L)), PageRequest.of(0, 20), 40));

        PageResult<DepartmentSummary> result = departmentService.readDepartments(null, null, null);

        assertThat(result.items()).containsExactly(new DepartmentSummary(3, "研发部", 9L));
        assertThat(result.page()).isEqualTo(0);
        assertThat(result.size()).isEqualTo(20);
        assertThat(result.total()).isEqualTo(40);
        assertThat(result.last()).isFalse();
    }

    @Test
    @DisplayName("集合读取：末页明示没有下一页，客户端据此停止翻页")
    void readDepartmentsReportsLastPage() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq("研发"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new DepartmentSummary(3, "研发部", 9L)), PageRequest.of(2, 1), 3));

        PageResult<DepartmentSummary> result = departmentService.readDepartments("研发", 2, 1);

        assertThat(result.page()).isEqualTo(2);
        assertThat(result.last()).isTrue();
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(departmentRepository).findSummaries(eq(RecordStatus.ENABLED), eq("研发"), captor.capture());
        assertThat(captor.getValue().getPageNumber()).isEqualTo(2);
        assertThat(captor.getValue().getPageSize()).isEqualTo(1);
        assertThat(captor.getValue().getSort().isSorted()).isFalse();
    }

    @Test
    @DisplayName("部门数为真实计数，零就是零")
    void countDepartmentsReturnsRealCount() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(0L);

        CountResult result = departmentService.countDepartments();

        assertThat(result.count()).isZero();
    }

    @Test
    @DisplayName("创建部门：部门老总即便有增改准则也不被放行")
    void departmentHeadCannotCreateDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);

        assertThatThrownBy(() -> departmentService.createDepartment(new CreateDepartmentRequest("研发部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("创建部门：负责人不是有效用户时拒绝写入")
    void createDepartmentWithUnknownLeaderIsRejected() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        when(userFacts.findUserFact(55L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.createDepartment(new CreateDepartmentRequest("研发部", 55L)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verify(departmentRepository, never()).save(any(Department.class));
    }

    @Test
    @DisplayName("创建部门：管理员放行，并返回负责人姓名")
    void adminCreatesDepartment() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(55L, Role.DEPARTMENT_HEAD);
        when(userFacts.realNameOf(55L)).thenReturn(Optional.of("张三"));
        when(departmentRepository.save(any(Department.class)))
                .thenReturn(OrganizationFixtures.department(8, "研发部", 55L));

        DepartmentDetail detail = departmentService.createDepartment(new CreateDepartmentRequest("研发部", 55L));

        assertThat(detail.deptId()).isEqualTo(8);
        assertThat(detail.deptName()).isEqualTo("研发部");
        assertThat(detail.leaderName()).isEqualTo("张三");
        assertThat(detail.status()).isEqualTo(RecordStatus.ENABLED.name());
    }

    @Test
    @DisplayName("创建部门：管理员与创始人不能作为负责人，失败零写")
    void createDepartmentRejectsHighLevelLeaders() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(55L, Role.ADMIN);
        givenUserFact(56L, Role.FOUNDER);

        for (long leaderId : new long[]{55L, 56L}) {
            assertThatThrownBy(() -> departmentService.createDepartment(
                    new CreateDepartmentRequest("研发部", leaderId)))
                    .isInstanceOf(BusinessException.class)
                    .satisfies(ex -> assertThat(((BusinessException) ex).code())
                            .isEqualTo("VALIDATION_FAILED"))
                    .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                            .containsKey("leaderId"));
        }
        verify(departmentRepository, never()).save(any(Department.class));
    }

    @Test
    @DisplayName("创建部门：部门老总、团队长与员工均可作为负责人")
    void createDepartmentAllowsLowerLevelLeaders() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        Role[] roles = {Role.DEPARTMENT_HEAD, Role.TEAM_LEAD, Role.EMPLOYEE};
        long[] leaderIds = {61L, 62L, 63L};
        for (int i = 0; i < leaderIds.length; i++) {
            givenUserFact(leaderIds[i], roles[i]);
        }
        when(departmentRepository.save(any(Department.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        for (long leaderId : leaderIds) {
            DepartmentDetail detail = departmentService.createDepartment(
                    new CreateDepartmentRequest("研发部", leaderId));
            assertThat(detail.leaderId()).isEqualTo(leaderId);
        }
        verify(departmentRepository, times(3)).save(any(Department.class));
    }

    @Test
    @DisplayName("修改部门：管理员或创始人不能作为负责人，失败零写")
    void updateDepartmentRejectsHighLevelLeader() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenUserFact(55L, Role.FOUNDER);
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.updateDepartment(
                3, new UpdateDepartmentRequest("研发一部", 55L)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code())
                        .isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                        .containsKey("leaderId"));
        assertThat(department.getDeptName()).isEqualTo("研发部");
        verify(departmentRepository, never()).save(any(Department.class));
    }

    @Test
    @DisplayName("较低职位被任命为部门负责人，不因此获得部门增改权限")
    void lowerLevelDepartmentLeaderDoesNotGainPermission() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");
        givenUserFact(OPERATOR_ID, Role.TEAM_LEAD);
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.updateDepartment(
                3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(department.getDeptName()).isEqualTo("研发部");
    }

    @Test
    @DisplayName("修改部门：部门老总改自己负责的部门被放行")
    void departmentHeadUpdatesOwnDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenUserFact(OPERATOR_ID, Role.DEPARTMENT_HEAD);
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));
        when(departmentRepository.save(department)).thenReturn(department);
        when(userFacts.realNameOf(OPERATOR_ID)).thenReturn(Optional.of("李四"));

        DepartmentDetail detail = departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", OPERATOR_ID));

        assertThat(detail.deptName()).isEqualTo("研发一部");
        assertThat(department.getDeptName()).isEqualTo("研发一部");
    }

    @Test
    @DisplayName("修改部门：部门老总改别人负责的部门被拒绝")
    void departmentHeadCannotUpdateOthersDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenUserFact(200, Role.DEPARTMENT_HEAD);
        Department department = OrganizationFixtures.department(3, "研发部", 200L);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        assertThat(department.getDeptName()).isEqualTo("研发部");
    }

    @Test
    @DisplayName("修改部门：员工被拦截")
    void staffCannotUpdateDepartment() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");
        Department department = OrganizationFixtures.department(3, "研发部", 200L);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        assertThatThrownBy(() -> departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
    }

    @Test
    @DisplayName("读取详情：不存在的部门返回 NOT_FOUND，不返回空对象")
    void readMissingDepartmentIsNotFound() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.findByDeptIdAndStatus(404, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.readDepartment(404))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
    }

    @Test
    @DisplayName("读取详情：未任命负责人时不编造负责人")
    void detailWithoutLeaderHasNoFabricatedName() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        Department department = OrganizationFixtures.department(3, "研发部", null);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));

        DepartmentDetail detail = departmentService.readDepartment(3);

        assertThat(detail.leaderId()).isNull();
        assertThat(detail.leaderName()).isNull();
    }

    @Test
    @DisplayName("删除部门：级联停用下属团队，不影响其它部门")
    void deleteDepartmentCascadesToSubordinateTeams() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.of(department));
        Team first = OrganizationFixtures.team(11, "一队", 3, OPERATOR_ID);
        Team second = OrganizationFixtures.team(12, "二队", 3, 101L);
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
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");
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
                .isEqualTo("NOT_FOUND");
    }

    @Test
    @DisplayName("跨模块读取：展示路径对不存在的部门给空，而不是把详情请求变成 404")
    void findEnabledDepartmentGivesEmptyForMissing() {
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThat(departmentService.findEnabledDepartment(9)).isEmpty();
        assertThat(departmentService.findEnabledDepartment(null)).isEmpty();
    }
}
