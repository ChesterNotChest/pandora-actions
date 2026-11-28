package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;

import java.util.Optional;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 组装一个「真权限服务 + 内存矩阵」的组合。
 *
 * <p>服务层只依赖 {@link PermissionService}，所以测试不去 mock 它，而是给它
 * 一份与种子数据同形的矩阵：判定的代码路径与生产一致，替换掉的只有存储。
 *
 * <p>身份端口在这里一律拒绝：服务层的入口是已经解析好的 {@link UserFact}，
 * 测试不需要经过认证，也不该让它悄悄通过。
 */
public final class TestPermissions {

    private TestPermissions() {
        // 静态工厂容器。
    }

    public static PermissionService forUsers(UserRepository users) {
        return forUsers(users, null);
    }

    /** 显式注入真实组织树，供 hie 判定走生产 ancestor/self 原语。 */
    public static PermissionService forUsers(UserRepository users, OrganizationHierarchy hierarchy) {
        return new PermissionService(new MatrixRolePermissions(),
                authorization -> {
                    throw new BusinessException("UNAUTHENTICATED", 401, "测试环境未接认证");
                },
                new UserFactsAdapter(users, null, hierarchy));
    }

    /**
     * 一个所有资源都落到 {@code stp} 的权限服务：用于验证拒绝发生在读取之前。
     *
     * <p>矩阵为空时 {@link PermissionService} 的默认准则就是拦截，不另造一套判定。
     */
    public static PermissionService denyingUsers(UserRepository users) {
        RolePermissionRepository emptyMatrix = new RolePermissionRepository() {
            @Override
            public Optional<RolePermission> findActive(Role role, String operation, String resource) {
                return Optional.empty();
            }

            @Override
            public int insertIfAbsent(String role, String entity, String operation, String resource) {
                return 0;
            }
        };
        return new PermissionService(emptyMatrix,
                authorization -> {
                    throw new BusinessException("UNAUTHENTICATED", 401, "测试环境未接认证");
                },
                new UserFactsAdapter(users));
    }

    /** 把用户表里的一行转成权限判定使用的身份事实。 */
    public static UserFact fact(User user) {
        return new UserFact(user.getId(), user.getPosition().role());
    }
}
