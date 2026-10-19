package com.pandora.server.repositories;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.hibernate.engine.spi.SessionFactoryImplementor;
import org.springframework.transaction.annotation.Transactional;

/**
 * 用户—团队关系的原生 upsert 实现。
 *
 * <p>生产 MySQL 走 {@code ON DUPLICATE KEY UPDATE}；测试 SQLite 走等价的
 * {@code ON CONFLICT ... DO UPDATE}。两条语句都复用 {@code (user_id, team_id)}
 * 唯一键：并发重复新增都成功且至多一行，历史 {@code disabled=true} 行原地恢复，
 * 不会新插第二行。成员移除的物理删除语义不在此改变。
 */
public class UserTeamUpsertRepositoryImpl implements UserTeamUpsertRepository {

    private static final String MYSQL_UPSERT = """
            insert into user_team (user_id, team_id, disabled)
            values (?, ?, false)
            on duplicate key update disabled = false
            """;

    private static final String SQLITE_UPSERT = """
            insert into user_team (user_id, team_id, disabled)
            values (?, ?, 0)
            on conflict(user_id, team_id) do update set disabled = 0
            """;

    @PersistenceContext
    private EntityManager entityManager;

    @Override
    @Transactional
    public int upsert(Long userId, Integer teamId) {
        String sql = sqlFor(isSqlite());
        return entityManager.createNativeQuery(sql)
                .setParameter(1, userId)
                .setParameter(2, teamId)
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
