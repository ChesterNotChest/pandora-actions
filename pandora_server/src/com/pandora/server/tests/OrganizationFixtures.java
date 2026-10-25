package com.pandora.server.tests;

import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.test.util.ReflectionTestUtils;

import java.lang.reflect.Constructor;

/**
 * 测试夹具。
 *
 * <p>实体没有 id 的 setter（id 由数据库生成），测试里用反射补上；权限配置行由受保护的
 * 无参构造创建，同样用反射补齐字段 —— 两者都只为造出测试所需的事实，不为了测试去改生产代码。
 */
final class OrganizationFixtures {

    private OrganizationFixtures() {
    }

    static Department department(int deptId, String deptName, Long leaderId) {
        Department department = new Department(deptName, leaderId);
        ReflectionTestUtils.setField(department, "deptId", deptId);
        return department;
    }

    /** 模拟 JPA save 回填自增主键；审计记录目标 id 需要保存后的实体带 id。 */
    static Department savedDepartment(Department department, int deptId) {
        ReflectionTestUtils.setField(department, "deptId", deptId);
        return department;
    }

    static Team team(int teamId, String teamName, int deptId, Long leaderId) {
        Team team = new Team(teamName, deptId, leaderId);
        ReflectionTestUtils.setField(team, "teamId", teamId);
        return team;
    }

    /** 模拟 JPA save 回填自增主键；审计记录目标 id 需要保存后的实体带 id。 */
    static Team savedTeam(Team team, int teamId) {
        ReflectionTestUtils.setField(team, "teamId", teamId);
        return team;
    }

    static UserDepartment relation(int id, long userId, int deptId, RecordStatus status) {
        UserDepartment relation = new UserDepartment(userId, deptId);
        ReflectionTestUtils.setField(relation, "id", id);
        relation.setStatus(status);
        return relation;
    }

    static UserFact userFact(long userId, Role role) {
        return new UserFact(userId, role);
    }

    /**
     * 造一条权限配置行。
     *
     * <p>只填判定真正会读的字段：权限实体名按「准则:操作:资源」拆开后写入三列，
     * 与权威矩阵行的形态一致。
     */
    static RolePermission config(Role role, String permissionEntity) {
        String[] segments = permissionEntity.split(":");
        if (segments.length != 3) {
            throw new IllegalArgumentException("权限实体必须是三段式：" + permissionEntity);
        }
        try {
            Constructor<RolePermission> constructor = RolePermission.class.getDeclaredConstructor();
            constructor.setAccessible(true);
            RolePermission config = constructor.newInstance();
            ReflectionTestUtils.setField(config, "role", role);
            ReflectionTestUtils.setField(config, "permissionEntityName", permissionEntity);
            ReflectionTestUtils.setField(config, "operationName", segments[1]);
            ReflectionTestUtils.setField(config, "resourceName", segments[2]);
            return config;
        } catch (ReflectiveOperationException ex) {
            throw new IllegalStateException("无法构造权限配置行", ex);
        }
    }
}
