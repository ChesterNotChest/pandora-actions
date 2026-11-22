package com.pandora.server.ports;

/**
 * 用户关系生命周期的窄内部命令：离职清理与职位变化后的查看资格重算。
 *
 * <p>本端口不读取请求上下文、不做权限判定、不返回用户是否存在。调用方必须在
 * 已有写事务内、且已持有该用户生命周期行锁之后调用；权限已由用户用例完成。
 * 任何一步失败都向调用方抛出，由同一事务整体回滚。
 *
 * <p>清理语义由 {@code backend--user} 与新确认的关系生命周期规则定义：
 * <ul>
 *   <li>有效用户—部门关系置为 {@code DISABLED}，关系行保留；</li>
 *   <li>有效用户—团队关系置为 {@code DISABLED}，关系行保留，重新关联时恢复；</li>
 *   <li>有效用户—任务关系置为失效并清空个人展示顺序；</li>
 *   <li>指向该用户的 {@code department.leader_id} 与 {@code team.leader_id} 置空；</li>
 *   <li>用户、部门、团队实体保留；重复调用幂等。</li>
 * </ul>
 *
 * <p>实现属于组织数据侧，必须自行按「部门标识升序 → 团队标识升序」取组织锁；
 * 用户行锁由调用方先取得。本端口不暴露用户仓储，也不调用需要当前请求权限的
 * 成员移除服务。
 */
public interface UserDepartureRelationsPort {

    /**
     * 清理指定用户的全部组织与任务关系引用。
     *
     * @param userId 已通过离职用例授权并持有用户行锁的用户标识
     * @param actorId 实际触发本次离职清理的操作者，用于 D8 顺延版本审计
     */
    void cascadeDeparture(long userId, long actorId);

    /**
     * 用户职位或授权事实变化后，按当前权限矩阵重算其关系可见性。
     *
     * <p>必须在持有该用户生命周期行锁的写事务内调用；只失效仍有效且已无权查看的
     * 关系，不复活已失效行，也不把组织维护范围当成查看范围。
     *
     * @param userId 已持有用户行锁的用户标识
     */
    void reconcileViewRelationsAfterPositionChange(long userId);
}
