package com.pandora.server.services;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 读取前的按当前用户关系重算门。
 *
 * <p>权限矩阵没有公开写接口；部署方直接维护授权表后，应用没有同步的关系失效入口。
 * 为避免“只在响应里过滤”，相关读取在进入只读查询前先以<b>独立写事务</b>重算当前
 * 用户的关系可见性：真正失去查看资格的关系被置失效、任务顺序被清空，下一次读取
 * 看到的已是数据库事实。
 *
 * <p>只重算当前用户，不做全表扫描；每个用户在自己的下一次访问时完成自己的关系清理。
 * 这里不把组织维护范围当查看范围，也不复活已失效关系。
 */
@Service
public class RelationReadGate {

    private final RelationLifecycleService relationLifecycle;

    public RelationReadGate(RelationLifecycleService relationLifecycle) {
        this.relationLifecycle = relationLifecycle;
    }

    /**
     * 在读取事务之前重算当前用户的关系可见性。
     *
     * <p>本方法必须运行在可写事务中；{@link RelationLifecycleService} 的
     * {@code MANDATORY} 传播会拒绝只读事务里的假写。
     */
    @Transactional
    public void reconcileBeforeRead(long userId) {
        relationLifecycle.reconcileUserViewRelations(userId);
    }
}
