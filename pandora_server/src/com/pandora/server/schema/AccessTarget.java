package com.pandora.server.schema;

/**
 * 被判定资源的「事实」：判定需要知道的关于这个资源的一切。
 *
 * <p>权限判定收的是「职位、资源、操作、资源事实」四元组。前三个由调用方
 * 直接给出，第四个就是本记录 —— <b>调用模块把自己知道的事实填进来，
 * 判定层不反查任何资源</b>，因此权限判定不认识任务、日志、报告各自的表。
 *
 * <p>三项事实的含义：
 * <ul>
 *   <li>{@code ownerId} / {@code ownerPosition}：资源的归属人及其职位。
 *       用户资源填被操作的那个用户；任务与日志填创建者；报告填持有者；
 *       部门与团队填负责人。</li>
 *   <li>{@code creatorId}：任务的创建者。只有判定 {@code crt:edit:task}
 *       时才需要，其余场景可留空。</li>
 * </ul>
 *
 * <p><b>空值一律按「事实不足」处理，判定结果为不放行</b> —— 事实缺失时
 * 保守拦截，不猜、不兜底。
 *
 * @param ownerId       归属人标识
 * @param ownerPosition 归属人职位
 * @param creatorId     创建者标识
 */
public record AccessTarget(Long ownerId, Position ownerPosition, Long creatorId) {

    /**
     * 以「归属人」表达的事实：用户资源、报告、日志、部门、团队用它。
     *
     * @param ownerId       归属人标识
     * @param ownerPosition 归属人职位
     */
    public static AccessTarget ownedBy(Long ownerId, Position ownerPosition) {
        return new AccessTarget(ownerId, ownerPosition, null);
    }

    /**
     * 以「创建者」表达的事实：任务用它，创建者同时也是归属人。
     *
     * @param creatorId       创建者标识
     * @param creatorPosition 创建者职位
     */
    public static AccessTarget createdBy(Long creatorId, Position creatorPosition) {
        return new AccessTarget(creatorId, creatorPosition, creatorId);
    }

    /**
     * 以「负责人」表达的事实：部门与团队用它，负责人即归属人，
     * 同时参与 {@code crt} 判定。
     *
     * @param leaderId       负责人标识
     * @param leaderPosition 负责人职位
     */
    public static AccessTarget ledBy(Long leaderId, Position leaderPosition) {
        return new AccessTarget(leaderId, leaderPosition, leaderId);
    }
}
