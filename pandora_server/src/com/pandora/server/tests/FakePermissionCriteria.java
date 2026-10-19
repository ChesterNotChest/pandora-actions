package com.pandora.server.tests;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionCriteria;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 权限矩阵的内存替身：按 {@code role_permission} 的权威取值登记，缺格默认拦截。
 *
 * <p>它与 {@code V2__role_permissions.sql} 的种子数据同源。矩阵本身的正确性由权限模块的
 * {@code PermissionEvaluatorTest} 与 MySQL 契约测试守卫；本替身只让任务/关系模块的测试
 * 用「这个职位拿到哪个准则」表达场景，不复制一份会漂移的生产逻辑。
 */
final class FakePermissionCriteria implements PermissionCriteria {

    private final Map<String, PermissionCriterion> cells = new LinkedHashMap<>();

    static FakePermissionCriteria authoritativeMatrix() {
        FakePermissionCriteria matrix = new FakePermissionCriteria();
        // backend--role-permission 权威矩阵的「任务」两列。
        matrix.put(Role.ADMIN, PermissionOperation.view, PermissionResource.task, PermissionCriterion.mng);
        matrix.put(Role.FOUNDER, PermissionOperation.view, PermissionResource.task, PermissionCriterion.hie);
        matrix.put(Role.DEPARTMENT_HEAD, PermissionOperation.view, PermissionResource.task, PermissionCriterion.hie);
        matrix.put(Role.TEAM_LEAD, PermissionOperation.view, PermissionResource.task, PermissionCriterion.hie);
        matrix.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task, PermissionCriterion.hie);

        matrix.put(Role.ADMIN, PermissionOperation.edit, PermissionResource.task, PermissionCriterion.mng);
        matrix.put(Role.FOUNDER, PermissionOperation.edit, PermissionResource.task, PermissionCriterion.mng);
        matrix.put(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.task, PermissionCriterion.hie);
        matrix.put(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.task, PermissionCriterion.crt);
        matrix.put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task, PermissionCriterion.crt);

        // 团队增改列：部门老总完全放行，组织边界由 UserTeamPermission 另行核验。
        matrix.put(Role.ADMIN, PermissionOperation.edit, PermissionResource.team, PermissionCriterion.mng);
        matrix.put(Role.FOUNDER, PermissionOperation.edit, PermissionResource.team, PermissionCriterion.mng);
        matrix.put(Role.DEPARTMENT_HEAD, PermissionOperation.edit, PermissionResource.team, PermissionCriterion.mng);
        matrix.put(Role.TEAM_LEAD, PermissionOperation.edit, PermissionResource.team, PermissionCriterion.crt);
        matrix.put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.team, PermissionCriterion.stp);

        // 团队查看：矩阵对五个职位都是完全放行。
        for (Role role : Role.values()) {
            matrix.put(role, PermissionOperation.view, PermissionResource.team, PermissionCriterion.mng);
        }
        return matrix;
    }

    FakePermissionCriteria put(Role role,
                               PermissionOperation operation,
                               PermissionResource resource,
                               PermissionCriterion criterion) {
        cells.put(key(role, operation, resource), criterion);
        return this;
    }

    /** 没有登记的格子一律拦截，与「缺少配置不能让任何人通过」一致。 */
    @Override
    public PermissionCriterion criterion(Role role,
                                         PermissionOperation operation,
                                         PermissionResource resource) {
        return cells.getOrDefault(key(role, operation, resource), PermissionCriterion.stp);
    }

    private static String key(Role role, PermissionOperation operation, PermissionResource resource) {
        return role.name() + ":" + operation.name() + ":" + resource.name();
    }
}
