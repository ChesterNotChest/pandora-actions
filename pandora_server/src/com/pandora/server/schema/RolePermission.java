package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/**
 * 职位—权限实体关系（表 {@code role_permission}）。
 *
 * <p><b>⚠️ 这是依赖投影，不是权限模块的实体。</b>本表属 {@code backend--role-permission}；
 * 组织三模块只需要「按职位 + 资源 + 操作解析放行准则」这一项事实，故本类只映射
 * 职位名与权限实体名两列。权限模块落地后应替换本类，见 {@code QUESTIONS.md}。
 *
 * <p>本类只读：组织模块不修改权限配置。
 */
@Entity
@Table(name = "role_permission")
public class RolePermission {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id")
    private Integer id;

    @Convert(converter = PositionName.PositionNameConverter.class)
    @Column(name = "role_name", nullable = false, columnDefinition = "ENUM('管理员','创始人','部门老总','团队长','员工')")
    private PositionName roleName;

    /** 权限实体串，形如 {@code hie:view:task}。 */
    @Column(name = "permission_entity", nullable = false, length = 64)
    private String permissionEntity;

    @Convert(converter = RecordStatus.RecordStatusConverter.class)
    @Column(name = "status", nullable = false, columnDefinition = "ENUM('ENABLED','DISABLED')")
    private RecordStatus status = RecordStatus.ENABLED;

    protected RolePermission() {
    }

    public Integer getId() {
        return id;
    }

    public PositionName getRoleName() {
        return roleName;
    }

    public String getPermissionEntity() {
        return permissionEntity;
    }

    public RecordStatus getStatus() {
        return status;
    }
}
