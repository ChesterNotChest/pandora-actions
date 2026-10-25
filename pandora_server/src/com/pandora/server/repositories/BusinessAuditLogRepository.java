package com.pandora.server.repositories;

import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;

/**
 * 只追加的系统日志表访问。
 *
 * <p>没有更新、删除、恢复或清空方法。查询与计数使用同一谓词，保证分页稳定。
 */
@Repository
public class BusinessAuditLogRepository {

    private static final String FILTER = " from BusinessAuditLog a"
            + " where a.occurredAt >= :from and a.occurredAt < :to"
            + " and (:keyword = ''"
            + " or locate(lower(:keyword), lower(a.actorName)) > 0)"
            + " and (:hasAction = false or a.action = :action)"
            + " and (:hasTargetType = false or a.targetType = :targetType)";

    private final EntityManager em;

    public BusinessAuditLogRepository(EntityManager em) {
        this.em = em;
    }

    /** 追加一行并立即 flush，使追加失败在同一业务事务内可见。 */
    public BusinessAuditLog save(BusinessAuditLog log) {
        em.persist(log);
        em.flush();
        return log;
    }

    public long count(Instant from, Instant to, String keyword,
                      AuditAction action, AuditTargetType targetType) {
        return query("select count(a)", Long.class, from, to, keyword, action, targetType)
                .getSingleResult();
    }

    public List<AuditLogItem> page(Instant from, Instant to, String keyword,
                                   AuditAction action, AuditTargetType targetType,
                                   int offset, int size) {
        return query("select new com.pandora.server.requests.AuditLogItem("
                        + "a.occurredAt, a.actorUserId, a.actorName, a.actorPosition,"
                        + " a.action, a.targetType, a.targetId, a.relatedType, a.relatedId)",
                AuditLogItem.class, from, to, keyword, action, targetType)
                .setFirstResult(offset)
                .setMaxResults(size)
                .getResultList();
    }

    private <T> jakarta.persistence.TypedQuery<T> query(String select, Class<T> type,
                                                        Instant from, Instant to, String keyword,
                                                        AuditAction action, AuditTargetType targetType) {
        return em.createQuery(select + FILTER
                        + (select.startsWith("select count") ? "" : " order by a.occurredAt desc, a.id desc"),
                type)
                .setParameter("from", from)
                .setParameter("to", to)
                .setParameter("keyword", keyword == null ? "" : keyword)
                .setParameter("hasAction", action != null)
                .setParameter("action", action == null ? AuditAction.PROFILE_UPDATE : action)
                .setParameter("hasTargetType", targetType != null)
                .setParameter("targetType", targetType == null ? AuditTargetType.USER : targetType);
    }
}
