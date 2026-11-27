package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import org.springframework.stereotype.Component;
import com.pandora.server.services.PermissionService;

/**
 * {@link PermissionCriteria} 的生产实现：转发到权限模块的 {@link PermissionService}。
 *
 * <p>这层只有一个方法，存在的理由是让任务与关系模块依赖「读矩阵」这件事，而不是依赖
 * 权限模块的服务类本身 —— 矩阵读取在测试里可以用一个很小的桩替代，不必构造仓储与端口。
 *
 * <p>矩阵的行来自 {@code role_permission} 表，权限实体名形如 {@code hie:view:task}。
 * 本类不改写、不缓存、不补默认值：没有配置的格子由 {@code PermissionService} 返回
 * {@code stp}，与规格的「缺少配置即拦截」一致。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md。
 */
@Component
public class ServicePermissionCriteria implements PermissionCriteria {

    private final PermissionService permissions;

    public ServicePermissionCriteria(PermissionService permissions) {
        this.permissions = permissions;
    }

    @Override
    public PermissionCriterion criterion(Role role,
                                         PermissionOperation operation,
                                         PermissionResource resource) {
        return permissions.criterion(role, operation, resource);
    }
}
