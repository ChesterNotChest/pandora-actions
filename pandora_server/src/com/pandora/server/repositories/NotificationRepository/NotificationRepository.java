package com.pandora.server.repositories.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;

import com.pandora.server.repositories.TaskRepository.TaskRepository;


import com.pandora.server.schema.*;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;

public interface NotificationRepository extends Repository<Notification, Long>, NotificationInboxQueries {

    /**
     * 本人收件箱数据库过滤谓词：成员关系、未读、事件类型、目标当前查看权、
     * 事件候选与待处理状态全部同源。任务查看复用 {@link TaskRepository#VISIBILITY_FILTER}
     * 与启用部门谓词；审核候选只由 B 当前唯一审核人解析后传入，SQL 不复制审核树。
     */
    String INBOX_WHERE = """
            FROM Notification n, NotificationUser u
            WHERE u.notificationId = n.id AND u.userId = :user AND u.deletedAt IS NULL
              AND (:unreadOnly = false OR u.readAt IS NULL)
              AND n.eventType IN :types
              AND (
                (n.targetType = 'TASK' AND EXISTS (
                  SELECT t.id FROM Task t
                  WHERE t.id = n.targetId
                    AND (n.commentId IS NULL OR EXISTS (
                      SELECT cTaskEvent.id FROM Comment cTaskEvent
                      WHERE cTaskEvent.id = n.commentId AND cTaskEvent.targetId = n.targetId
                        AND cTaskEvent.targetType = com.pandora.server.schema.TargetType.TASK
                        AND cTaskEvent.legacyDisabled = false))
                    AND EXISTS (SELECT d.id FROM Department d
                                WHERE d.deptId = t.departmentId
                                  AND d.status = com.pandora.server.schema.RecordStatus.ENABLED)
                    """ + TaskRepository.VISIBILITY_FILTER + """
                    AND (
                      (:includeRequests = true AND n.eventType IN :requestTypes
                       AND :hasReviewTasks = true AND n.targetId IN :reviewTaskIds
                       AND (n.eventType <> com.pandora.server.schema.NotificationEventType.TASK_HANDOVER_REQUESTED
                            OR (n.resolutionState = com.pandora.server.schema.NotificationResolution.OPEN
                                AND EXISTS (SELECT h.id FROM TaskHandoverRequest h WHERE h.id = n.handoverRequestId
                                    AND h.taskId = t.id AND h.applicantId = t.responsibleUserId
                                    AND h.status = com.pandora.server.schema.TaskHandoverRequest.Status.PENDING))))
                      OR (:includeResults = true AND n.eventType IN :resultTypes
                          AND (t.responsibleUserId = :user OR EXISTS (
                            SELECT tuResult.id FROM TaskUser tuResult
                            WHERE tuResult.taskId = t.id AND tuResult.userId = :user
                              AND tuResult.disabled = false)))
                      OR (:includeTaskComments = true AND n.eventType IN :taskCommentTypes
                          AND n.actorId <> :user
                          AND (t.responsibleUserId = :user OR EXISTS (
                            SELECT tuComment.id FROM TaskUser tuComment
                            WHERE tuComment.taskId = t.id AND tuComment.userId = :user
                              AND tuComment.disabled = false) OR EXISTS (
                            SELECT cTask.id FROM Comment cTask
                            WHERE cTask.targetType = com.pandora.server.schema.TargetType.TASK
                              AND cTask.targetId = t.id AND cTask.creatorId = :user
                              AND cTask.legacyDisabled = false)))
                      OR (:includeUpdates = true AND n.eventType IN :updateTypes)
                    )
                ))
                OR (n.targetType = 'JOURNAL' AND :includeJournalComments = true
                    AND n.eventType IN :journalCommentTypes AND n.actorId <> :user
                    AND (n.commentId IS NULL OR EXISTS (
                      SELECT cJournalEvent.id FROM Comment cJournalEvent
                      WHERE cJournalEvent.id = n.commentId AND cJournalEvent.targetId = n.targetId
                        AND cJournalEvent.targetType = com.pandora.server.schema.TargetType.JOURNAL
                        AND cJournalEvent.legacyDisabled = false))
                    AND EXISTS (
                      SELECT j.id FROM Journal j
                      WHERE j.id = n.targetId AND j.disabled = false
                        AND (:journalAll = true OR j.creatorId = :user
                             OR j.creatorId IN :journalVisible)
                        AND (j.creatorId = :user OR EXISTS (
                          SELECT cJournal.id FROM Comment cJournal
                          WHERE cJournal.targetType = com.pandora.server.schema.TargetType.JOURNAL
                            AND cJournal.targetId = j.id AND cJournal.creatorId = :user
                            AND cJournal.legacyDisabled = false))))
                OR (n.targetType = 'CUSTOMER_LIAISON' AND EXISTS (
                  SELECT l.id FROM Liaison l
                  WHERE l.id = n.targetId
                    AND (:viewAllCustomers = true OR EXISTS (
                      SELECT cu.id FROM CustomerUser cu
                      WHERE cu.customerId = l.customerId AND cu.userId = :user
                        AND (cu.revokeAt IS NULL OR cu.revokeAt > :now)))
                    AND ((n.eventType = com.pandora.server.schema.NotificationEventType.CUSTOMER_LIAISON_REQUESTED
                          AND :custEditMng = true)
                      OR (n.eventType IN (com.pandora.server.schema.NotificationEventType.CUSTOMER_LIAISON_APPROVED,
                                          com.pandora.server.schema.NotificationEventType.CUSTOMER_LIAISON_REJECTED)
                          AND l.authorUserId = :user))
                ))
              )
              AND (:pending = false
                   OR (n.targetType = 'TASK'
                       AND n.resolutionState = com.pandora.server.schema.NotificationResolution.OPEN
                       AND n.eventType IN :requestTypes
                       AND EXISTS (
                         SELECT t2.id FROM Task t2
                         WHERE t2.id = n.targetId
                           AND ((t2.activeRequestNotificationId = n.id AND ((n.eventType = com.pandora.server.schema.NotificationEventType.TASK_REVIEW_REQUESTED
                                 AND t2.status = com.pandora.server.schema.TaskStatus.PENDING_REVIEW)
                             OR (n.eventType = com.pandora.server.schema.NotificationEventType.TASK_CLOSE_REQUESTED
                                 AND t2.status = com.pandora.server.schema.TaskStatus.TO_BE_CLOSED)))
                             OR (n.eventType = com.pandora.server.schema.NotificationEventType.TASK_HANDOVER_REQUESTED
                                 AND EXISTS (SELECT h2.id FROM TaskHandoverRequest h2 WHERE h2.id = n.handoverRequestId
                                     AND h2.taskId = t2.id AND h2.applicantId = t2.responsibleUserId
                                     AND h2.status = com.pandora.server.schema.TaskHandoverRequest.Status.PENDING)))))
                   OR (n.targetType = 'CUSTOMER_LIAISON'
                       AND n.eventType = com.pandora.server.schema.NotificationEventType.CUSTOMER_LIAISON_REQUESTED
                       AND n.resolutionState = com.pandora.server.schema.NotificationResolution.OPEN
                       AND EXISTS (SELECT l2.id FROM Liaison l2
                                   WHERE l2.id = n.targetId
                                     AND l2.status = com.pandora.server.schema.LiaisonStatus.PENDING)))
            """;

