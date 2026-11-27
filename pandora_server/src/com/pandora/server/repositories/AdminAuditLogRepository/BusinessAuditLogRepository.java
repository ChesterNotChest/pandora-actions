package com.pandora.server.repositories.AdminAuditLogRepository;

import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;

/**
 * 只追加的系统日志表访问。
 *
 * <p>没有更新、删除、恢复或清空方法。查询、计数与取页使用同一谓词，保证分页稳定；
 * 最近 52 周统计用一条按业务日聚合的原生 SQL，总量由分日结果在服务层求和。
 */
@Repository
public class BusinessAuditLogRepository {

    private static final String FILTER = " from BusinessAuditLog a"
            + " where a.occurredAt >= :from and a.occurredAt < :to"
            + " and (:keyword = ''"
            + " or locate(lower(:keyword), lower(a.actorName)) > 0)"
            + " and (:hasAction = false or a.action = :action)"
            + " and (:hasTargetType = false or a.targetType = :targetType)"
            + " and (:hasSuccess = false or a.success = :success)";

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
                      AuditAction action, AuditTargetType targetType, Boolean success) {
        return em.createQuery("select count(a)" + FILTER, Long.class)
                .setParameter("from", from)
                .setParameter("to", to)
                .setParameter("keyword", keyword == null ? "" : keyword)
                .setParameter("hasAction", action != null)
                .setParameter("action", action == null ? AuditAction.PROFILE_UPDATE : action)
                .setParameter("hasTargetType", targetType != null)
                .setParameter("targetType", targetType == null ? AuditTargetType.USER : targetType)
                .setParameter("hasSuccess", success != null)
                .setParameter("success", success == null ? Boolean.TRUE : success)
                .getSingleResult();
    }

    public List<BusinessAuditLog> page(Instant from, Instant to, String keyword,
                                       AuditAction action, AuditTargetType targetType,
                                       Boolean success, int offset, int size) {
        return em.createQuery("select a" + FILTER
                        + " order by a.occurredAt desc, a.id desc", BusinessAuditLog.class)
                .setParameter("from", from)
                .setParameter("to", to)
                .setParameter("keyword", keyword == null ? "" : keyword)
                .setParameter("hasAction", action != null)
                .setParameter("action", action == null ? AuditAction.PROFILE_UPDATE : action)
                .setParameter("hasTargetType", targetType != null)
                .setParameter("targetType", targetType == null ? AuditTargetType.USER : targetType)
                .setParameter("hasSuccess", success != null)
                .setParameter("success", success == null ? Boolean.TRUE : success)
                .setFirstResult(offset)
                .setMaxResults(size)
                .getResultList();
    }

    /**
     * 按业务日聚合成功/失败数。
     *
     * <p>UTC 的 {@code occurred_at} 先按业务时区固定偏移转成业务日期再分组；
     * 时间窗口由调用方用半开区间给出。返回行依次为业务日期、成功数、失败数。
     */
    @SuppressWarnings("unchecked")
    public List<Object[]> countDailyByBusinessDate(Instant from, Instant to, String offset) {
        return em.createNativeQuery("""
                        select date(convert_tz(occurred_at, '+00:00', :offset)) as business_date,
                               sum(case when success = 1 then 1 else 0 end) as succeeded,
                               sum(case when success = 0 then 1 else 0 end) as failed
                          from business_audit_log
                         where occurred_at >= :from and occurred_at < :to
                         group by date(convert_tz(occurred_at, '+00:00', :offset))
                         order by business_date
                        """)
                .setParameter("offset", offset)
                .setParameter("from", Timestamp.from(from))
                .setParameter("to", Timestamp.from(to))
                .getResultList();
    }
}
