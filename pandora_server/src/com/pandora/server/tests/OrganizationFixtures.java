package com.pandora.server.tests;

import com.pandora.server.schema.Department;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.Operator;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;

import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * 测试夹具。
 *
 * <p>实体没有 id 的 setter（id 由数据库生成），测试里用反射补上；权限配置行是只读投影、
 * 没有构造入口，测试里用模拟对象表达 —— 两者都只为造出测试所需的事实，不为了测试去改生产代码。
 */
final class OrganizationFixtures {

    private OrganizationFixtures() {
    }

    static Department department(int deptId, String deptName, Integer leaderId) {
        Department department = new Department(deptName, leaderId);
        ReflectionTestUtils.setField(department, "deptId", deptId);
        return department;
    }

    static Team team(int teamId, String teamName, int deptId, Integer leaderId) {
        Team team = new Team(teamName, deptId, leaderId);
        ReflectionTestUtils.setField(team, "teamId", teamId);
        return team;
    }

    static UserDepartment relation(int id, int userId, int deptId, RecordStatus status) {
        UserDepartment relation = new UserDepartment(userId, deptId);
        ReflectionTestUtils.setField(relation, "id", id);
        relation.setStatus(status);
        return relation;
    }

    static Operator operator(int userId, PositionName positionName) {
        return new Operator(userId, positionName);
    }

    /**
     * 造一条权限配置投影。
     *
     * <p>只驱动判定真正会读的那一个取值：多存一个没人读的取值，在严格模式下会被判为
     * 「多余的打桩」，而这正是它想拦下的东西。
     */
    static RolePermission config(PositionName roleName, String permissionEntity) {
        RolePermission config = mock(RolePermission.class);
        when(config.getPermissionEntity()).thenReturn(permissionEntity);
        return config;
    }

    /**
     * 取权威矩阵中部门与团队两行资源的配置。
     *
     * <p>两张资源的查看准则对所有职位都是完全放行，故只有增改准则需要按职位给出。
     */
    static List<RolePermission> deptAndTeamConfig(PositionName roleName, String deptEdit, String teamEdit) {
        return List.of(
                config(roleName, "mng:view:dept"),
                config(roleName, deptEdit),
                config(roleName, "mng:view:team"),
                config(roleName, teamEdit));
    }
}
