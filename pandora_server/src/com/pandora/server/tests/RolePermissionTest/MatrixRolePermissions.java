package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;

import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import com.pandora.server.services.PermissionService;

/**
 * 权限矩阵的内存实现：照着 {@code V2__role_permissions.sql} 的种子数据抄。
 *
 * <p>测试用它验证「服务层确实按矩阵判定」，而不是验证矩阵本身 ——
 * 矩阵与种子的一致性由 {@code RolePermissionMysqlTest} 在真库上核验。
 *
 * <p>只抄本模块用到的两列资源（{@code user}、{@code airp}）：抄全部资源会让
 * 这份替身比被测代码还长，且任何一列抄错都会变成一次假通过。
 */
public final class MatrixRolePermissions implements RolePermissionRepository {

    private final Map<String, String> entities = new HashMap<>();

    public MatrixRolePermissions() {
        // 用户：查看对全部职位完全放行；增改只有管理员完全放行，其余只到自己。
        seed(Role.ADMIN, "view", "user", "mng");
        seed(Role.ADMIN, "edit", "user", "mng");
        seed(Role.FOUNDER, "view", "user", "mng");
        seed(Role.FOUNDER, "edit", "user", "slf");
        seed(Role.DEPARTMENT_HEAD, "view", "user", "mng");
        seed(Role.DEPARTMENT_HEAD, "edit", "user", "slf");
        seed(Role.TEAM_LEAD, "view", "user", "mng");
        seed(Role.TEAM_LEAD, "edit", "user", "slf");
        seed(Role.EMPLOYEE, "view", "user", "mng");
        seed(Role.EMPLOYEE, "edit", "user", "slf");

        // AI 报告：管理员完全放行，创始人放行自己或下级，其余只放行自己；
        // 增改对全部职位都是拦截 —— 报告只能由系统生成。
        seed(Role.ADMIN, "view", "airp", "mng");
        seed(Role.ADMIN, "edit", "airp", "stp");
        seed(Role.FOUNDER, "view", "airp", "hie");
        seed(Role.FOUNDER, "edit", "airp", "stp");
        seed(Role.DEPARTMENT_HEAD, "view", "airp", "slf");
        seed(Role.DEPARTMENT_HEAD, "edit", "airp", "stp");
        seed(Role.TEAM_LEAD, "view", "airp", "slf");
        seed(Role.TEAM_LEAD, "edit", "airp", "stp");
        seed(Role.EMPLOYEE, "view", "airp", "slf");
        seed(Role.EMPLOYEE, "edit", "airp", "stp");
    }

    private void seed(Role role, String operation, String resource, String criterion) {
        entities.put(key(role, operation, resource), criterion + ":" + operation + ":" + resource);
    }

    @Override
    public Optional<RolePermission> findActive(Role role, String operation, String resource) {
        String entity = entities.get(key(role, operation, resource));
        return entity == null ? Optional.empty() : Optional.of(new StubRolePermission(entity));
    }

    @Override
    public int insertIfAbsent(String role, String entity, String operation, String resource) {
        throw new UnsupportedOperationException("测试替身不提供矩阵配置写入");
    }

    private static String key(Role role, String operation, String resource) {
        return role.name() + "|" + operation + "|" + resource;
    }

    /** 只覆写读取权限实体名的方法：{@code PermissionService} 只用到它。 */
    private static final class StubRolePermission extends RolePermission {

        private final String entity;

        StubRolePermission(String entity) {
            this.entity = entity;
        }

        @Override
        public String getPermissionEntityName() {
            return entity;
        }
    }
}
