package com.pandora.server.repositories;
import com.pandora.server.schema.NotificationUser;
import org.springframework.data.jpa.repository.*;
import java.util.Optional;
import java.time.Instant;
public interface NotificationUserRepository extends org.springframework.data.repository.Repository<NotificationUser,Long> {
    java.util.List<NotificationUser> saveAll(Iterable<NotificationUser> relations);
    Optional<NotificationUser> findByNotificationIdAndUserId(long notificationId,long userId);
    long countByUserIdAndReadAtIsNull(long userId);
    @Modifying(flushAutomatically=true,clearAutomatically=true)
    @Query("update NotificationUser n set n.readAt=:at where n.notificationId=:notification and n.userId=:user and n.readAt is null")
    int markRead(long notification,long user,Instant at);
}
