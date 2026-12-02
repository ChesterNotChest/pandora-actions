package com.pandora.server.schema;

/**
 * 权限矩阵的资源后缀。
 *
 * <p>{@code jrpc} 是停用的历史资源，不能解析为活动权限。{@code audt} 是只读的
 * 操作审计资源，只配置 {@code view}，不配置写入口。
 */
public enum PermissionResource {
    user, task, dept, team, jrnl, airp, goal, audt, cust, memb, ectr
}
