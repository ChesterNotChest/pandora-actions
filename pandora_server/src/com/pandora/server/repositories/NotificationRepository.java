package com.pandora.server.repositories;

import com.pandora.server.schema.*;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

public interface NotificationRepository extends Repository<Notification, Long> {

    Notification save(Notification notification);

    Optional<Notification> findById(Long id);

    boolean existsById(Long id);

    Optional<Notification> findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
            String type, long target, long revision, NotificationEventType event);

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
    List<Object[]> inboxRowsForUser(long user, boolean unreadOnly,
                                    java.util.Collection<NotificationEventType> types);

    /**
     * 本人仍有未删除收件关系的请求类任务标识。分页页前据此用 B 的当前唯一审核人
     * 解析器重算候选；范围受本人关系约束，不扫描全库任务，也不在 SQL 复制审核树。
     */
    @Query("""
        select distinct n.targetId from Notification n, NotificationUser u
        where u.notificationId=n.id and u.userId=:user and u.deletedAt is null
          and n.targetType='TASK' and n.eventType in :types
        """)
    List<Long> requestTargetIdsForUser(long user,
                                       java.util.Collection<NotificationEventType> types);

    /** 当前仍开放的请求类事件，供修正补齐扫描；数量以开放请求为上界。 */
    @Query("select n from Notification n where n.resolutionState=com.pandora.server.schema.NotificationResolution.OPEN "
            + "and n.eventType in :types")
    List<Notification> findOpenByEventTypes(java.util.Collection<NotificationEventType> types);

    /** 某目标的全部历史事件，供修正补齐按目标圈定。 */
    @Query("select n from Notification n where n.targetType=:type and n.targetId=:target "
            + "order by n.occurredAt desc, n.id desc")
    List<Notification> findByTarget(String type, long target);

    /**
     * 保留的集合查询：任务所属部门必须仍启用，供既有集合读取路径使用。
     */
    @Query("""
        select n from Notification n
        where n.eventType in :types
        and exists (select u.id from NotificationUser u where u.notificationId=n.id
                    and u.userId=:user and u.deletedAt is null and (:unreadOnly=false or u.readAt is null))
        and (:pending=false or (n.targetType='TASK' and n.resolutionState=OPEN and exists
            (select t.id from Task t where t.id=n.targetId
             and exists (select d.id from Department d where d.deptId=t.departmentId
                         and d.status=com.pandora.server.schema.RecordStatus.ENABLED)
             and t.activeRequestNotificationId=n.id and t.creatorId in :reviewCreators
             and ((n.eventType=TASK_REVIEW_REQUESTED and t.status=PENDING_REVIEW)
                  or (n.eventType=TASK_CLOSE_REQUESTED and t.status=TO_BE_CLOSED))
             and (:viewAll=true or t.creatorId in :viewCreators or exists
                  (select a.id from TaskUser a where a.taskId=t.id and a.disabled=false
                   and a.userId in :viewAssociates)))))
        order by n.occurredAt desc,n.id desc
        """)
    Page<Notification> filteredInbox(long user, boolean unreadOnly, boolean pending,
            java.util.Collection<NotificationEventType> types, java.util.Collection<Long> reviewCreators,
            boolean viewAll, java.util.Collection<Long> viewCreators,
            java.util.Collection<Long> viewAssociates, Pageable page);

    /**
     * 待处理审核收件箱：taskIds 已由当前唯一审核人只读解析得出，查询只负责
     * 收件关系、事件类型、未读与当前开放请求的一致性。不在 SQL 中复制审核树。
     */
    @Query("""
        select n from Notification n
        where n.eventType in :types
        and exists (select u.id from NotificationUser u where u.notificationId=n.id
                    and u.userId=:user and u.deletedAt is null and (:unreadOnly=false or u.readAt is null))
        and n.targetType='TASK' and n.resolutionState=OPEN
        and n.eventType in (com.pandora.server.schema.NotificationEventType.TASK_REVIEW_REQUESTED,
                            com.pandora.server.schema.NotificationEventType.TASK_CLOSE_REQUESTED)
        and n.targetId in :taskIds
        and exists (select t.id from Task t where t.id=n.targetId
                    and t.activeRequestNotificationId=n.id
                    and ((n.eventType=com.pandora.server.schema.NotificationEventType.TASK_REVIEW_REQUESTED
                          and t.status=com.pandora.server.schema.TaskStatus.PENDING_REVIEW)
                         or (n.eventType=com.pandora.server.schema.NotificationEventType.TASK_CLOSE_REQUESTED
                          and t.status=com.pandora.server.schema.TaskStatus.TO_BE_CLOSED)))
        order by n.occurredAt desc,n.id desc
        """)
    Page<Notification> filteredInboxForReviewTaskIds(long user, boolean unreadOnly,
            java.util.Collection<NotificationEventType> types,
            java.util.Collection<Long> taskIds, Pageable page);
}
