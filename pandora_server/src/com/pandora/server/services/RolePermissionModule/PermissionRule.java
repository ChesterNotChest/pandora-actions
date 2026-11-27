package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;

import java.util.Objects;

/** 服务内部的解析结果，不接受客户端提供资源归属事实。 */
public record PermissionRule(PermissionCriterion criterion, PermissionOperation operation,
                             PermissionResource resource) {
    public PermissionRule {
        Objects.requireNonNull(criterion);
        Objects.requireNonNull(operation);
        Objects.requireNonNull(resource);
    }

    public static PermissionRule parse(String name) {
        if (name == null) {
            throw new IllegalArgumentException("权限实体必须由准则、操作、资源组成");
        }
        String[] segments = name.split(":", -1);
        if (segments.length != 3) {
            throw new IllegalArgumentException("权限实体必须由准则、操作、资源组成");
        }
        try {
            return new PermissionRule(PermissionCriterion.valueOf(segments[0]),
                    PermissionOperation.valueOf(segments[1]),
                    PermissionResource.valueOf(segments[2]));
        } catch (IllegalArgumentException ex) {
            throw new IllegalArgumentException("权限实体取值无效");
        }
    }

    public String entityName() {
        return criterion.name() + ":" + operation.name() + ":" + resource.name();
    }
}
