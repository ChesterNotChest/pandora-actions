package com.pandora.server.repositories;
import com.pandora.server.schema.*;
import org.springframework.data.repository.Repository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.domain.*;
import java.util.List;
import java.util.Optional;
public interface NotificationRepository extends Repository<Notification,Long> {
    Notification save(Notification notification);
    Optional<Notification> findById(Long id);
    List<Notification> findAllById(Iterable<Long> ids);
    boolean existsById(Long id);
    Optional<Notification> findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(String type,long target,long revision,NotificationEventType event);
    // Scope values come from TaskPermission; this query only applies their facts.
    @Query("""
        select n from Notification n
        where n.eventType in :types
        and exists (select u.id from NotificationUser u where u.notificationId=n.id
                    and u.userId=:user and u.deletedAt is null
                    and (:pending=false or u.deliveryActive=true)
                    and (:unreadOnly=false or u.readAt is null))
        and (:pending=false or (n.targetType='TASK' and n.resolutionState=OPEN and exists
            (select t.id from Task t where t.id=n.targetId and t.disabled=false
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
}
