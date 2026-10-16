package com.pandora.server.repositories;

import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.Position;

import java.util.List;
import java.util.Optional;

/**
 * 权限矩阵的数据访问。
 *
 * <p>判定层每次求值都从这里取准则，因此矩阵只有一处来源 ——
 * 改配置不改代码。停用的一格（{@link AccountStatus#DISABLED}）
 * 等于「没有配置」，判定结果是不放行。
 */
public interface RolePermissionRepository extends LogicalRepository<RolePermission, Long> {

    /** 取某职位的全部启用配置。启动自检与判定加载都用它。 */
    List<RolePermission> findByRoleNameAndStatus(Position roleName, AccountStatus status);

    /** 取全部启用配置。 */
    List<RolePermission> findByStatus(AccountStatus status);

    /**
     * 取某一格：某职位、某权限实体串对应的配置。
     *
     * @param roleName         职位名
     * @param permissionEntity 三段式权限实体串
     */
    Optional<RolePermission> findByRoleNameAndPermissionEntity(Position roleName, String permissionEntity);
}
