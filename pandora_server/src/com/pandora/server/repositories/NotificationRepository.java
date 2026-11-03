package com.pandora.server.repositories;
import com.pandora.server.schema.*;
import org.springframework.data.repository.Repository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.domain.*;
import java.util.Optional;
public interface NotificationRepository extends Repository<Notification,Long> {
    Notification save(Notification notification);
    Optional<Notification> findById(Long id);
    boolean existsById(Long id);
    Optional<Notification> findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(String type,long target,long revision,NotificationEventType event);
    @Query("select n from Notification n where exists (select u.id from NotificationUser u where u.notificationId=n.id and u.userId=:user) order by n.occurredAt desc,n.id desc")
    Page<Notification> inbox(long user, Pageable page);
}
