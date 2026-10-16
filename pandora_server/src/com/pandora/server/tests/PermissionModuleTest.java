package com.pandora.server.tests;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.services.Operator;
import com.pandora.server.services.PermissionModule;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;

import static com.pandora.server.tests.OrganizationFixtures.config;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

/**
 * 权限判定的行为。
 *
 * <p>不连数据库：权限配置由模拟的仓储给出，判定逻辑本身是真实执行的。
 */
@ExtendWith(MockitoExtension.class)
class PermissionModuleTest {

    @Mock
    private RolePermissionRepository rolePermissionRepository;

    @Mock
    private UserFacts userFacts;

    private PermissionModule permissionModule;

    @BeforeEach
    void setUp() {
        permissionModule = new PermissionModule(rolePermissionRepository, userFacts);
    }

    /**
     * 给某职位铺一组配置。
     *
     * <p>配置先由夹具造好再打桩，不写进 {@code thenReturn} 的参数里：
     * 夹具内部要创建并打桩模拟对象，嵌在外层打桩中间会被判为「未完成的打桩」。
     */
    private void givenConfigs(PositionName roleName, RolePermission... configs) {
        when(rolePermissionRepository.findByRoleNameAndStatus(roleName, RecordStatus.ENABLED))
                .thenReturn(List.of(configs));
    }

    /** 铺权威矩阵中部门与团队两行资源的配置。 */
    private void givenDeptAndTeamConfig(PositionName roleName, String deptEdit, String teamEdit) {
        List<RolePermission> configs = OrganizationFixtures.deptAndTeamConfig(roleName, deptEdit, teamEdit);
        when(rolePermissionRepository.findByRoleNameAndStatus(roleName, RecordStatus.ENABLED))
                .thenReturn(configs);
    }

    @Test
    @DisplayName("完全放行：任何资源与操作都放行")
    void mngAllows() {
        givenDeptAndTeamConfig(PositionName.ADMIN, "mng:edit:dept", "mng:edit:team");
        Operator admin = OrganizationFixtures.operator(1, PositionName.ADMIN);

        assertThat(permissionModule.allows(admin, PermissionResource.DEPT, PermissionOperation.EDIT, null)).isTrue();
        assertThat(permissionModule.allows(admin, PermissionResource.TEAM, PermissionOperation.EDIT, 99)).isTrue();
    }

    @Test
    @DisplayName("拦截：员工维护部门关系被拒")
    void stpDenies() {
        givenDeptAndTeamConfig(PositionName.STAFF, "stp:edit:dept", "stp:edit:team");
        Operator staff = OrganizationFixtures.operator(7, PositionName.STAFF);

        assertThat(permissionModule.allows(staff, PermissionResource.DEPT, PermissionOperation.EDIT, 3)).isFalse();
    }

    @Test
    @DisplayName("仅资源关联人：部门老总只在其负责的部门放行")
    void crtRequiresResourceOwner() {
        givenDeptAndTeamConfig(PositionName.DEPARTMENT_HEAD, "crt:edit:dept", "mng:edit:team");
        Operator head = OrganizationFixtures.operator(10, PositionName.DEPARTMENT_HEAD);

        assertThat(permissionModule.allows(head, PermissionResource.DEPT, PermissionOperation.EDIT, 10)).isTrue();
        assertThat(permissionModule.allows(head, PermissionResource.DEPT, PermissionOperation.EDIT, 11)).isFalse();
        // 没有负责人时，负责人准则无从成立，不得当成放行
        assertThat(permissionModule.allows(head, PermissionResource.DEPT, PermissionOperation.EDIT, null)).isFalse();
    }

    @Test
    @DisplayName("创建部门：老总的负责人准则在无对象时不放行")
    void crtDoesNotAllowCreatingWithNullOwner() {
        givenDeptAndTeamConfig(PositionName.DEPARTMENT_HEAD, "crt:edit:dept", "mng:edit:team");
        Operator head = OrganizationFixtures.operator(10, PositionName.DEPARTMENT_HEAD);

        assertThat(permissionModule.allows(head, PermissionResource.DEPT, PermissionOperation.EDIT, null)).isFalse();
    }

    @Test
    @DisplayName("上级准则：下级放行，同级不放行")
    void hieAllowsSubordinate() {
        givenConfigs(PositionName.DEPARTMENT_HEAD, config(PositionName.DEPARTMENT_HEAD, "hie:edit:task"));
        when(userFacts.operatorOf(20)).thenReturn(Optional.of(OrganizationFixtures.operator(20, PositionName.STAFF)));
        when(userFacts.operatorOf(30)).thenReturn(Optional.of(OrganizationFixtures.operator(30, PositionName.DEPARTMENT_HEAD)));
        Operator head = OrganizationFixtures.operator(10, PositionName.DEPARTMENT_HEAD);

        assertThat(permissionModule.allows(head, PermissionResource.TASK, PermissionOperation.EDIT, 20)).isTrue();
        assertThat(permissionModule.allows(head, PermissionResource.TASK, PermissionOperation.EDIT, 30)).isFalse();
    }

    @Test
    @DisplayName("自己相关：只对本人放行")
    void slfAllowsSelfOnly() {
        givenConfigs(PositionName.STAFF, config(PositionName.STAFF, "slf:edit:jrnl"));
        Operator staff = OrganizationFixtures.operator(7, PositionName.STAFF);

        assertThat(permissionModule.allows(staff, PermissionResource.JRNL, PermissionOperation.EDIT, 7)).isTrue();
        assertThat(permissionModule.allows(staff, PermissionResource.JRNL, PermissionOperation.EDIT, 8)).isFalse();
    }

    @Test
    @DisplayName("配置缺失：报服务内部错误，而不是默认放行或静默拦截")
    void missingConfigurationFailsLoudly() {
        givenConfigs(PositionName.STAFF);
        Operator staff = OrganizationFixtures.operator(7, PositionName.STAFF);

        assertThatThrownBy(() -> permissionModule.allows(staff, PermissionResource.DEPT, PermissionOperation.VIEW, null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.INTERNAL_ERROR);
    }

    @Test
    @DisplayName("同一职位、资源与操作出现两个准则：报配置错误，不按顺序取第一个")
    void conflictingConfigurationIsRejected() {
        givenConfigs(PositionName.STAFF,
                config(PositionName.STAFF, "mng:edit:dept"),
                config(PositionName.STAFF, "stp:edit:dept"));
        Operator staff = OrganizationFixtures.operator(7, PositionName.STAFF);

        assertThatThrownBy(() -> permissionModule.allows(staff, PermissionResource.DEPT, PermissionOperation.EDIT, null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).code())
                .isEqualTo(ErrorCode.INTERNAL_ERROR);
    }

    @Test
    @DisplayName("形态不可解析的配置行被跳过，不参与判定")
    void malformedConfigurationIsSkipped() {
        givenConfigs(PositionName.STAFF,
                config(PositionName.STAFF, "dept"),
                config(PositionName.STAFF, "stp:edit:dept"));
        Operator staff = OrganizationFixtures.operator(7, PositionName.STAFF);

        assertThat(permissionModule.allows(staff, PermissionResource.DEPT, PermissionOperation.EDIT, null)).isFalse();
    }
}