    String INBOX_SELECT = "SELECT n, u.readAt " + INBOX_WHERE
            + " ORDER BY n.occurredAt DESC, n.id DESC";

    String INBOX_COUNT = "SELECT COUNT(n) " + INBOX_WHERE;

    /** 收件箱查询输入；本文件即通知表的唯一仓储文件，不另建无表查询仓储。 */
    record InboxQuery(long user, boolean unreadOnly, boolean pending,
                      Collection<NotificationEventType> types,
                      boolean includeRequests, boolean includeResults,
                      boolean includeTaskComments, boolean includeUpdates,
                      boolean includeJournalComments,
                      Collection<NotificationEventType> requestTypes,
                      Collection<NotificationEventType> resultTypes,
                      Collection<NotificationEventType> taskCommentTypes,
                      Collection<NotificationEventType> updateTypes,
                      Collection<NotificationEventType> journalCommentTypes,
                      boolean hasReviewTasks, Collection<Long> reviewTaskIds,
                      boolean journalAll, Collection<Long> journalVisible,
                      boolean viewAll, boolean viewDepartment, boolean viewTeam,
                      boolean viewOwnerOnly, boolean viewSelfAny,
                      Integer viewDepartmentId, Collection<Long> teamMemberIds,
                      boolean viewAllCustomers, boolean custEditMng, java.time.Instant now,
                      long actorId) {
        public InboxQuery {
            types = List.copyOf(types);
            requestTypes = List.copyOf(requestTypes);
            resultTypes = List.copyOf(resultTypes);
            taskCommentTypes = List.copyOf(taskCommentTypes);
            updateTypes = List.copyOf(updateTypes);
            journalCommentTypes = List.copyOf(journalCommentTypes);
            reviewTaskIds = List.copyOf(reviewTaskIds);
            journalVisible = List.copyOf(journalVisible);
            teamMemberIds = List.copyOf(teamMemberIds);
        }
    }

