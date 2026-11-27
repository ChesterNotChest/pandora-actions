package com.pandora.server.repositories.RolePermissionRepository;

import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Optional;

/** 不继承物理删除能力。 */
public interface RolePermissionRepository extends Repository<RolePermission, Long> {
    @Query("select p from RolePermission p where p.role = :role and p.operationName = :operation "
            + "and p.resourceName = :resource and p.disabled = false")
    Optional<RolePermission> findActive(@Param("role") Role role,
            @Param("operation") String operation, @Param("resource") String resource);

    /** 同键重试不修改既有配置；后续核验准则，冲突由服务返回 409。 */
    @Modifying
    @Query(value = "insert into role_permission "
            + "(role_name, permission_entity_name, operation_name, resource_name, disabled) "
            + "values (:role, :entity, :operation, :resource, false) "
            + "on duplicate key update id = id", nativeQuery = true)
    int insertIfAbsent(@Param("role") String role, @Param("entity") String entity,
            @Param("operation") String operation, @Param("resource") String resource);
}
