package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserFactsPort;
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
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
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

    private UserDepartmentService userDepartmentService;

    @BeforeEach
    void setUp() {
        PermissionService permissions =
                new PermissionService(rolePermissionRepository, currentActorPort, userFactsPort);
        userDepartmentService = new UserDepartmentService(userDepartmentRepository, departmentService,
                teamMemberFacts, userFacts, permissions, currentOperatorProvider);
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
        when(departmentService.requireEnabledDepartment(DEPARTMENT_ID)).thenReturn(department);
        return department;
    }

    private Department givenOtherDepartmentLedBy(Long leaderId) {
        Department department = OrganizationFixtures.department(OTHER_DEPARTMENT_ID, "市场部", leaderId);
        when(departmentService.requireEnabledDepartment(OTHER_DEPARTMENT_ID)).thenReturn(department);
        return department;
    }

    @Test
    @DisplayName("查询：两端都不给时不返回全量关系")
    void readRequiresOneEnd() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");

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
        givenCriterion(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.dept, "mng:view:dept");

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
    @DisplayName("新增：缺少标识时指明字段，不写入")
    void addRequiresBothEnds() {
        givenOperator(Role.ADMIN);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(null, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("userId"));
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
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
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：员工被拦截，不因其与目标用户的关系而放行")
    void staffCannotMaintainRelation() {
        givenOperator(Role.EMPLOYEE);
        givenCriterion(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.dept, "stp:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo("FORBIDDEN");
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：部门老总能维护本人负责部门内的普通成员")
    void departmentHeadMaintainsOrdinaryMemberInOwnDepartment() {
        givenOperator(Role.DEPARTMENT_HEAD);
        givenCriterion(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.dept, "crt:edit:dept");
        givenUserFact(OPERATOR_ID, Role.DEPARTMENT_HEAD);
        givenUserFact(TARGET_USER_ID, Role.EMPLOYEE);
        givenDepartmentLedBy(OPERATOR_ID);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(Optional.empty());
        when(userDepartmentRepository.save(any(UserDepartment.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        UserDepartmentEntry entry =
                userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        assertThat(entry).isEqualTo(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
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
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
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
        for (int i = 2; i < targets.length; i++) {
            when(userDepartmentRepository.findByUserIdAndDeptId(targets[i], DEPARTMENT_ID))
                    .thenReturn(Optional.empty());
        }
        when(userDepartmentRepository.save(any(UserDepartment.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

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
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));

        for (int i = 2; i < targets.length; i++) {
            long targetId = targets[i];
            userDepartmentService.add(new CreateUserDepartmentRequest(targetId, DEPARTMENT_ID));
        }
        verify(userDepartmentRepository, times(3)).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：重复提交保持成功且不产生第二条关系")
    void addIsIdempotent() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);
        givenUserFact(TARGET_USER_ID, Role.EMPLOYEE);
        UserDepartment existing =
                OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID))
                .thenReturn(Optional.of(existing));

        UserDepartmentEntry entry =
                userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        assertThat(entry).isEqualTo(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：解除过归属后重新加入，复用原记录而不是撞唯一键")
    void addReusesDisabledRelation() {
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenUserFact(OPERATOR_ID, Role.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);
        givenUserFact(TARGET_USER_ID, Role.EMPLOYEE);
        UserDepartment existing =
                OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.DISABLED);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID))
                .thenReturn(Optional.of(existing));
        when(userDepartmentRepository.save(existing)).thenReturn(existing);

        userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        assertThat(existing.getStatus()).isEqualTo(RecordStatus.ENABLED);
        verify(userDepartmentRepository).save(existing);
    }

    @Test
    @DisplayName("移除：破坏团队归属一致性时拒绝，且已有关系不变")
    void removeBlockedWhenTeamConsistencyBreaks() {
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        givenOperator(Role.ADMIN);
        givenCriterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.dept, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(teamMemberFacts.userInvolvedInDepartmentTeams(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(true);

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo("VALIDATION_FAILED"))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("deptId"));
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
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
    }
}
