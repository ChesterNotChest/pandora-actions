package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * 权限配置的一行：「职位名 — 权限实体名」。
 *
 * <p><b>权限判定的唯一来源。</b>判定查这张表，不在每个资源上挂权限位，
 * 也不散成代码里的分支 —— 加一个职位或改一条准则是改数据，不是改代码。
 * 见 {@code access-control} 的最后一条要求与 {@code design.md} D2。
 *
 * <p>{@link #permissionEntity} 以字符串形态存储（如 {@code hie:edit:task}），
 * 由 {@link PermissionEntity#parse} 解析。之所以不存三个枚举列：规格要的存储
 * 形式就是「权限实体名」这一个整体，拆成三列等于换了一种存储形式。
 */
@Entity
@Table(name = "role_permission")
public class RolePermission {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 16)
    private Position position;

    @Column(name = "permission_entity", nullable = false, length = 64)
    private String permissionEntity;

    @Column(name = "record_status", nullable = false, length = 16)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Position getPosition() {
        return position;
    }

    public void setPosition(Position position) {
        this.position = position;
    }

    public String getPermissionEntity() {
        return permissionEntity;
    }

    public void setPermissionEntity(String permissionEntity) {
        this.permissionEntity = permissionEntity;
    }

    /** 解析后的权限实体。 */
    public PermissionEntity parsed() {
        return PermissionEntity.parse(permissionEntity);
    }

    public RecordStatus getRecordStatus() {
        return recordStatus;
    }

    public void setRecordStatus(RecordStatus recordStatus) {
        this.recordStatus = recordStatus;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(LocalDateTime updatedAt) {
        this.updatedAt = updatedAt;
    }
}
