package com.pandora.server.repositories.DailyItemRepository;

import com.pandora.server.repositories.*;

import com.pandora.server.schema.DailyItem;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

/**
 * 每日事项数据访问。
 *
 * <p>集合读取始终按 owner 收窄；按标识写入先锁读有效的归属事实，再由 Service 比较 owner，
 * 因此存在性判定不会被 owner 条件掩盖，也不会把他人内容返回给客户端。
 * 本仓储不提供任何物理删除方法。
 */
@Repository
public class DailyItemRepository {

    private final EntityManager em;

    public DailyItemRepository(EntityManager em) {
        this.em = em;
    }

    /** 只用于新建；已有行由事务脏检查更新。 */
    public DailyItem save(DailyItem item) {
        em.persist(item);
        em.flush();
        return item;
    }

    public void flush() {
        em.flush();
    }

    /** 按 id 锁定仍有效的归属事实；不存在或已逻辑删除时为空。 */
    public Optional<Ownership> lockActiveOwnership(long id) {
        List<Object[]> rows = em.createQuery(
                        "select d.ownerId, d.disabled from DailyItem d "
                                + "where d.id=:id and d.disabled=false",
                        Object[].class)
                .setParameter("id", id)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultList();
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        Object[] row = rows.get(0);
        return Optional.of(new Ownership(((Number) row[0]).longValue()));
    }

    /** 在 owner 已匹配后锁定并读取待修改/删除的有效行。 */
    public Optional<DailyItem> lockActiveByIdAndOwner(long id, long ownerId) {
        return em.createQuery(
                        "select d from DailyItem d "
                                + "where d.id=:id and d.ownerId=:ownerId and d.disabled=false",
                        DailyItem.class)
                .setParameter("id", id)
                .setParameter("ownerId", ownerId)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultStream()
                .findFirst();
    }

    /** 时间范围完整集合：左闭右开，按开始时刻和 id 稳定升序。 */
    public List<DailyItem> findActiveByOwnerAndRange(long ownerId, Instant from, Instant to) {
        return em.createQuery(
                        "select d from DailyItem d "
                                + "where d.ownerId=:ownerId and d.disabled=false "
                                + "and d.endTime>=:from and d.startTime<:to "
                                + "order by d.startTime,d.id",
                        DailyItem.class)
                .setParameter("ownerId", ownerId)
                .setParameter("from", from)
                .setParameter("to", to)
                .getResultList();
    }

    /** 最小归属事实；不把内容暴露给调用方。 */
    public record Ownership(long ownerId) {
    }
}
