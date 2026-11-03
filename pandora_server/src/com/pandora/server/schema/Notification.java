package com.pandora.server.schema;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="notification", uniqueConstraints=@UniqueConstraint(columnNames={"target_type","target_id","task_revision","event_type"}))
public class Notification {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY)
    private Long id;
    @Enumerated(EnumType.STRING) @Column(nullable=false)
    private NotificationEventType eventType;
    @Column(nullable=false)
    private long targetId;
    @Column(nullable=false)
    private String targetType;
    @Column(nullable=false)
    private Instant occurredAt;
    @Column(nullable=false)
    private long actorId;
    @Column(nullable=false)
    private String actorNameSnapshot;
    @Column(nullable=false)
    private String title;
    @Column(nullable=false,length=500)
    private String bodySummary;
    @Column(nullable=false)
    private String targetNameSnapshot;
    @Column(nullable=false)
    private long taskRevision;

    private Long requestNotificationId;
    private Long commentId;
    public Long getCommentId() { return commentId; }
    @Enumerated(EnumType.STRING) @Column(nullable=false)
    private NotificationResolution resolutionState;

    private Long processedBy;

    private String processorNameSnapshot;

    private Instant processedAt;

    private String resolutionReason;
    @Column(nullable=false)
    private Instant createdAt;
    protected Notification() {}
    public Notification(NotificationEventType type, Task task, long actor, String actorName, Instant at, Long request) {
        eventType=type; targetType="TASK"; targetId=task.getId(); taskRevision=task.getNotificationRevision();
        actorId=actor; actorNameSnapshot=actorName; occurredAt=at; createdAt=at;
        targetNameSnapshot=task.getName(); title=type.title(); bodySummary=actorName+"："+task.getName();
        requestNotificationId=request;
        resolutionState=type.request()?NotificationResolution.OPEN:NotificationResolution.NOT_REQUIRED;
    }
    public Notification(NotificationEventType type, String targetType, long targetId, String targetName,
            long revision, long actor, String actorName, Instant at, Long commentId, String summary) {
        this.eventType = type; this.targetType = targetType; this.targetId = targetId;
        this.targetNameSnapshot = targetName; this.taskRevision = revision;
        this.actorId = actor; this.actorNameSnapshot = actorName; this.occurredAt = at; this.createdAt = at;
        this.commentId = commentId; this.title = type.title(); this.bodySummary = summary;
        this.resolutionState = NotificationResolution.NOT_REQUIRED;
    }
    public void resolve(NotificationResolution state, Long actor, String name, Instant at, String reason) {
        if (resolutionState != NotificationResolution.OPEN) return;
        resolutionState=state; processedBy=actor; processorNameSnapshot=name; processedAt=at; resolutionReason=reason;
    }
    public Long getId() { return id; }
    public NotificationEventType getEventType() { return eventType; }
    public long getTargetId() { return targetId; }
    public String getTargetType() { return targetType; }
    public Instant getOccurredAt() { return occurredAt; }
    public long getActorId() { return actorId; }
    public String getActorNameSnapshot() { return actorNameSnapshot; }
    public String getTitle() { return title; }
    public String getBodySummary() { return bodySummary; }
    public String getTargetNameSnapshot() { return targetNameSnapshot; }
    public long getTaskRevision() { return taskRevision; }
    public Long getRequestNotificationId() { return requestNotificationId; }
    public NotificationResolution getResolutionState() { return resolutionState; }
    public Long getProcessedBy() { return processedBy; }
    public String getProcessorNameSnapshot() { return processorNameSnapshot; }
    public Instant getProcessedAt() { return processedAt; }
    public String getResolutionReason() { return resolutionReason; }
    public Instant getCreatedAt() { return createdAt; }
}
