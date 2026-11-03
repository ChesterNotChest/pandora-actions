package com.pandora.server.schema;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="notification_user",uniqueConstraints=@UniqueConstraint(columnNames={"notification_id","user_id"}))
public class NotificationUser {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) private Long id;
    @Column(nullable=false) private long notificationId;
    @Column(nullable=false) private long userId;
    @Column(nullable=false) private Instant deliveredAt;
    private Instant readAt;
    private Instant deletedAt;
    protected NotificationUser() {}
    public NotificationUser(long notification, long user, Instant at) { notificationId=notification;userId=user;deliveredAt=at; }
    public Long getId() { return id; }
    public long getNotificationId() { return notificationId; }
    public long getUserId() { return userId; }
    public Instant getReadAt() { return readAt; }
    public Instant getDeletedAt() { return deletedAt; }
}
