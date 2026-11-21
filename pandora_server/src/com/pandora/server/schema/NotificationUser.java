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
    /** 收件有效性：由修正编排按「事件候选 ∩ 当前权限」翻转，历史读态与投递事实不受影响。 */
    @Column(nullable=false) private boolean deliveryActive = true;
    protected NotificationUser() {}
    public NotificationUser(long notification, long user, Instant at) { notificationId=notification;userId=user;deliveredAt=at; }
    public Long getId() { return id; }
    public long getNotificationId() { return notificationId; }
    public long getUserId() { return userId; }
    public Instant getReadAt() { return readAt; }
    public Instant getDeletedAt() { return deletedAt; }
    public boolean isDeliveryActive() { return deliveryActive; }
    public void setDeliveryActive(boolean active) { this.deliveryActive = active; }
}
