package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionService;

/**
 * 权限矩阵的读取接缝：给定职位、操作类别与资源，返回权威矩阵中的放行准则。
 *
 * <p>权威矩阵只存一处 —— {@code role_permission} 表，由权限模块的
 * {@code PermissionService} 读取；V2 种子行不可变，当前任务格由前向迁移更新。
 * 任务、任务—用户与用户—团队模块只依赖本接口，<b>不再各自抄一份矩阵表</b>：
 * 抄写的表会在矩阵调整时与权威来源漂移，而漂移只有在越权被放行或误拒时才被发现。
 *
 * <p>本接口只回答「准则是什么」，不回答「放行谁」。当前任务读取/维护分别使用
 * {@code hie}/{@code slf} 与任务当前负责人；资源本身的关联人只有资源所属模块知道，
 * 故准则的解释留在调用方。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md 的「权限配置以职位与权限实体
 * 的对应关系存储」与「权限矩阵决定放行结果」。
 */
public interface PermissionCriteria {

    /**
     * 读取一个矩阵格。
     *
     * <p>没有配置时必须返回 {@code stp}（拦截），而不是抛出异常或默认放行 ——
     * 缺少配置的格子不能让任何人通过。
     */
    PermissionCriterion criterion(Role role, PermissionOperation operation, PermissionResource resource);
}
