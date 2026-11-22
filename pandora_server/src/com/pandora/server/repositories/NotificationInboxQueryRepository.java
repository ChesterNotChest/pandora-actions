package com.pandora.server.repositories;

import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.services.TaskPermission.TaskViewScope;
import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;

/**
 * 通知收件箱的数据库分页查询。
 *
 * <p>本查询把“本人未删除关系、事件类型、权限与事件候选、待处理状态”全部放进
 * 同一条 JPQL，{@code count} 与取页共用完全相同的 {@code WHERE}，由数据库完成
 * 过滤、排序、计数和分页。任务查看谓词直接拼 {@link TaskRepository#VISIBILITY_FILTER}
 * 与 {@link TaskRepository#ACTIVE_DEPARTMENT}，组织范围参数来自
 * {@link com.pandora.server.services.TaskPermission} 的权威事实；审核候选任务由
 * B 的当前唯一审核人解析器在服务层给出，SQL 不复制组织树或审核树。
 */
@Repository
public class NotificationInboxQueryRepository {

    private static final String WHERE = """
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
                       AND :hasReviewTasks = true AND n.targetId IN :reviewTaskIds)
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
              )
              AND (:pending = false OR (n.targetType = 'TASK'
                   AND n.resolutionState = com.pandora.server.schema.NotificationResolution.OPEN
                   AND n.eventType IN :requestTypes
                   AND EXISTS (
                     SELECT t2.id FROM Task t2
                     WHERE t2.id = n.targetId AND t2.activeRequestNotificationId = n.id
                       AND ((n.eventType = com.pandora.server.schema.NotificationEventType.TASK_REVIEW_REQUESTED
                             AND t2.status = com.pandora.server.schema.TaskStatus.PENDING_REVIEW)
                         OR (n.eventType = com.pandora.server.schema.NotificationEventType.TASK_CLOSE_REQUESTED
                             AND t2.status = com.pandora.server.schema.TaskStatus.TO_BE_CLOSED)))))
            """;

    private static final String SELECT = "SELECT n, u.readAt " + WHERE
            + " ORDER BY n.occurredAt DESC, n.id DESC";

    private static final String COUNT = "SELECT COUNT(n) " + WHERE;

    private final EntityManager em;

    public NotificationInboxQueryRepository(EntityManager em) {
        this.em = em;
    }

    /** 与分页取数完全相同的过滤谓词。 */
    public record InboxQuery(long user, boolean unreadOnly, boolean pending,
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
                             TaskViewScope taskView, boolean journalAll,
                             Collection<Long> journalVisible) {
        public InboxQuery {
            types = List.copyOf(types);
            requestTypes = List.copyOf(requestTypes);
            resultTypes = List.copyOf(resultTypes);
            taskCommentTypes = List.copyOf(taskCommentTypes);
            updateTypes = List.copyOf(updateTypes);
            journalCommentTypes = List.copyOf(journalCommentTypes);
            reviewTaskIds = List.copyOf(reviewTaskIds);
            journalVisible = List.copyOf(journalVisible);
        }
    }

    public long count(InboxQuery query) {
        return em.createQuery(COUNT, Long.class)
                .setParameter("user", query.user())
                .setParameter("unreadOnly", query.unreadOnly())
                .setParameter("pending", query.pending())
                .setParameter("types", query.types())
                .setParameter("includeRequests", query.includeRequests())
                .setParameter("includeResults", query.includeResults())
                .setParameter("includeTaskComments", query.includeTaskComments())
                .setParameter("includeUpdates", query.includeUpdates())
                .setParameter("includeJournalComments", query.includeJournalComments())
                .setParameter("requestTypes", query.requestTypes())
                .setParameter("resultTypes", query.resultTypes())
                .setParameter("taskCommentTypes", query.taskCommentTypes())
                .setParameter("updateTypes", query.updateTypes())
                .setParameter("journalCommentTypes", query.journalCommentTypes())
                .setParameter("hasReviewTasks", query.hasReviewTasks())
                .setParameter("reviewTaskIds", query.hasReviewTasks()
                        ? query.reviewTaskIds() : List.of(-1L))
                .setParameter("journalAll", query.journalAll())
                .setParameter("journalVisible", query.journalVisible().isEmpty()
                        ? List.of(-1L) : query.journalVisible())
                .setParameter("viewAll", query.taskView().kind() == TaskViewScope.Kind.ALL)
                .setParameter("viewDepartment", query.taskView().kind() == TaskViewScope.Kind.DEPARTMENT)
                .setParameter("viewTeam", query.taskView().kind() == TaskViewScope.Kind.TEAM)
                .setParameter("viewOwnerOnly", query.taskView().kind() == TaskViewScope.Kind.OWNER)
                .setParameter("viewSelfAny", query.taskView().kind() == TaskViewScope.Kind.SELF_ANY)
                .setParameter("viewDepartmentId", query.taskView().departmentId() == null
                        ? -1 : query.taskView().departmentId())
                .setParameter("teamMemberIds", query.taskView().teamMemberIds().isEmpty()
                        ? List.of(-1L) : query.taskView().teamMemberIds())
                .setParameter("actorId", query.user())
                .getSingleResult();
    }

    /** 数据库分页；调用方先取 total，超出范围时不再发起取页。 */
    public List<Object[]> page(InboxQuery query, int offset, int size) {
        return em.createQuery(SELECT, Object[].class)
                .setParameter("user", query.user())
                .setParameter("unreadOnly", query.unreadOnly())
                .setParameter("pending", query.pending())
                .setParameter("types", query.types())
                .setParameter("includeRequests", query.includeRequests())
                .setParameter("includeResults", query.includeResults())
                .setParameter("includeTaskComments", query.includeTaskComments())
                .setParameter("includeUpdates", query.includeUpdates())
                .setParameter("includeJournalComments", query.includeJournalComments())
                .setParameter("requestTypes", query.requestTypes())
                .setParameter("resultTypes", query.resultTypes())
                .setParameter("taskCommentTypes", query.taskCommentTypes())
                .setParameter("updateTypes", query.updateTypes())
                .setParameter("journalCommentTypes", query.journalCommentTypes())
                .setParameter("hasReviewTasks", query.hasReviewTasks())
                .setParameter("reviewTaskIds", query.hasReviewTasks()
                        ? query.reviewTaskIds() : List.of(-1L))
                .setParameter("journalAll", query.journalAll())
                .setParameter("journalVisible", query.journalVisible().isEmpty()
                        ? List.of(-1L) : query.journalVisible())
                .setParameter("viewAll", query.taskView().kind() == TaskViewScope.Kind.ALL)
                .setParameter("viewDepartment", query.taskView().kind() == TaskViewScope.Kind.DEPARTMENT)
                .setParameter("viewTeam", query.taskView().kind() == TaskViewScope.Kind.TEAM)
                .setParameter("viewOwnerOnly", query.taskView().kind() == TaskViewScope.Kind.OWNER)
                .setParameter("viewSelfAny", query.taskView().kind() == TaskViewScope.Kind.SELF_ANY)
                .setParameter("viewDepartmentId", query.taskView().departmentId() == null
                        ? -1 : query.taskView().departmentId())
                .setParameter("teamMemberIds", query.taskView().teamMemberIds().isEmpty()
                        ? List.of(-1L) : query.taskView().teamMemberIds())
                .setParameter("actorId", query.user())
                .setFirstResult(offset)
                .setMaxResults(size)
                .getResultList();
    }
}
