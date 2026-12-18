package com.pandora.server.tests.DepartmentTest;

import com.pandora.server.tests.shared.OrganizationFixtures;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;

import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.schema.Team;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.DepartmentListSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.UserModule.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.UserModule.UserFacts;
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
import static org.assertj.core.api.Assertions.tuple;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.lenient;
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
public class DepartmentServiceTest {

    private static final long OPERATOR_ID = 100;

    @Mock
    private DepartmentRepository departmentRepository;

    @Mock
    TaskOrganizationFacts facts;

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
    private OrganizationPersonnelOperations personnel;

    private DepartmentService departmentService;

    @BeforeEach
    void setUp() {
        PermissionService permissions =
                new PermissionService(rolePermissionRepository, currentActorPort, userFactsPort);
        lenient().when(facts.snapshot()).thenReturn(new TaskOrganizationFacts.Snapshot(
                List.of(), List.of(), List.of()));
        departmentService = new DepartmentService(departmentRepository, userFacts, permissions,
                currentOperatorProvider, personnel, new OrganizationCommandPermission(),
                com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, facts);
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

        PageResult<DepartmentListSummary> result = departmentService.readDepartments(" 研发 ", 0, size);

        assertThat(result.items()).containsExactly(new DepartmentListSummary(3, "研发部", 9L, false));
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

        PageResult<DepartmentListSummary> result = departmentService.readDepartments(null, null, null);

        assertThat(result.items()).containsExactly(new DepartmentListSummary(3, "研发部", 9L, false));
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

        PageResult<DepartmentListSummary> result = departmentService.readDepartments("研发", 2, 1);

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

        PageResult<DepartmentListSummary> result = departmentService.readDepartments(" 研发 ", null, null);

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

    private void givenPage(DepartmentSummary summary) {
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(summary), PageRequest.of(0, 20), 1));
    }

    private void givenSnapshot(TaskOrganizationFacts.Snapshot snapshot) {
        when(facts.snapshot()).thenReturn(snapshot);
    }

    @Test
    @DisplayName("负责人看下属不灰显")
    void leaderSeesSubordinateWithoutRestriction() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.view, PermissionResource.jrnl, "hie:view:jrnl");
        givenSnapshot(new TaskOrganizationFacts.Snapshot(
                List.of(new TaskOrganizationFacts.Person(OPERATOR_ID, Role.DEPARTMENT_HEAD, true, 1, null),
                        new TaskOrganizationFacts.Person(200, Role.EMPLOYEE, true, 1, null)),
                List.of(new TaskOrganizationFacts.DepartmentFact(1, OPERATOR_ID, true)),
                List.of()));
        givenPage(new DepartmentSummary(1, "研发部", OPERATOR_ID));

        var leaderPage = departmentService.readDepartments(null, 0, 20);

        assertThat(leaderPage.items()).containsExactly(
                new DepartmentListSummary(1, "研发部", OPERATOR_ID, false));
        assertThat(leaderPage.items())
                .extracting(DepartmentListSummary::deptId, DepartmentListSummary::deptName,
                        DepartmentListSummary::leaderId)
                .containsExactly(tuple(1, "研发部", OPERATOR_ID));

        // 同一组织事实与同一部门页，只把当前操作者换成该部门的普通成员。
        when(currentOperatorProvider.currentOperator())
                .thenReturn(OrganizationFixtures.userFact(200L, Role.EMPLOYEE));
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.jrnl, "slf:view:jrnl");

        var memberPage = departmentService.readDepartments(null, 0, 20);

        assertThat(memberPage.items()).containsExactly(
                new DepartmentListSummary(1, "研发部", OPERATOR_ID, true));
        assertThat(memberPage.items())
                .extracting(DepartmentListSummary::deptId, DepartmentListSummary::deptName,
                        DepartmentListSummary::leaderId)
                .containsExactly(tuple(1, "研发部", OPERATOR_ID));
        verify(facts, times(2)).snapshot();
    }

    @Test
    @DisplayName("下属看负责人受限，跨部门同样受限")
    void subordinateAndCrossDepartmentRestricted() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.jrnl, "slf:view:jrnl");
        givenSnapshot(new TaskOrganizationFacts.Snapshot(
                List.of(new TaskOrganizationFacts.Person(OPERATOR_ID, Role.EMPLOYEE, true, 1, null),
                        new TaskOrganizationFacts.Person(300, Role.DEPARTMENT_HEAD, true, 1, null),
                        new TaskOrganizationFacts.Person(400, Role.EMPLOYEE, true, 2, null)),
                List.of(new TaskOrganizationFacts.DepartmentFact(1, 300L, true),
                        new TaskOrganizationFacts.DepartmentFact(2, 400L, true)),
                List.of()));
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new DepartmentSummary(1, "研发部", 300L),
                                new DepartmentSummary(2, "市场部", 400L)),
                        PageRequest.of(0, 20), 2));

        var page = departmentService.readDepartments(null, 0, 20);

        assertThat(page.items()).hasSize(2);
        assertThat(page.items().get(0).restrictedBusiness()).isTrue();
        assertThat(page.items().get(1).restrictedBusiness()).isTrue();
        assertThat(page.items())
                .extracting(DepartmentListSummary::deptId, DepartmentListSummary::deptName,
                        DepartmentListSummary::leaderId, DepartmentListSummary::restrictedBusiness)
                .containsExactly(tuple(1, "研发部", 300L, true),
                        tuple(2, "市场部", 400L, true));
    }

    @Test
    @DisplayName("空部门不灰显，混合成员按任一受限")
    void emptyAndMixedDepartments() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenCriterion(Role.ADMIN, PermissionOperation.view, PermissionResource.jrnl, "mng:view:jrnl");
        givenSnapshot(new TaskOrganizationFacts.Snapshot(
                List.of(new TaskOrganizationFacts.Person(500, Role.EMPLOYEE, true, 3, null)),
                List.of(new TaskOrganizationFacts.DepartmentFact(3, 500L, true)),
                List.of()));
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new DepartmentSummary(3, "研发部", 500L),
                                new DepartmentSummary(4, "空部门", null)),
                        PageRequest.of(0, 20), 2));

        var page = departmentService.readDepartments(null, 0, 20);

        assertThat(page.items().get(0).restrictedBusiness()).isTrue();
        assertThat(page.items().get(1).restrictedBusiness()).isFalse();
        assertThat(page.items())
                .extracting(DepartmentListSummary::deptId, DepartmentListSummary::deptName,
                        DepartmentListSummary::leaderId, DepartmentListSummary::restrictedBusiness)
                .containsExactly(tuple(3, "研发部", 500L, true),
                        tuple(4, "空部门", null, false));
        org.mockito.Mockito.verify(facts, org.mockito.Mockito.times(1)).snapshot();
        org.mockito.Mockito.verify(departmentRepository, org.mockito.Mockito.times(1))
                .findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class));
        org.mockito.Mockito.verify(rolePermissionRepository, org.mockito.Mockito.times(1))
                .findActive(Role.ADMIN, PermissionOperation.view.name(), PermissionResource.jrnl.name());
    }

    @Test
    @DisplayName("空页不取组织快照")
    void emptyPageSkipsSnapshot() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(), PageRequest.of(0, 20), 0));

        var page = departmentService.readDepartments(null, 0, 20);

        assertThat(page.items()).isEmpty();
        org.mockito.Mockito.verify(facts, org.mockito.Mockito.never()).snapshot();
    }

    @Test
    @DisplayName("归档部门不计入部门集合与提示")
    void 归档部门不计入部门集合与提示() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.view, PermissionResource.jrnl, "hie:view:jrnl");
        // 快照仍保留归档部门的记录与成员事实：归档只改状态，不物理删除组织事实。
        // 归档部门 9 的成员 600 在当前树中不可达，不能混入有效部门的提示计算。
        TaskOrganizationFacts.Snapshot snapshot = new TaskOrganizationFacts.Snapshot(
                List.of(new TaskOrganizationFacts.Person(OPERATOR_ID, Role.DEPARTMENT_HEAD, true, 1, null),
                        new TaskOrganizationFacts.Person(200, Role.EMPLOYEE, true, 1, null),
                        new TaskOrganizationFacts.Person(600, Role.EMPLOYEE, true, 9, null)),
                List.of(new TaskOrganizationFacts.DepartmentFact(1, OPERATOR_ID, true),
                        new TaskOrganizationFacts.DepartmentFact(9, 600L, false)),
                List.of());
        givenSnapshot(snapshot);
        when(departmentRepository.findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(
                        List.of(new DepartmentSummary(1, "研发部", OPERATOR_ID)),
                        PageRequest.of(0, 20), 1));
        when(departmentRepository.countByStatus(RecordStatus.ENABLED)).thenReturn(1L);

        var page = departmentService.readDepartments(null, 0, 20);
        CountResult count = departmentService.countDepartments();

        assertThat(page.items()).containsExactly(
                new DepartmentListSummary(1, "研发部", OPERATOR_ID, false));
        assertThat(page.items()).extracting(DepartmentListSummary::deptId).doesNotContain(9);
        assertThat(page.total()).isEqualTo(1);
        assertThat(count.count()).isEqualTo(1L);
        // 归档部门及其成员事实仍完整留在本次快照，只是不进入集合、计数与提示计算。
        assertThat(snapshot.people()).contains(
                new TaskOrganizationFacts.Person(600, Role.EMPLOYEE, true, 9, null));
        assertThat(snapshot.departments()).contains(
                new TaskOrganizationFacts.DepartmentFact(9, 600L, false));
        verify(departmentRepository).findSummaries(eq(RecordStatus.ENABLED), eq(""), any(Pageable.class));
        verify(departmentRepository).countByStatus(RecordStatus.ENABLED);
        verify(facts, times(1)).snapshot();
    }

    @Test
    @DisplayName("快照失败不伪装全可见")
    void snapshotFailurePropagates() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenPage(new DepartmentSummary(1, "研发部", 1L));
        when(facts.snapshot()).thenThrow(new IllegalStateException("snapshot down"));

        assertThatThrownBy(() -> departmentService.readDepartments(null, 0, 20))
                .isInstanceOf(IllegalStateException.class);
    }


    @Test
    @DisplayName("溢出偏移在分页查询前被拒绝")
    void readDepartmentsRejectsOverflowingOffsetBeforeQuery() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");

        com.pandora.server.services.shared.ApiException failure =
                org.junit.jupiter.api.Assertions.assertThrows(
                        com.pandora.server.services.shared.ApiException.class,
                        () -> departmentService.readDepartments(null, Integer.MAX_VALUE, 100));
        org.junit.jupiter.api.Assertions.assertEquals(
                com.pandora.server.services.shared.ErrorCode.VALIDATION_FAILED, failure.getCode());
        org.junit.jupiter.api.Assertions.assertTrue(failure.getFields().containsKey("page"));
        org.mockito.Mockito.verify(departmentRepository, org.mockito.Mockito.never())
                .findSummaries(any(), any(), any());
    }

}
