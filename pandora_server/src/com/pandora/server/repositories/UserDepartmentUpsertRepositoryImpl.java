package com.pandora.server.repositories;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.hibernate.engine.spi.SessionFactoryImplementor;
import org.springframework.transaction.annotation.Transactional;

/**
 * 用数据库原生 upsert 实现用户—部门关系的并发幂等新增。
 *
 * <p>生产 MySQL 走 {@code ON DUPLICATE KEY UPDATE}；测试 SQLite 走等价的
 * {@code ON CONFLICT ... DO UPDATE}。两条语句都由数据库唯一键保证「至多一行」，
 * 且 DISABLED 历史行会被恢复为 ENABLED，而不是新插一行。这里没有进程内锁，
 * 也没有「捕获唯一键异常后在同一回滚事务查回」的路径。
 */
public class UserDepartmentUpsertRepositoryImpl implements UserDepartmentUpsertRepository {

    private static final String MYSQL_UPSERT = """
            insert into user_department (user_id, dept_id, status, updated_at)
            values (?, ?, 'ENABLED', now(3))
            on duplicate key update status = 'ENABLED', updated_at = now(3)
            """;

    private static final String SQLITE_UPSERT = """
            insert into user_department (user_id, dept_id, status, updated_at)
            values (?, ?, 'ENABLED', strftime('%Y-%m-%d %H:%M:%f', 'now'))
            on conflict(user_id, dept_id) do update
            set status = 'ENABLED', updated_at = strftime('%Y-%m-%d %H:%M:%f', 'now')
            """;

    @PersistenceContext
    private EntityManager entityManager;

    @Override
    @Transactional
    public int upsertEnabled(Long userId, Integer deptId) {
        String sql = sqlFor(isSqlite());
        return entityManager.createNativeQuery(sql)
                .setParameter(1, userId)
                .setParameter(2, deptId)
                .executeUpdate();
    }

    /** 包级可见，便于测试两条方言语句都保留唯一键 upsert 语义。 */
    static String sqlFor(boolean sqlite) {
        return sqlite ? SQLITE_UPSERT : MYSQL_UPSERT;
    }

    private boolean isSqlite() {
        SessionFactoryImplementor factory = entityManager.getEntityManagerFactory()
                .unwrap(SessionFactoryImplementor.class);
        return factory.getJdbcServices().getDialect().getClass().getSimpleName().contains("SQLite");
    }
}