    Notification save(Notification notification);

    Optional<Notification> findById(Long id);

    boolean existsById(Long id);

    @Query("select n from Notification n where n.id in :ids")
    List<Notification> findAllByIdInChunk(@Param("ids") Collection<Long> ids);

    default List<Notification> findAllByIdIn(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        List<Long> ordered = new java.util.ArrayList<>(new java.util.LinkedHashSet<>(ids));
        List<Notification> result = new java.util.ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            result.addAll(findAllByIdInChunk(
                    ordered.subList(start, Math.min(start + 500, ordered.size()))));
        }
        return result;
    }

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
    Optional<Notification> findByHandoverRequestId(Long handoverRequestId);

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

/** 同一通知仓储的查询片段；权限谓词保持由数据库在计数和分页前应用。 */
interface NotificationInboxQueries {
    long countInbox(NotificationRepository.InboxQuery query);
    List<Object[]> pageInbox(NotificationRepository.InboxQuery query, Pageable pageable);
}

/**
 * 直接交给 Hibernate 编译既有 HQL，避免 Spring Data 再次解析深层谓词的指数级开销。
 * 启动时仍编译两条查询，语法或映射错误会阻止启动；没有改成延迟校验。
 */
class NotificationInboxQueriesImpl implements NotificationInboxQueries,
        org.springframework.beans.factory.SmartInitializingSingleton {
    private final jakarta.persistence.EntityManager em;

    NotificationInboxQueriesImpl(jakarta.persistence.EntityManager em) {
        this.em = em;
    }

    @Override
    public void afterSingletonsInstantiated() {
        em.createQuery(NotificationRepository.INBOX_COUNT, Long.class);
        em.createQuery(NotificationRepository.INBOX_SELECT, Object[].class);
    }

    @Override
    public long countInbox(NotificationRepository.InboxQuery q) {
        return bind(em.createQuery(NotificationRepository.INBOX_COUNT, Long.class), q)
                .getSingleResult();
    }

    @Override
    public List<Object[]> pageInbox(NotificationRepository.InboxQuery q, Pageable pageable) {
        return bind(em.createQuery(NotificationRepository.INBOX_SELECT, Object[].class), q)
                .setFirstResult(Math.toIntExact(pageable.getOffset()))
                .setMaxResults(pageable.getPageSize()).getResultList();
    }

    private <T> jakarta.persistence.TypedQuery<T> bind(
            jakarta.persistence.TypedQuery<T> query, NotificationRepository.InboxQuery q) {
        return query.setParameter("user", q.user())
                .setParameter("unreadOnly", q.unreadOnly()).setParameter("pending", q.pending())
                .setParameter("types", q.types())
                .setParameter("includeRequests", q.includeRequests())
                .setParameter("includeResults", q.includeResults())
                .setParameter("includeTaskComments", q.includeTaskComments())
                .setParameter("includeUpdates", q.includeUpdates())
                .setParameter("includeJournalComments", q.includeJournalComments())
                .setParameter("requestTypes", q.requestTypes())
                .setParameter("resultTypes", q.resultTypes())
                .setParameter("taskCommentTypes", q.taskCommentTypes())
                .setParameter("updateTypes", q.updateTypes())
                .setParameter("journalCommentTypes", q.journalCommentTypes())
                .setParameter("hasReviewTasks", q.hasReviewTasks())
                .setParameter("reviewTaskIds", q.reviewTaskIds())
                .setParameter("journalAll", q.journalAll())
                .setParameter("journalVisible", q.journalVisible())
                .setParameter("viewAll", q.viewAll())
                .setParameter("viewDepartment", q.viewDepartment())
                .setParameter("viewTeam", q.viewTeam())
                .setParameter("viewOwnerOnly", q.viewOwnerOnly())
                .setParameter("viewSelfAny", q.viewSelfAny())
                .setParameter("viewDepartmentId", q.viewDepartmentId())
                .setParameter("teamMemberIds", q.teamMemberIds())
                .setParameter("viewAllCustomers", q.viewAllCustomers())
                .setParameter("custEditMng", q.custEditMng())
                .setParameter("now", q.now())
                .setParameter("actorId", q.actorId());
    }
}
