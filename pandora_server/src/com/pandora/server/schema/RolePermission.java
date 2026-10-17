package com.pandora.server.schema;

import jakarta.persistence.*;

/** 单条职位—权限实体配置；历史停用资源仍可原样保存。 */
@Entity
@Table(name = "role_permission", uniqueConstraints = @UniqueConstraint(
        columnNames = {"role_name", "operation_name", "resource_name"}))
public class RolePermission {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Enumerated(EnumType.STRING)
    @Column(name = "role_name", nullable = false, length = 32)
    private Role role;

    @Column(name = "permission_entity_name", nullable = false, length = 64)
    private String permissionEntityName;

    @Column(name = "operation_name", nullable = false, length = 8)
    private String operationName;

    @Column(name = "resource_name", nullable = false, length = 16)
    private String resourceName;

    @Column(nullable = false)
    private boolean disabled;

    protected RolePermission() { }

    public Long getId() { return id; }
    public Role getRole() { return role; }
    public String getPermissionEntityName() { return permissionEntityName; }
    public boolean isDisabled() { return disabled; }
}
