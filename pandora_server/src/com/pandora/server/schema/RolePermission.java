package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.LocalDateTime;

/**
 * 一条「职位名 — 权限实体名」的对应关系。权限矩阵的存储形态，每行一格。
 *
 * <p>对应 {@code role_permission} 表。矩阵不另建表，也不写死在代码里：
 * 判定层每次都从这张表取准则，因此改权限矩阵不需要改代码。
 *
 * <p>唯一键 {@code (role_name, permission_entity)} 保证同一「职位 ×
 * 资源 × 操作」只有一个准则；同一格出现第二个准则属于冲突配置。
 */
@Entity
@Table(name = "role_permission")
public class RolePermission {

    /** 自增主键。 */
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id")
    private Long id;

    /** 职位名。与 {@code app_user.position_name} 逻辑关联，不建物理外键。 */
    @Column(name = "role_name", nullable = false)
    private Position roleName;

    /** 权限实体串，形如 {@code hie:view:task}。解析见 {@link PermissionEntity}。 */
    @Column(name = "permission_entity", nullable = false, length = 64)
    private String permissionEntity;

    /** 逻辑删除标记。停用的一格等于「没有配置」。 */
    @Column(name = "status", nullable = false)
    private AccountStatus status = AccountStatus.ENABLED;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    protected RolePermission() {
        // JPA 需要无参构造。
    }

    /**
     * 建立一条权限配置。
     *
     * @param roleName         职位名
     * @param permissionEntity 三段式权限实体串
     * @throws IllegalArgumentException 串不合法
     */
    public RolePermission(Position roleName, String permissionEntity) {
        this.roleName = roleName;
        this.permissionEntity = PermissionEntity.parse(permissionEntity).value();
        this.status = AccountStatus.ENABLED;
    }

    public Long getId() {
        return id;
    }

    public Position getRoleName() {
        return roleName;
    }

    public String getPermissionEntity() {
        return permissionEntity;
    }

    /** 解析成三段式值对象。 */
    public PermissionEntity parsed() {
        return PermissionEntity.parse(permissionEntity);
    }

    public AccountStatus getStatus() {
        return status;
    }

    public void setStatus(AccountStatus status) {
        this.status = status;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }
}
