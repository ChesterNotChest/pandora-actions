package com.pandora.server.repositories;
import com.pandora.server.schema.*;
import org.springframework.data.repository.Repository;
import org.springframework.data.jpa.repository.Query;
import java.util.List;
import java.util.Optional;
public interface NotificationRepository extends Repository<Notification,Long> {
    Notification save(Notification notification);
    Optional<Notification> findById(Long id);
    boolean existsById(Long id);
    Optional<Notification> findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(String type,long target,long revision,NotificationEventType event);
    /**
     * 本人未删除收件关系全集（可选未读过滤与事件类型筛选），按发生时间、标识倒序。
     *
     * <p>这是统一资格谓词的成员资格基数：返回本人关系有界全集，由
     * {@code NotificationDeliveryRules} 在内存派生当前收件资格后统一筛选、计数与分页，
     * 保证 total、last 与列表同源。不在此查询中复制组织权限规则。
     */
    @Query("""
        select n, u.readAt from Notification n, NotificationUser u
        where u.notificationId=n.id and u.userId=:user and u.deletedAt is null
          and (:unreadOnly=false or u.readAt is null)
          and n.eventType in :types
        order by n.occurredAt desc, n.id desc
        """)
    List<Object[]> inboxRowsForUser(long user, boolean unreadOnly, java.util.Collection<NotificationEventType> types);
    /** 当前仍开放的请求类事件，供修正补齐扫描；数量以开放请求为上界。 */
    @Query("select n from Notification n where n.resolutionState=com.pandora.server.schema.NotificationResolution.OPEN "
            +"and n.eventType in :types")
    List<Notification> findOpenByEventTypes(java.util.Collection<NotificationEventType> types);
    /** 某目标的全部历史事件，供修正补齐按目标圈定。 */
    @Query("select n from Notification n where n.targetType=:type and n.targetId=:target "
            +"order by n.occurredAt desc, n.id desc")
    List<Notification> findByTarget(String type, long target);
}
