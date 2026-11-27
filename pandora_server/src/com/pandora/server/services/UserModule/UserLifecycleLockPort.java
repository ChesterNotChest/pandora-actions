package com.pandora.server.services.UserModule;

/**
 * 用户生命周期写入的窄行锁接缝。
 *
 * <p>只锁用户行，不返回是否存在、不返回实体、不暴露用户仓储。调用方必须在已有
 * 写事务内调用；不存在用户时按空锁处理（影响 0 行），随后由调用方自己完成授权
 * 与存在性判断，不能据本方法推断账号存在性。
 *
 * <p>组织新增/任命在需要与用户离职、职位变更串行化时，也必须先调用本 port，再
 * 按“用户行 → 部门行 → 团队行”的顺序获取组织锁；本 port 不提供组织锁。
 */
public interface UserLifecycleLockPort {

    /**
     * 锁住指定用户的生命周期行。
     *
     * @param id 用户标识
     */
    void lock(long id);
}
