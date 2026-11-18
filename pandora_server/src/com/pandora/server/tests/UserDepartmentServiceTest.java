package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TeamMemberFacts;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InOrder;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * 用户—部门关系服务的行为。
 *
 * <p>重点验证三类容易写错的语义：两个方向读取的一致性、新增与移除的幂等、
 * 以及移除关系对团队归属一致性的保护。
 */
@ExtendWith(MockitoExtension.class)
class UserDepartmentServiceTest {

    private static final long OPERATOR_ID = 100;

    private static final int DEPARTMENT_ID = 3;

    private static final int OTHER_DEPARTMENT_ID = 4;

    private static final long TARGET_USER_ID = 77;

    @Mock
    private UserDepartmentRepository userDepartmentRepository;

    @Mock
    private DepartmentService departmentService;

    @Mock
    private TeamMemberFacts teamMemberFacts;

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

    private UserDepartmentService userDepartmentService;

    @BeforeEach
    void setUp() {
        PermissionService permissions =
                new PermissionService(rolePermissionRepository, currentActorPort, userFactsPort);
        userDepartmentService = new UserDepartmentService(userDepartmentRepository, departmentService,
                teamMemberFacts, userFacts, permissions, currentOperatorProvider, userLifecycleLock);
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

    private Department givenOtherDepartmentLedBy(Long leaderId) {
        Department department = OrganizationFixtures.department(OTHER_DEPARTMENT_ID, "市场部", leaderId);
        when(departmentService.lockEnabledDepartment(OTHER_DEPARTMENT_ID)).thenReturn(department);
        return department;
    }

    @Test
    @DisplayName("查询：两端都不给时不返回全量关系")
    void readRequiresOneEnd() {
        givenOperator(Role.EMPLOYEE);

        assertThatThrownBy(() -> userDepartmentService.readRelations(null, null))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                        .containsKeys("userId", "deptId"));
    }

    @Test
    @DisplayName("查询：两端都给时拒答，并指明冲突的两端")
    void readRejectsBothEnds() {
        givenOperator(Role.EMPLOYEE);

        assertThatThrownBy(() -> userDepartmentService.readRelations(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                        .containsKeys("userId", "deptId"));
    }

    @Test
    @DisplayName("查询：按用户端给出该用户的全部部门归属")
    void readByUser() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(userDepartmentRepository.findEntriesByUserId(TARGET_USER_ID, RecordStatus.ENABLED))
                .thenReturn(List.of(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID)));

        List<UserDepartmentEntry> entries = userDepartmentService.readRelations(TARGET_USER_ID, null);

        assertThat(entries).containsExactly(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
    }

