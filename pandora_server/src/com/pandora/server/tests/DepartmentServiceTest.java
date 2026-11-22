package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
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
import com.pandora.server.services.RelationLifecycleService;
import com.pandora.server.services.TaskTopOrderCleaner;
import com.pandora.server.services.UserFacts;
import jakarta.persistence.EntityManager;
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

    @Mock
    private UserLifecycleLockPort userLifecycleLock;

    @Mock
    private EntityManager entityManager;

    @Mock
    private RelationLifecycleService relationLifecycle;

    @Mock
    private TaskTopOrderCleaner taskTopOrderCleaner;

    private DepartmentService departmentService;

    @BeforeEach
    void setUp() {
        PermissionService permissions =
                new PermissionService(rolePermissionRepository, currentActorPort, userFactsPort);
        departmentService = new DepartmentService(
                departmentRepository, teamRepository, userFacts, permissions, currentOperatorProvider,
                userLifecycleLock, entityManager, relationLifecycle, taskTopOrderCleaner);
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

    /** 模拟部门行锁成功后，锁后读取到同一个部门。 */
    private Department givenLockedDepartment(int deptId, Department department) {
        when(departmentRepository.lockByDeptIdAndStatus(deptId, RecordStatus.ENABLED)).thenReturn(1);
        when(departmentRepository.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED))
                .thenReturn(Optional.of(department));
        return department;
    }

    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 50, 99, 100})
    @DisplayName("部门集合：页大小五点原样传给仓储，名称归一化且总数不变")
    void readDepartmentsAcceptsFivePointPageSizes(int size) {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq("研发"), any(Pageable.class)))
                .thenAnswer(invocation -> new PageImpl<>(
                        List.of(new DepartmentSummary(3, "研发部", 9L)), invocation.getArgument(2), 100));

        PageResult<DepartmentSummary> result = departmentService.readDepartments(" 研发 ", 0, size);

        assertThat(result.items()).containsExactly(new DepartmentSummary(3, "研发部", 9L));
        assertThat(result.page()).isZero();
        assertThat(result.size()).isEqualTo(size);
        assertThat(result.total()).isEqualTo(100);
        assertThat(result.last()).isEqualTo(size == 100);
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(departmentRepository).findSummaries(eq(RecordStatus.ENABLED), eq("研发"), captor.capture());
        assertThat(captor.getValue().getPageSize()).isEqualTo(size);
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
    @DisplayName("创建部门：非部门老总不能作为负责人，失败零写")
    void createDepartmentRejectsNonDepartmentHeadLeaders() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        Role[] roles = {Role.ADMIN, Role.FOUNDER, Role.TEAM_LEAD, Role.EMPLOYEE};
        long[] leaderIds = {55L, 56L, 57L, 58L};
        for (int i = 0; i < leaderIds.length; i++) {
            givenUserFact(leaderIds[i], roles[i]);
        }

        for (long leaderId : leaderIds) {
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
    @DisplayName("创建部门：部门老总可作为负责人")
    void createDepartmentAllowsDepartmentHeadLeader() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        long leaderId = 61L;
        givenUserFact(leaderId, Role.DEPARTMENT_HEAD);
        when(departmentRepository.save(any(Department.class)))
                .thenAnswer(invocation -> OrganizationFixtures.savedDepartment(invocation.getArgument(0), 8));

        DepartmentDetail detail = departmentService.createDepartment(
                new CreateDepartmentRequest("研发部", leaderId));

        assertThat(detail.leaderId()).isEqualTo(leaderId);
        verify(departmentRepository).save(any(Department.class));
    }

    @Test
    @DisplayName("创建部门：负责人可缺省或为 null")
    void createDepartmentWithoutLeaderIsAllowed() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        when(departmentRepository.save(any(Department.class)))
                .thenAnswer(invocation -> OrganizationFixtures.savedDepartment(invocation.getArgument(0), 8));

        DepartmentDetail detail = departmentService.createDepartment(
                new CreateDepartmentRequest("研发部", null));

        assertThat(detail.leaderId()).isNull();
        assertThat(detail.leaderName()).isNull();
        verify(departmentRepository).save(any(Department.class));
    }

    @Test
    @DisplayName("修改部门：非部门老总不能作为负责人，失败零写")
    void updateDepartmentRejectsNonDepartmentHeadLeader() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenUserFact(55L, Role.EMPLOYEE);
        Department department = givenLockedDepartment(
                3, OrganizationFixtures.department(3, "研发部", OPERATOR_ID));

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
    @DisplayName("历史低职位部门负责人不获得部门增改权限")
    void lowerLevelDepartmentLeaderDoesNotGainPermission() {
        givenOperator(Role.TEAM_LEAD);
        givenCriterion(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");

        assertThatThrownBy(() -> departmentService.updateDepartment(
                3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("修改部门：部门老总改自己负责的部门被放行")
    void departmentHeadUpdatesOwnDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenUserFact(OPERATOR_ID, Role.DEPARTMENT_HEAD);
        Department department = givenLockedDepartment(
                3, OrganizationFixtures.department(3, "研发部", OPERATOR_ID));
        when(departmentRepository.save(department)).thenReturn(department);
        when(userFacts.realNameOf(OPERATOR_ID)).thenReturn(Optional.of("李四"));

        DepartmentDetail detail = departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", OPERATOR_ID));

        assertThat(detail.deptName()).isEqualTo("研发一部");
        assertThat(department.getDeptName()).isEqualTo("研发一部");
    }

    @Test
    @DisplayName("修改部门：管理员传 null 负责人可清空既有任命")
    void adminClearsDepartmentLeaderWithNull() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        Department department = givenLockedDepartment(
                3, OrganizationFixtures.department(3, "研发部", OPERATOR_ID));
        when(departmentRepository.save(department)).thenReturn(department);

        DepartmentDetail detail = departmentService.updateDepartment(
                3, new UpdateDepartmentRequest("研发部", null));

        assertThat(department.getLeaderId()).isNull();
        assertThat(detail.leaderId()).isNull();
        assertThat(detail.leaderName()).isNull();
        verify(departmentRepository).save(department);
    }

    @Test
    @DisplayName("修改部门：部门老总改别人负责的部门被拒绝")
    void departmentHeadCannotUpdateOthersDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenUserFact(200, Role.DEPARTMENT_HEAD);
        Department department = givenLockedDepartment(
                3, OrganizationFixtures.department(3, "研发部", 200L));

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

        assertThatThrownBy(() -> departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("修改部门：部门老总遇不存在部门先 FORBIDDEN")
    void departmentHeadUpdateMissingDepartmentIsForbidden() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.updateDepartment(
                3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
    }

    @Test
    @DisplayName("修改部门：管理员遇不存在部门返回 404")
    void adminUpdateMissingDepartmentIsNotFound() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.updateDepartment(
                3, new UpdateDepartmentRequest("研发一部", null)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
    }

    @Test
    @DisplayName("删除部门：部门老总遇不存在部门先 FORBIDDEN")
    void departmentHeadDeleteMissingDepartmentIsForbidden() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.deleteDepartment(3))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(teamRepository);
    }

    @Test
    @DisplayName("创建部门：部门老总在读取负责人前就被拒绝")
    void departmentHeadCreateDeniedBeforeLeaderRead() {
        givenOperator(Role.DEPARTMENT_HEAD);

        assertThatThrownBy(() -> departmentService.createDepartment(
                new CreateDepartmentRequest("研发部", 55L)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(userFacts, departmentRepository);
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
        verify(relationLifecycle).disableTeamRelationsForDepartment(3, OPERATOR_ID);
    }

    @Test
    @DisplayName("归档部门：部门锁后、状态落库前在同一事务清空个人顺序")
    void archiveClearsDepartmentTaskDisplayOrdersInSameTransaction() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        Department department = OrganizationFixtures.department(3, "研发部", OPERATOR_ID);
        givenLockedDepartment(3, department);
        when(teamRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(List.of());
        when(taskTopOrderCleaner.clearArchivedDepartment(3)).thenReturn(2);

        departmentService.deleteDepartment(3);

        InOrder order = inOrder(taskTopOrderCleaner, departmentRepository);
        order.verify(departmentRepository).lockByDeptIdAndStatus(3, RecordStatus.ENABLED);
        order.verify(taskTopOrderCleaner).clearArchivedDepartment(3);
        order.verify(departmentRepository).save(department);
        verify(taskTopOrderCleaner, times(1)).clearArchivedDepartment(3);
    }

    @Test
    @DisplayName("删除部门：无权者不改动任何记录")
    void deleteDepartmentWithoutPermissionChangesNothing() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");

        assertThatThrownBy(() -> departmentService.deleteDepartment(3)).isInstanceOf(BusinessException.class);

        verifyNoInteractions(departmentRepository, teamRepository);
    }

    @Test
    @DisplayName("任命负责人：先锁被任命用户，再锁部门并校验锁后职位")
    void updateDepartmentLocksLeaderBeforeDepartment() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(55L, Role.DEPARTMENT_HEAD);
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        Department department = givenLockedDepartment(
                3, OrganizationFixtures.department(3, "研发部", OPERATOR_ID));
        when(departmentRepository.save(department)).thenReturn(department);

        departmentService.updateDepartment(3, new UpdateDepartmentRequest("研发一部", 55L));

        InOrder order = inOrder(userLifecycleLock, departmentRepository);
        order.verify(userLifecycleLock).lock(55L);
        order.verify(departmentRepository).lockByDeptIdAndStatus(3, RecordStatus.ENABLED);
    }

    @Test
    @DisplayName("创建部门任命负责人：先锁被任命用户，再读取其职位")
    void createDepartmentLocksLeaderBeforeReadingFacts() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(55L, Role.DEPARTMENT_HEAD);
        when(departmentRepository.save(any(Department.class)))
                .thenAnswer(invocation -> OrganizationFixtures.savedDepartment(invocation.getArgument(0), 8));

        departmentService.createDepartment(new CreateDepartmentRequest("研发部", 55L));

        InOrder order = inOrder(userLifecycleLock, userFacts);
        order.verify(userLifecycleLock).lock(55L);
        order.verify(userFacts).findUserFact(55L);
    }

    @Test
    @DisplayName("跨模块锁读：先取数据库行锁，再读取锁后的部门")
    void lockEnabledDepartmentLocksBeforeRead() {
        Department department = OrganizationFixtures.department(9, "研发部", OPERATOR_ID);
        when(departmentRepository.lockByDeptIdAndStatus(9, RecordStatus.ENABLED)).thenReturn(1);
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED))
                .thenReturn(Optional.of(department));

        Department locked = departmentService.lockEnabledDepartment(9);

        assertThat(locked).isSameAs(department);
        InOrder order = inOrder(departmentRepository);
        order.verify(departmentRepository).lockByDeptIdAndStatus(9, RecordStatus.ENABLED);
        order.verify(departmentRepository).findByDeptIdAndStatus(9, RecordStatus.ENABLED);
    }

    @Test
    @DisplayName("跨模块锁读：不存在的部门仍给出 NOT_FOUND")
    void lockEnabledDepartmentRejectsUnknownId() {
        when(departmentRepository.lockByDeptIdAndStatus(9, RecordStatus.ENABLED)).thenReturn(0);
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED))
                .thenReturn(Optional.empty());

        assertThatThrownBy(() -> departmentService.lockEnabledDepartment(9))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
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

    @Test
    @DisplayName("集合读取：名称 trim，页码与页大小缺省取 0/20")
    void readDepartmentsTrimsNameAndUsesDefaultPaging() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq("研发"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new DepartmentSummary(3, "研发部", 9L)), PageRequest.of(0, 20), 1));

        PageResult<DepartmentSummary> result = departmentService.readDepartments(" 研发 ", null, null);

        assertThat(result.page()).isZero();
        assertThat(result.size()).isEqualTo(20);
        assertThat(result.total()).isEqualTo(1);
        assertThat(result.last()).isTrue();
        ArgumentCaptor<Pageable> captor = ArgumentCaptor.forClass(Pageable.class);
        verify(departmentRepository).findSummaries(eq(RecordStatus.ENABLED), eq("研发"), captor.capture());
        assertThat(captor.getValue().getPageNumber()).isZero();
        assertThat(captor.getValue().getPageSize()).isEqualTo(20);
    }

    @Test
    @DisplayName("集合读取：负页码与 1..100 之外的页大小在查询前拒绝")
    void readDepartmentsRejectsInvalidPagingBeforeQuery() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");

        assertThatThrownBy(() -> departmentService.readDepartments(null, -1, 20))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("page"));
        assertThatThrownBy(() -> departmentService.readDepartments(null, 0, 0))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("size"));
        assertThatThrownBy(() -> departmentService.readDepartments(null, 0, 101))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("size"));
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("集合读取：无查看准则时在分页查询前拒绝")
    void readDepartmentsRejectsWithoutViewBeforeQuery() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "stp:view:dept");

        assertThatThrownBy(() -> departmentService.readDepartments(null, 0, 20))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("部门数：正数原样返回，不是只处理零的占位实现")
    void countDepartmentsReturnsPositiveCount() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(7L);

        CountResult result = departmentService.countDepartments();

        assertThat(result.count()).isEqualTo(7L);
    }

    @Test
    @DisplayName("部门数：没有查看准则时拒绝且不读取计数")
    void countDepartmentsRequiresView() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "stp:view:dept");

        assertThatThrownBy(() -> departmentService.countDepartments())
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("跨模块严格读取：有效部门原样返回")
    void requireEnabledDepartmentReturnsEnabledDepartment() {
        Department department = OrganizationFixtures.department(9, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED))
                .thenReturn(Optional.of(department));

        assertThat(departmentService.requireEnabledDepartment(9)).isSameAs(department);
    }

    @Test
    @DisplayName("跨模块严格读取：null 标识按不存在处理，不查仓储")
    void requireEnabledDepartmentRejectsNull() {
        assertThatThrownBy(() -> departmentService.requireEnabledDepartment(null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("跨模块锁读：null 标识直接 NOT_FOUND")
    void lockEnabledDepartmentRejectsNullBeforeLock() {
        assertThatThrownBy(() -> departmentService.lockEnabledDepartment(null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("按团队锁部门：null 返回 0，有效团队返回影响行数")
    void lockDepartmentOfTeamHandlesNullAndDelegates() {
        when(departmentRepository.lockByTeamId(11, RecordStatus.ENABLED, RecordStatus.ENABLED))
                .thenReturn(1);
        when(departmentRepository.lockByTeamId(12, RecordStatus.ENABLED, RecordStatus.ENABLED))
                .thenReturn(0);

        assertThat(departmentService.lockDepartmentOfTeam(null)).isZero();
        assertThat(departmentService.lockDepartmentOfTeam(11)).isEqualTo(1);
        assertThat(departmentService.lockDepartmentOfTeam(12)).isZero();
        verify(departmentRepository).lockByTeamId(11, RecordStatus.ENABLED, RecordStatus.ENABLED);
        verify(departmentRepository).lockByTeamId(12, RecordStatus.ENABLED, RecordStatus.ENABLED);
    }

    @Test
    @DisplayName("详情读取：无查看准则时在读取部门前拒绝")
    void readDepartmentRejectsWithoutViewBeforeLookup() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "stp:view:dept");

        assertThatThrownBy(() -> departmentService.readDepartment(3))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("详情读取：有效部门返回负责人姓名")
    void readDepartmentReturnsLeaderName() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        Department department = OrganizationFixtures.department(3, "研发部", 55L);
        when(departmentRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED))
                .thenReturn(Optional.of(department));
        when(userFacts.realNameOf(55L)).thenReturn(Optional.of("张三"));

        DepartmentDetail detail = departmentService.readDepartment(3);

        assertThat(detail.deptId()).isEqualTo(3);
        assertThat(detail.deptName()).isEqualTo("研发部");
        assertThat(detail.leaderId()).isEqualTo(55L);
        assertThat(detail.leaderName()).isEqualTo("张三");
    }

    @Test
    @DisplayName("跨模块展示读取：null 标识直接给空且不查仓储")
    void findEnabledDepartmentTreatsNullAsAbsent() {
        assertThat(departmentService.findEnabledDepartment(null)).isEmpty();
        verifyNoInteractions(departmentRepository);
    }

    @Test
    @DisplayName("跨模块展示读取：有效部门原样返回")
    void findEnabledDepartmentReturnsEnabledDepartment() {
        Department department = OrganizationFixtures.department(9, "研发部", OPERATOR_ID);
        when(departmentRepository.findByDeptIdAndStatus(9, RecordStatus.ENABLED))
                .thenReturn(Optional.of(department));

        assertThat(departmentService.findEnabledDepartment(9).orElseThrow()).isSameAs(department);
    }

    @Test
    @DisplayName("删除部门：没有下属团队时仍停用部门并调用关系失效")
    void deleteDepartmentWithoutTeamsStillDisablesAndCascades() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        Department department = givenLockedDepartment(
                3, OrganizationFixtures.department(3, "研发部", OPERATOR_ID));
        when(teamRepository.findByDeptIdAndStatus(3, RecordStatus.ENABLED)).thenReturn(List.of());

        departmentService.deleteDepartment(3);

        assertThat(department.getStatus()).isEqualTo(RecordStatus.DISABLED);
        verify(departmentRepository).save(department);
        verify(teamRepository, never()).save(any(Team.class));
        verify(relationLifecycle).disableTeamRelationsForDepartment(3, OPERATOR_ID);
    }
}
