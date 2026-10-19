package com.pandora.server.ports;

/**
 * 离职时清理组织引用的窄内部命令。
 *
 * <p>本端口只回答问题「把这个用户从全部组织引用中摘出去」，不读取请求上下文、
 * 不做权限判定、不返回用户是否存在。调用方必须在已有写事务内、且已持有该用户
 * 生命周期行锁之后调用；权限已由用户离职用例完成。任何一步失败都向调用方抛出，
 * 由同一事务整体回滚。
 *
 * <p>清理语义由 {@code backend--user} 定义：
 * <ul>
 *   <li>有效用户—部门关系置为 {@code DISABLED}，关系行保留；</li>
 *   <li>有效用户—团队关系按既有成员移除语义物理删除，历史失效行不动；</li>
 *   <li>指向该用户的 {@code department.leader_id} 与 {@code team.leader_id} 置空；</li>
 *   <li>用户、部门、团队实体保留；重复调用幂等，并再次清理遗留引用。</li>
 * </ul>
 *
 * <p>实现属于组织数据侧，必须自行按「部门标识升序 → 团队标识升序」取组织锁；
 * 用户行锁由调用方先取得。本端口不暴露用户仓储，也不调用需要当前请求权限的
 * 成员移除服务。
 */
public interface UserDepartureRelationsPort {

    /**
     * 清理指定用户的全部组织引用。
     *
     * @param userId 已通过离职用例授权并持有用户行锁的用户标识
     */
    void cascadeDeparture(long userId);
}
