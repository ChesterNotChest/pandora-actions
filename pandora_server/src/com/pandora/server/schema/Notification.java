package com.pandora.server.schema;
import jakarta.persistence.*;
import java.time.Instant;
@Entity @Table(name="notification", uniqueConstraints=@UniqueConstraint(columnNames={"target_type","target_id","task_revision","event_type"}))
public class Notification {
    /** Stable resolution reason identifying an exempt (automatic) approval; not derived from body text. */
    public static final String AUTOMATIC_APPROVAL_REASON = "免审自动通过";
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
    private Long handoverRequestId;
    public Long getHandoverRequestId() { return handoverRequestId; }
    public void setHandoverRequestId(Long id) { handoverRequestId = id; }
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
        targetNameSnapshot=task.getName(); title=type.title();
        String resultBody=type.resultBody(task.getName());
        bodySummary=resultBody!=null?resultBody:actorName+"："+task.getName();
        requestNotificationId=request;
        resolutionState=type.request()?NotificationResolution.OPEN:NotificationResolution.NOT_REQUIRED;
    }
    /** Handover has its own identity and never advances the task review revision. */
    public static Notification handover(Task task, long actor, String actorName, String targetName, Instant at, long requestId) {
        if (requestId <= 0) throw new IllegalArgumentException("invalid handover request id");
        Notification event = new Notification(NotificationEventType.TASK_HANDOVER_REQUESTED, task, actor, actorName, at, null);
        event.handoverRequestId = requestId;
        event.taskRevision = -requestId;
        event.bodySummary = actorName + "申请将任务交接给" + targetName;
        return event;
    }
    public Notification(NotificationEventType type, String targetType, long targetId, String targetName,
            long revision, long actor, String actorName, Instant at, Long commentId, String summary) {
        this.eventType = type; this.targetType = targetType; this.targetId = targetId;
        this.targetNameSnapshot = targetName; this.taskRevision = revision;
        this.actorId = actor; this.actorNameSnapshot = actorName; this.occurredAt = at; this.createdAt = at;
        this.commentId = commentId; this.title = type.title(); this.bodySummary = summary;
        this.resolutionState = NotificationResolution.NOT_REQUIRED;
    }

    /**
     * 客户对接审核请求专用工厂：OPEN、无请求引用、revision=0。
     *
     * <p>不把请求塞进通用查看型构造器，避免错误地得到 NOT_REQUIRED。
     */
    public static Notification customerLiaisonRequest(long liaisonId, String targetName,
                                                      long actor, String actorName, Instant at,
                                                      String summary) {
        if (actor <= 0) throw new IllegalArgumentException("invalid actor");
        Notification event = new Notification(NotificationEventType.CUSTOMER_LIAISON_REQUESTED,
                "CUSTOMER_LIAISON", liaisonId, targetName, 0, actor, actorName, at, null, summary);
        event.resolutionState = NotificationResolution.OPEN;
        event.requestNotificationId = null;
        return event;
    }

    /** 客户对接审核结果专用工厂：NOT_REQUIRED、引用请求事件、revision=0。 */
    public static Notification customerLiaisonResult(NotificationEventType type, long liaisonId,
                                                     String targetName, long actor,
                                                     String actorName, Instant at,
                                                     long requestNotificationId, String summary) {
        if (type != NotificationEventType.CUSTOMER_LIAISON_APPROVED
                && type != NotificationEventType.CUSTOMER_LIAISON_REJECTED) {
            throw new IllegalArgumentException("invalid liaison result type");
        }
        if (requestNotificationId <= 0) throw new IllegalArgumentException("invalid request notification id");
        Notification event = new Notification(type, "CUSTOMER_LIAISON", liaisonId, targetName,
                0, actor, actorName, at, null, summary);
        event.requestNotificationId = requestNotificationId;
        event.resolutionState = NotificationResolution.NOT_REQUIRED;
        return event;
    }
    public void resolve(NotificationResolution state, Long actor, String name, Instant at, String reason) {
        if (resolutionState != NotificationResolution.OPEN) return;
        resolutionState=state; processedBy=actor; processorNameSnapshot=name; processedAt=at; resolutionReason=reason;
    }
    /** Records a real human reviewer on a result event; automatic approval never calls this. */
    public void recordProcessor(Long actor, String name, Instant at, String reason) {
        processedBy=actor; processorNameSnapshot=name; processedAt=at; resolutionReason=reason;
    }
    /** Marks an exempt approval without inventing a human processor. */
    public void markAutomaticApproval() {
        processedBy=null; processorNameSnapshot=null; processedAt=null;
        resolutionReason=AUTOMATIC_APPROVAL_REASON;
    }
    public boolean isAutomaticApproval() {
        return AUTOMATIC_APPROVAL_REASON.equals(resolutionReason);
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
