package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;

/** Immutable submission facts and the durable outcome of a responsibility handover. */
@Entity
@Table(name = "task_handover_request")
public class TaskHandoverRequest {
    public enum Status { PENDING, APPROVED, REJECTED, INVALIDATED }
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(name = "task_id", nullable = false, updatable = false) private Long taskId;
    @Column(name = "applicant_id", nullable = false, updatable = false) private Long applicantId;
    @Column(name = "target_responsible_user_id", nullable = false, updatable = false) private Long targetResponsibleUserId;
    @Column(name = "idempotency_key", nullable = false, updatable = false, length = 128) private String idempotencyKey;
    @Enumerated(EnumType.STRING) @Column(nullable = false, length = 16) private Status status;
    @Column(name = "notification_id") private Long notificationId;
    @Column(name = "reviewer_id") private Long reviewerId;
    @Column(name = "created_at", nullable = false, updatable = false) private Instant createdAt;
    @Column(name = "decided_at") private Instant decidedAt;
    protected TaskHandoverRequest() {}
    public TaskHandoverRequest(long taskId, long applicantId, long targetId, String key, Instant now) {
        this.taskId = taskId; this.applicantId = applicantId; this.targetResponsibleUserId = targetId;
        this.idempotencyKey = key; this.createdAt = now; this.status = Status.PENDING;
    }
    public Long getId() { return id; }
    public Long getTaskId() { return taskId; }
    public Long getApplicantId() { return applicantId; }
    public Long getTargetResponsibleUserId() { return targetResponsibleUserId; }
    public String getIdempotencyKey() { return idempotencyKey; }
    public Status getStatus() { return status; }
    public Long getNotificationId() { return notificationId; }
    public void setNotificationId(Long id) { notificationId = id; }
    public Long getReviewerId() { return reviewerId; }
    public void decide(Status outcome, long reviewer, Instant now) {
        if (status != Status.PENDING || (outcome != Status.APPROVED && outcome != Status.REJECTED))
            throw new IllegalStateException("Invalid handover decision");
        status = outcome; reviewerId = reviewer; decidedAt = now;
    }
    public void invalidate(Instant now) {
        if (status == Status.PENDING) { status = Status.INVALIDATED; decidedAt = now; }
    }
}

