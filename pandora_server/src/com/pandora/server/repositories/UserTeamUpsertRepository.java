package com.pandora.server.repositories;

/**
 * 用户—团队关系的原子幂等写入接缝。
 *
 * <p>新增与「移除后重新加入」必须是同一条数据库语句，由
 * {@code (user_id, team_id)} 唯一键保证至多一行。MySQL 使用
 * {@code ON DUPLICATE KEY UPDATE}，SQLite 测试使用等价的
 * {@code ON CONFLICT}；两者都不依赖进程内锁，也不会把唯一键异常冒成 500。
 *
 * <p>本接缝只恢复历史失效行或写入新的有效行，不改变成员移除的物理删除语义。
 */
public interface UserTeamUpsertRepository {

    /**
     * 新增或恢复一条有效成员关系，保持至多一行。
     *
     * @return 数据库影响行数；调用方不依赖具体值，成功即幂等
     */
    int upsert(Long userId, Integer teamId);
}
