package com.pandora.server.repositories.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.schema.NotificationUser;
import org.springframework.data.jpa.repository.*;
import java.util.Optional;
import java.time.Instant;
public interface NotificationUserRepository extends org.springframework.data.repository.Repository<NotificationUser,Long> {
    java.util.List<NotificationUser> saveAll(Iterable<NotificationUser> relations);
    Optional<NotificationUser> findByNotificationIdAndUserId(long notificationId,long userId);
    @Query("select count(n) from NotificationUser n where n.userId=:userId and n.readAt is null and n.deletedAt is null")
    long countByUserIdAndReadAtIsNull(long userId);
    @Modifying(flushAutomatically=true,clearAutomatically=true)
    @Query("update NotificationUser n set n.readAt=:at where n.notificationId=:notification and n.userId=:user and n.readAt is null and n.deletedAt is null")
    int markRead(long notification,long user,Instant at);
    @Modifying(flushAutomatically=true,clearAutomatically=true)
    @Query("update NotificationUser n set n.readAt=null where n.notificationId=:notification and n.userId=:user and n.deletedAt is null")
    int markUnread(long notification,long user);
    @Modifying(flushAutomatically=true,clearAutomatically=true)
    @Query("update NotificationUser n set n.deletedAt=:at where n.notificationId=:notification and n.userId=:user and n.deletedAt is null")
    int hide(long notification,long user,Instant at);
}
