package com.pandora.server.tests;

import com.pandora.server.adapters.UserFactsAdapter;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.schema.User;

/**
 * 组装一个「真权限服务 + 内存矩阵」的组合。
 *
 * <p>服务层只依赖 {@link PermissionService}，所以测试不去 mock 它，而是给它
 * 一份与种子数据同形的矩阵：判定的代码路径与生产一致，替换掉的只有存储。
 *
 * <p>身份端口在这里一律拒绝：服务层的入口是已经解析好的 {@link UserFact}，
 * 测试不需要经过认证，也不该让它悄悄通过。
 */
final class TestPermissions {

    private TestPermissions() {
        // 静态工厂容器。
    }

    static PermissionService forUsers(UserRepository users) {
        return new PermissionService(new MatrixRolePermissions(),
                authorization -> {
                    throw new BusinessException("UNAUTHENTICATED", 401, "测试环境未接认证");
                },
                new UserFactsAdapter(users));
    }

    /** 把用户表里的一行转成权限判定使用的身份事实。 */
    static UserFact fact(User user) {
        return new UserFact(user.getId(), user.getPosition().role());
    }
}
