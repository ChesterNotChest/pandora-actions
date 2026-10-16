package com.pandora.server.tests;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RolePermission;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/**
 * 权限矩阵仓储的内存实现。
 *
 * <p>测服务层时用它装一张指定的矩阵；测矩阵本身时用生产的那 70 行。
 */
class InMemoryRolePermissionRepository implements RolePermissionRepository {

    private final List<RolePermission> rules = new ArrayList<>();

    /** 追加一条配置。 */
    void add(Position role, String permissionEntity) {
        rules.add(new RolePermission(role, permissionEntity));
    }

    /** 追加一条同类配置并停用，用来验证停用的一格等于「没有配置」。 */
    void addDisabled(Position role, String permissionEntity) {
        RolePermission rule = new RolePermission(role, permissionEntity);
        rule.setStatus(AccountStatus.DISABLED);
        rules.add(rule);
    }

    @Override
    public List<RolePermission> findByRoleNameAndStatus(Position roleName, AccountStatus status) {
        return rules.stream()
                .filter(rule -> rule.getRoleName() == roleName && rule.getStatus() == status)
                .toList();
    }

    @Override
    public List<RolePermission> findByStatus(AccountStatus status) {
        return rules.stream().filter(rule -> rule.getStatus() == status).toList();
    }

    @Override
    public Optional<RolePermission> findByRoleNameAndPermissionEntity(Position roleName,
                                                                     String permissionEntity) {
        return rules.stream()
                .filter(rule -> rule.getRoleName() == roleName
                        && rule.getPermissionEntity().equals(permissionEntity))
                .findFirst();
    }

    @Override
    public <S extends RolePermission> S save(S entity) {
        rules.add(entity);
        return entity;
    }

    @Override
    public Optional<RolePermission> findById(Long id) {
        return Optional.empty();
    }

    @Override
    public boolean existsById(Long id) {
        return false;
    }

    @Override
    public List<RolePermission> findAll() {
        return List.copyOf(rules);
    }

    @Override
    public long count() {
        return rules.size();
    }
}
