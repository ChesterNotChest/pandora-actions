package com.pandora.server.schema;

import java.util.Set;

/**
 * 一次权限判定所面对的「资源侧事实」。
 *
 * <p>放行准则问的是「这个用户与这个资源是什么关系」，故判定需要资源侧提供三样
 * 东西。它们与 {@link PermissionEntity.PermissionPrefix} 的五种准则一一对应：
 *
 * <table border="1">
 *   <caption>准则与所需事实</caption>
 *   <tr><th>准则</th><th>用到的事实</th></tr>
 *   <tr><td>{@code mng} / {@code stp}</td><td>都不用，与资源无关</td></tr>
 *   <tr><td>{@code hie}</td><td>创建者 与 关联人</td></tr>
 *   <tr><td>{@code slf}</td><td>所有者 与 关联人</td></tr>
 *   <tr><td>{@code crt}</td><td>创建者</td></tr>
 * </table>
 *
 * @param creatorId      资源的创建者。对任务即 {@code creator_id}；对部门取该部门
 *                       的负责人（理由见仓库根 QUESTIONS.md 的 Q-46）
 * @param relatedUserIds 经「任务—用户关系」关联到该资源的用户
 * @param ownerId        资源的归属人。对日志、日志条、AI 报告即其所属用户；
 *                       对任务与组织实体为 {@code null}
 */
public record AccessTarget(Long creatorId, Set<Long> relatedUserIds, Long ownerId) {

    /** 无归属人的资源（任务、部门、团队）。 */
    public static AccessTarget of(Long creatorId, Set<Long> relatedUserIds) {
        return new AccessTarget(creatorId, relatedUserIds, null);
    }

    /** 属于某个用户的资源（日志、日志条、AI 报告）。 */
    public static AccessTarget ownedBy(Long ownerId) {
        return new AccessTarget(null, Set.of(), ownerId);
    }

    /** 只是被创建出来的资源（无关联人的任务）。 */
    public static AccessTarget createdBy(Long creatorId) {
        return new AccessTarget(creatorId, Set.of(), null);
    }

    public boolean relatedContains(Long userId) {
        return relatedUserIds != null && relatedUserIds.contains(userId);
    }
}
