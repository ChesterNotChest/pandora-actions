package com.pandora.server.repositories.shared;

import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Repository;

/**
 * 持久化上下文操作：只包裹既有 {@link EntityManager} 语义，不开启事务。
 *
 * <p>调用方仍负责事务边界与 flush → clear → repair 的顺序；本类只提供
 * refreshIfManaged / flush / clear 三个已有操作，供组织人事与通知共用。
 */
@Repository
public class PersistenceContextRepository {

    private final EntityManager em;

    public PersistenceContextRepository(EntityManager em) {
        this.em = em;
    }

    /** 仅在实体仍被当前上下文管理时刷新，否则跳过。 */
    public void refreshIfManaged(Object value) {
        if (em.contains(value)) {
            em.refresh(value);
        }
    }

    public void flush() {
        em.flush();
    }

    public void clear() {
        em.clear();
    }

    /** 锁住用户后读取其当前未完成、未归档的责任。 */
    public boolean hasOpenResponsibilities(long userId) {
        return !em.createQuery("SELECT t.id FROM Task t WHERE t.responsibleUserId = :userId "
                + "AND t.status <> com.pandora.server.schema.TaskStatus.CLOSED "
                + "AND EXISTS (SELECT d FROM Department d WHERE d.deptId = t.departmentId "
                + "AND d.status = com.pandora.server.schema.RecordStatus.ENABLED)", Long.class)
                .setParameter("userId", userId).setMaxResults(1).getResultList().isEmpty();
    }

    /** 人事修正可能顺延的任务部门，须在组织门闩内、用户行锁前读取。 */
    public java.util.List<Integer> openResponsibilityDepartments(java.util.Set<Long> userIds) {
        if (userIds.isEmpty()) return java.util.List.of();
        return em.createQuery("SELECT DISTINCT t.departmentId FROM Task t WHERE t.responsibleUserId IN :ids "
                + "AND t.status <> com.pandora.server.schema.TaskStatus.CLOSED "
                + "AND EXISTS (SELECT d FROM Department d WHERE d.deptId = t.departmentId "
                + "AND d.status = com.pandora.server.schema.RecordStatus.ENABLED)", Integer.class)
                .setParameter("ids", userIds).getResultList();
    }
}
