package com.pandora.server.tests;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.PermissionGate;
import com.pandora.server.services.PermissionModule;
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

    private static final int OPERATOR_ID = 100;

    private static final int DEPARTMENT_ID = 3;

    private static final int TARGET_USER_ID = 77;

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
    private CurrentOperatorProvider currentOperatorProvider;

    private UserDepartmentService userDepartmentService;

    @BeforeEach
    void setUp() {
        PermissionGate permissionGate = new PermissionModule(rolePermissionRepository, userFacts);
        userDepartmentService = new UserDepartmentService(userDepartmentRepository, departmentService,
                teamMemberFacts, userFacts, permissionGate, currentOperatorProvider);
    }

    private void givenOperator(PositionName positionName) {
        when(currentOperatorProvider.currentOperator())
                .thenReturn(OrganizationFixtures.operator(OPERATOR_ID, positionName));
    }

    private void givenConfig(PositionName roleName, String deptEdit) {
        // 先造好配置再打桩：夹具内部会创建并打桩模拟对象，放进 thenReturn 参数里会与
        // 外层打桩交错，被 Mockito 判为「未完成的打桩」。
        java.util.List<com.pandora.server.schema.RolePermission> configs =
                OrganizationFixtures.deptAndTeamConfig(roleName, deptEdit, "mng:edit:team");
        when(rolePermissionRepository.findByRoleNameAndStatus(roleName, RecordStatus.ENABLED))
                .thenReturn(configs);
    }

    private Department givenDepartmentLedBy(Integer leaderId) {
        Department department = OrganizationFixtures.department(DEPARTMENT_ID, "研发部", leaderId);
        when(departmentService.requireEnabledDepartment(DEPARTMENT_ID)).thenReturn(department);
        return department;
    }

    @Test
    @DisplayName("查询：两端都不给时不返回全量关系")
    void readRequiresOneEnd() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept");

        assertThatThrownBy(() -> userDepartmentService.readRelations(null, null))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo(ErrorCode.VALIDATION_FAILED))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields())
                        .containsKeys("userId", "deptId"));
    }

    @Test
    @DisplayName("查询：两端都给时拒答，不替调用方猜")
    void readRejectsBothEnds() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept");

        assertThatThrownBy(() -> userDepartmentService.readRelations(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.VALIDATION_FAILED);
    }

    @Test
    @DisplayName("查询：按用户端给出该用户的全部部门归属")
    void readByUser() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept");
        when(userDepartmentRepository.findByUserIdAndStatus(TARGET_USER_ID, RecordStatus.ENABLED))
                .thenReturn(List.of(OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED)));

        List<UserDepartmentEntry> entries = userDepartmentService.readRelations(TARGET_USER_ID, null);

        assertThat(entries).containsExactly(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
    }

    @Test
    @DisplayName("查询：按部门端给出该部门的全部成员归属")
    void readByDepartment() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept");
        when(userDepartmentRepository.findByDeptIdAndStatus(DEPARTMENT_ID, RecordStatus.ENABLED))
                .thenReturn(List.of(OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED)));

        List<UserDepartmentEntry> entries = userDepartmentService.readRelations(null, DEPARTMENT_ID);

        assertThat(entries).containsExactly(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
    }

    @Test
    @DisplayName("新增：缺少标识时指明字段，不写入")
    void addRequiresBothEnds() {
        givenOperator(PositionName.ADMIN);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(null, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("userId"));
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：用户端不存在时返回 NOT_FOUND，不新增关系")
    void addRejectsUnknownUser() {
        givenOperator(PositionName.ADMIN);
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(false);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.NOT_FOUND);
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：员工被拦截，不因其与目标用户的关系而放行")
    void staffCannotMaintainRelation() {
        givenOperator(PositionName.STAFF);
        givenConfig(PositionName.STAFF, "stp:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("新增：部门老总不能直接维护普通团队成员的部门关系")
    void departmentHeadCannotMaintainOrdinaryMember() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "crt:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        when(teamMemberFacts.userLeadsTeamOfDepartment(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(false);

        assertThatThrownBy(() -> userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID)))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    @Test
    @DisplayName("新增：部门老总可维护本人负责部门下团队负责人的部门关系")
    void departmentHeadMaintainsTeamLeaderOfOwnDepartment() {
        givenOperator(PositionName.DEPARTMENT_HEAD);
        givenConfig(PositionName.DEPARTMENT_HEAD, "crt:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
        when(teamMemberFacts.userLeadsTeamOfDepartment(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(true);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(Optional.empty());
        when(userDepartmentRepository.save(any(UserDepartment.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        UserDepartmentEntry entry =
                userDepartmentService.add(new CreateUserDepartmentRequest(TARGET_USER_ID, DEPARTMENT_ID));

        assertThat(entry).isEqualTo(new UserDepartmentEntry(TARGET_USER_ID, DEPARTMENT_ID));
    }

    @Test
    @DisplayName("新增：重复提交保持成功且不产生第二条关系")
    void addIsIdempotent() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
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
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userFacts.exists(TARGET_USER_ID)).thenReturn(true);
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
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(teamMemberFacts.userInvolvedInDepartmentTeams(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(true);

        assertThatThrownBy(() -> userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID))
                .isInstanceOf(BusinessException.class)
                .satisfies(ex -> assertThat(((BusinessException) ex).code()).isEqualTo(ErrorCode.VALIDATION_FAILED))
                .satisfies(ex -> assertThat(((BusinessException) ex).fields()).containsKey("deptId"));
        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：关系本就不存在时保持成功，且不改动任何记录")
    void removeMissingRelationSucceeds() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID)).thenReturn(Optional.empty());

        userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID);

        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：已停用的关系重复移除仍保持成功")
    void removeAlreadyDisabledSucceeds() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept");
        givenDepartmentLedBy(OPERATOR_ID);
        when(userDepartmentRepository.findByUserIdAndDeptId(TARGET_USER_ID, DEPARTMENT_ID))
                .thenReturn(Optional.of(OrganizationFixtures.relation(1, TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.DISABLED)));

        userDepartmentService.remove(TARGET_USER_ID, DEPARTMENT_ID);

        verify(userDepartmentRepository, never()).save(any(UserDepartment.class));
    }

    @Test
    @DisplayName("移除：有效关系被置为停用，而不是删除记录")
    void removeDisablesRelation() {
        givenOperator(PositionName.ADMIN);
        givenConfig(PositionName.ADMIN, "mng:edit:dept");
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
    @DisplayName("跨模块事实：只认有效归属")
    void userBelongsToDepartmentOnlyCountsEnabledRelations() {
        when(userDepartmentRepository.existsByUserIdAndDeptIdAndStatus(TARGET_USER_ID, DEPARTMENT_ID, RecordStatus.ENABLED))
                .thenReturn(true);

        assertThat(userDepartmentService.userBelongsToDepartment(TARGET_USER_ID, DEPARTMENT_ID)).isTrue();
        assertThat(userDepartmentService.userBelongsToDepartment(null, DEPARTMENT_ID)).isFalse();
    }
}
