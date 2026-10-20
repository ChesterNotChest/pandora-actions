package com.pandora.server.repositories;

/**
 * 用户—部门关系的原子幂等写入接缝。
 *
 * <p>新增与「已解除归属后重新加入」必须是同一条数据库语句：先查再插在并发下会
 * 撞唯一键并冒成 500；捕获异常后在同一条已回滚的事务里查回也不可靠。MySQL 使用
 * {@code ON DUPLICATE KEY UPDATE}，SQLite 测试使用等价的 {@code ON CONFLICT}，
 * 两者都复用 {@code (user_id, dept_id)} 唯一键并保留原行。
 */
public interface UserDepartmentUpsertRepository {

    /**
     * 新增或复活一条有效归属，保持至多一行。
     *
     * @return 数据库影响行数；调用方不依赖具体值，成功即幂等
     */
    int upsertEnabled(Long userId, Integer deptId);
}
