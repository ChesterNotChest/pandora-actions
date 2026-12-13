package com.pandora.server.requests;
import java.time.Instant;
import com.pandora.server.schema.*;
public final class NotificationDtos {
    private NotificationDtos() {}
    public enum InboxFilter { ALL, UNREAD, PENDING }
    public enum EventCategory { ALL, REVIEW, COMMENT, UPDATE }
    @io.swagger.v3.oas.annotations.media.Schema(name="NotificationSummary")
    public record Summary(long id, NotificationEventType eventType,String title,String summary,Instant occurredAt,
        Instant readAt,NotificationResolution resolutionState,String targetAvailability) {}
    @io.swagger.v3.oas.annotations.media.Schema(name="NotificationDetail")
    public record Detail(long id, NotificationEventType eventType,String title,String summary,Instant occurredAt,
        Instant readAt,NotificationResolution resolutionState,String targetAvailability,
        String targetType,Long targetId,String targetName,Long processedBy,String processorName,
        Instant processedAt,String resolutionReason,boolean canVisitTarget,boolean canProcess,Long requestNotificationId,Long commentId,Long customerId) {}
    @io.swagger.v3.oas.annotations.media.Schema(name="NotificationUnread")
    public record Unread(long unreadCount) {}
    @io.swagger.v3.oas.annotations.media.Schema(name="NotificationRead")
    public record Read(Instant readAt,long unreadCount) {}
}
