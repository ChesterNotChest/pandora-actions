package com.pandora.server.services;

import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;

/**
 * 权限判定。
 *
 * <p><b>⚠️ 归属 {@code backend--role-permission}。</b>组织三模块只需要「按职位、资源与操作
 * 判定放行」这一项能力，故作成窄接口。权限模块落地后替换实现，调用方不动。
 *
 * <p>判定输入是调用模块提供的**资源事实**：部门与团队提供负责人标识（{@code crt} 的判据），
 * 不需要为此新增创建者字段。
 */
public interface PermissionGate {

    /**
     * 无权限的对外文案。
     *
     * <p>统一且不含目标对象的存在性、名称、数量或归属 —— 逐对象的差异会成为枚举无权对象的通道。
     */
    String FORBIDDEN_MESSAGE = "无权执行该操作";

    /**
     * 是否放行。
     *
     * @param operator        操作者身份与职位
     * @param resource        作用资源
     * @param operation       操作类别
     * @param resourceOwnerId 资源本身的关联人标识：部门与团队传负责人，任务传创建者；
     *                        无关联人时传 {@code null}
     * @return 放行返回 {@code true}
     */
    boolean allows(Operator operator, PermissionResource resource, PermissionOperation operation, Integer resourceOwnerId);

    /**
     * 不放行即拒绝。
     *
     * @throws com.pandora.server.requests.BusinessException 不放行时，code 为 {@code FORBIDDEN}
     */
    default void require(Operator operator, PermissionResource resource, PermissionOperation operation, Integer resourceOwnerId) {
        if (!allows(operator, resource, operation, resourceOwnerId)) {
            throw new com.pandora.server.requests.BusinessException(
                    com.pandora.server.requests.ErrorCode.FORBIDDEN, FORBIDDEN_MESSAGE);
        }
    }
}