    @Test
    @DisplayName("查询：按部门端给出该部门的全部成员归属")
    void readByDepartment() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        when(userDepartmentRepository.findEntriesByDeptId(DEPARTMENT_ID, RecordStatus.ENABLED))
                .thenReturn(List.of(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID)));

        List<UserDepartmentEntry> entries = userDepartmentService.readRelations(null, DEPARTMENT_ID);

        assertThat(entries).containsExactly(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
    }

    @Test
    @DisplayName("查询：五个职位都可在 dept:view 放行后读取")
    void readWorksForAllFiveRoles() {
        Role[] roles = {Role.ADMIN, Role.FOUNDER, Role.DEPARTMENT_HEAD, Role.TEAM_LEAD, Role.EMPLOYEE};
        for (Role role : roles) {
            givenOperator(role);
            givenCriterion(role, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
            when(userDepartmentRepository.findEntriesByUserId(TARGET_USER_ID, RecordStatus.ENABLED))
                    .thenReturn(List.of(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID)));

            assertThat(userDepartmentService.readRelations(TARGET_USER_ID, null))
                    .containsExactly(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
        }
    }

    @Test
    @DisplayName("查询：矩阵 stp 时拒绝且不查关系")
    void readRejectsWhenMatrixSaysStop() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "stp:view:dept");

        assertThatThrownBy(() -> userDepartmentService.readRelations(TARGET_USER_ID, null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).findEntriesByUserId(any(), any());
    }

    @Test
    @DisplayName("查询：未认证/离职由共享认证边界拒绝")
    void readRejectsUnauthenticatedActor() {
        when(currentOperatorProvider.currentOperator())
                .thenThrow(new BusinessException("UNAUTHENTICATED", 401, "未认证或凭据无效"));

        assertThatThrownBy(() -> userDepartmentService.readRelations(TARGET_USER_ID, null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("UNAUTHENTICATED");
        verify(userDepartmentRepository, never()).findEntriesByUserId(any(), any());
    }

    @Test
    @DisplayName("查询：读取不授予维护资格")
    void readDoesNotGrantWrite() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");
        when(userDepartmentRepository.findEntriesByUserId(TARGET_USER_ID, RecordStatus.ENABLED))
                .thenReturn(List.of(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID)));

        assertThat(userDepartmentService.readRelations(TARGET_USER_ID, null)).hasSize(1);
        assertThatThrownBy(() -> userDepartmentService.add(
                new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
    }

    @Test
    @DisplayName("新增：缺少标识时指明字段，不写入")
    void addRequiresBothEnds() {
        givenOperator(Role.ADMIN);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(null, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("userId"));
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());
    }

    @Test
    @DisplayName("新增：员工基准无权时先 FORBIDDEN，不读部门")
    void staffAddDeniedBeforeDepartmentRead() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");

        assertThatThrownBy(() -> userDepartmentService.add(
                new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentService, userDepartmentRepository);
    }

    @Test
    @DisplayName("新增：部门老总遇不存在部门先 FORBIDDEN，不泄露 404")
    void departmentHeadAddMissingDepartmentIsForbidden() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        assertThatThrownBy(() -> userDepartmentService.add(
                new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());
    }

    @Test
    @DisplayName("新增：管理员遇不存在部门返回 404")
    void adminAddMissingDepartmentIsNotFound() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        assertThatThrownBy(() -> userDepartmentService.add(
                new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());
    }

    @Test
    @DisplayName("新增：用户端不存在时返回 NOT_FOUND，不新增关系")
    void addRejectsUnknownUser() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.findUserFact(TARGET_USER_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("NOT_FOUND");
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());
    }

    @Test
    @DisplayName("新增：员工被拦截，不因其与目标用户的关系而放行")
    void staffCannotMaintainRelation() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());
        verifyNoInteractions(departmentService);
    }

    @Test
    @DisplayName("新增：部门老总能维护本人负责部门内的普通成员")
    void departmentHeadMaintainsOrdinaryMemberInOwnDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenUserFact(OPERATOR_ID, Role.DEPARTMENT_HEAD);
        givenUserFact(TARGET_USER_ID, Role.EMPLOYEE);
        givenDepartmentLedBy(OPERATOR_ID);

        UserDepartmentEntry entry =
                userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        assertThat(entry).isEqualTo(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
        verify(userDepartmentRepository).upsertEnabled(TARGET_USER_ID, DEPARTMENT_ID);
    }

    @Test
    @DisplayName("新增：先锁目标用户，再锁部门并读取用户事实")
    void addLocksTargetUserBeforeDepartment() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(TARGET_USER_ID, Role.EMPLOYEE);
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);

        userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        InOrder order = inOrder(userLifecycleLock, departmentService, userFacts);
        order.verify(userLifecycleLock).lock(TARGET_USER_ID);
        order.verify(departmentService).lockEnabledDepartment(DEPARTMENT_ID);
        order.verify(userFacts).findUserFact(TARGET_USER_ID);
    }

    @Test
    @DisplayName("新增：部门老总不能维护其他部门的成员关系")
    void departmentHeadCannotMaintainOtherDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenOtherDepartmentLedBy(200L);
        givenUserFact(200L, Role.DEPARTMENT_HEAD);

        assertThatThrownBy(() -> userDepartmentService.add(
                new CreateUserDepartmentRequest(TARGET_USER_ID, OTHER_DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());
    }

    @Test
    @DisplayName("新增：部门成员职位上限为部门老总，高位目标400且零写，低职位允许")
    void departmentMemberPositionCeiling() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);

        long[] targets = {11L, 12L, 13L, 14L, 15L};
        Role[] roles = {Role.ADMIN, Role.FOUNDER, Role.DEPARTMENT_HEAD, Role.TEAM_LEAD, Role.EMPLOYEE};
        for (int i = 0; i < targets.length; i++) {
            givenUserFact(targets[i], roles[i]);
        }
        for (int i = 0; i < 2; i++) {
            long targetId = targets[i];
            assertThatThrownBy(() -> userDepartmentService.add(
                    new CreateUserDepartmentRequest(targetId, DEPARTMENT_ID)))
                    .isInstanceOf(BusinessException.class)
                    .satisfies(ex -> assertThat(((BusinessException) ex).code())
                            .isEqualTo("VALIDATION_FAILED"))
                    .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                            .containsKey("userId"));
        }
        verify(userDepartmentRepository, never()).upsertEnabled(any(), any());

        for (int i = 2; i < targets.length; i++) {
            long targetId = targets[i];
            userDepartmentService.add(new CreateUserDepartmentRequest(targetId, DEPARTMENT_ID));
        }
        verify(userDepartmentRepository, times(3)).upsertEnabled(any(), any());
    }

    @Test
    @DisplayName("新增：重复提交仍走同一条原子 upsert，保持成功幂等")
    void addIsIdempotent() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);
        givenUserFact(TARGET_USER_ID, Role.EMPLOYEE);

        UserDepartmentEntry first =
                userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));
        UserDepartmentEntry second =
                userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        assertThat(first).isEqualTo(second);
        verify(userDepartmentRepository, times(2)).upsertEnabled(TARGET_USER_ID, DEPARTMENT_ID);
        // 为审计 before_json 读取当前关系状态；只读、不写，仍由同一条原子 upsert 落库。
        verify(userDepartmentRepository, times(2))
                .findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID);
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：破坏团队归属一致性时拒绝，且已有关系不变")
    void removeBlockedWhenTeamConsistencyBreaks() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(teamMemberFacts.lockInvolvementInDepartmentTeams(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(true);

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("deptId"));
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：团队成员事实不可用时显式失败，不把不可用当成无成员")
    void unavailableTeamMemberFactsFailsWithoutRemovingOwnership() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        UserDepartment existing =
                OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED);
        when(teamMemberFacts.lockInvolvementInDepartmentTeams(TARGET_USER_ID, DEPARTMENT_ID))
                .thenThrow(new IllegalStateException("团队成员事实不可用"));

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(IllegalStateException.class)
                .hasMessage("团队成员事实不可用");
        assertThat(existing.getStatus()).isEqualTo(RecordStatus.ENABLED);
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：员工基准无权时先 FORBIDDEN，不读部门")
    void staffRemoveDeniedBeforeDepartmentRead() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verifyNoInteractions(departmentService, userDepartmentRepository);
    }

    @Test
    @DisplayName("移除：部门老总遇不存在部门先 FORBIDDEN")
    void departmentHeadRemoveMissingDepartmentIsForbidden() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：目标部门本身不存在时返回 NOT_FOUND，不按幂等成功处理")
    void removeRejectsMissingDepartment() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        when(departmentService.lockEnabledDepartment(DEPARTMENT_ID))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("NOT_FOUND"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).isEmpty());
        verify(userDepartmentRepository, never()).findByUserIdAndDeptId(any(), any());
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
        verify(userFacts, never()).exists(TARGET_USER_ID);
        verify(teamMemberFacts, never()).lockInvolvementInDepartmentTeams(any(), any());
    }

    @Test
    @DisplayName("移除：部门老总不能维护其他部门，且不读取关系细节")
    void departmentHeadCannotRemoveRelationInOtherDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenOtherDepartmentLedBy(200L);
        givenUserFact(200L, Role.DEPARTMENT_HEAD);

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, OTHER_DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).findByUserIdAndDeptId(any(), any());
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
        verify(userFacts, never()).exists(TARGET_USER_ID);
        verify(teamMemberFacts, never()).lockInvolvementInDepartmentTeams(any(), any());
    }

    @Test
    @DisplayName("移除：关系本就不存在时保持成功，且不改动任何记录")
    void removeMissingRelationSucceeds() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(Optional.empty());

        userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID);

        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：已停用的关系重复移除仍保持成功")
    void removeAlreadyDisabledSucceeds() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID))
                .thenReturn(Optional.of(OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.DISABLED)));

        userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID);

        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：有效关系被置为停用，而不是删除记录")
    void removeDisablesRelation() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        UserDepartment existing =
                OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID))
                .thenReturn(Optional.of(existing));

        userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID);

        assertThat(existing.getStatus()).isEqualTo(RecordStatus.DISABLED);
        verify(userDepartmentRepository).save(existing);
    }

    @Test
    @DisplayName("移除：历史高位关系不被新增资格检查堵住")
    void removeHighLevelHistoricalRelationIsNotBlocked() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        org.mockito.Mockito.lenient().when(userFacts.findUserFact(TARGET_USER_ID))
                .thenReturn(Optional.of(OrganizationFixtures.userFact(TARGET_USER_ID, Role.ADMIN)));
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        UserDepartment existing =
                OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID))
                .thenReturn(Optional.of(existing));
        when(userDepartmentRepository.save(existing)).thenReturn(existing);

        userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID);

        assertThat(existing.getStatus()).isEqualTo(RecordStatus.DISABLED);
        verify(userDepartmentRepository).save(existing);
    }

    @Test
    @DisplayName("跨模块事实：只认有效归属")
    void userBelongsToDepartmentOnlyCountsEnabledRelations() {
        when(userDepartmentRepository.existsByUserIdAndDeptIdAndStatus(TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED))
                .thenReturn(true);

        assertThat(userDepartmentService.userBelongsToDepartment(TARGET_USER_ID, DEPARTMENT_ID)).isTrue();
        assertThat(userDepartmentService.userBelongsToDepartment(null, DEPARTMENT_ID)).isFalse();
        assertThat(userDepartmentService.userBelongsToDepartment(TARGET_USER_ID, null)).isFalse();
        assertThat(userDepartmentService.userBelongsToDepartment(999L, DEPARTMENT_ID)).isFalse();
    }

    @Test
    @DisplayName("跨模块锁读：有效归属影响行数为正为真，null 端不查仓储")
    void lockActiveMembershipReflectsAffectedRowsAndRejectsNullEnds() {
        when(userDepartmentRepository.lockActiveByUserIdAndDeptId(
                TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED)).thenReturn(1);

        assertThat(userDepartmentService.lockActiveMembership(TARGET_USER_ID, DEPARTMENT_ID)).isTrue();
        assertThat(userDepartmentService.lockActiveMembership(null, DEPARTMENT_ID)).isFalse();
        assertThat(userDepartmentService.lockActiveMembership(TARGET_USER_ID, null)).isFalse();
        verify(userDepartmentRepository, times(1))
                .lockActiveByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED);
    }

    @Test
    @DisplayName("跨模块锁读：影响行数为 0 时返回 false，不把未命中当有效归属")
    void lockActiveMembershipReturnsFalseWhenNoRowMatches() {
        when(userDepartmentRepository.lockActiveByUserIdAndDeptId(
                TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED)).thenReturn(0);

        assertThat(userDepartmentService.lockActiveMembership(TARGET_USER_ID, DEPARTMENT_ID)).isFalse();
        verify(userDepartmentRepository)
                .lockActiveByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED);
    }
}
