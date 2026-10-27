package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * 只追加的业务操作审计行。
 *
 * <p>字段是安全白名单：发生时刻、操作者 id/姓名/职位快照、固定动作码、
 * 目标/关联类型与标识、成功标志、失败安全码/原因，以及逐动作白名单生成的结构化
 * 详情。没有请求体、正文、密码、字段差异或自由文本元数据。
 *
 * <p>成功行的 {@code targetId} 必须指向真实业务对象；创建失败时该列为空，
 * 即使事务里曾生成过自增 id 也不回填。本实体没有修改方法，仓储也不提供更新或
 * 删除入口。
 */
@Entity
@Table(name = "business_audit_log")
public class BusinessAuditLog {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "occurred_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant occurredAt;

    @Column(name = "actor_user_id", nullable = false, updatable = false)
    private Long actorUserId;

    @Column(name = "actor_name", nullable = false, updatable = false, length = 64)
    private String actorName;

    @Column(name = "actor_position", nullable = false, updatable = false, length = 16)
    private String actorPosition;

    @Enumerated(EnumType.STRING)
    @Column(name = "action_code", nullable = false, updatable = false, length = 64)
    private AuditAction action;

    @Enumerated(EnumType.STRING)
    @Column(name = "target_type", nullable = false, updatable = false, length = 16)
    private AuditTargetType targetType;

    @Column(name = "target_id", updatable = false)
    private Long targetId;

    @Enumerated(EnumType.STRING)
    @Column(name = "related_type", updatable = false, length = 16)
    private AuditRelatedType relatedType;

    @Column(name = "related_id", updatable = false)
    private Long relatedId;

    @Column(name = "success", nullable = false, updatable = false)
    private boolean success;

    @Column(name = "error_code", updatable = false, length = 64)
    private String errorCode;

    @Column(name = "error_reason", updatable = false, length = 255)
    private String errorReason;

    @Column(name = "details", updatable = false, columnDefinition = "TEXT")
    private String details;

    @Column(name = "details_truncated", nullable = false, updatable = false)
    private boolean detailsTruncated;

    protected BusinessAuditLog() {
        // JPA 需要无参构造；业务代码只走带参构造。
    }

    public BusinessAuditLog(Instant occurredAt,
                            long actorUserId,
                            String actorName,
                            String actorPosition,
                            AuditAction action,
                            AuditTargetType targetType,
                            Long targetId,
                            AuditRelatedType relatedType,
                            Long relatedId,
                            boolean success,
                            String errorCode,
                            String errorReason,
                            String details,
                            boolean detailsTruncated) {
        this.occurredAt = occurredAt;
        this.actorUserId = actorUserId;
        this.actorName = actorName;
        this.actorPosition = actorPosition;
        this.action = action;
        this.targetType = targetType;
        this.targetId = targetId;
        this.relatedType = relatedType;
        this.relatedId = relatedId;
        this.success = success;
        this.errorCode = errorCode;
        this.errorReason = errorReason;
        this.details = details;
        this.detailsTruncated = detailsTruncated;
    }

    public Long getId() { return id; }
    public Instant getOccurredAt() { return occurredAt; }
    public Long getActorUserId() { return actorUserId; }
    public String getActorName() { return actorName; }
    public String getActorPosition() { return actorPosition; }
    public AuditAction getAction() { return action; }
    public AuditTargetType getTargetType() { return targetType; }
    public Long getTargetId() { return targetId; }
    public AuditRelatedType getRelatedType() { return relatedType; }
    public Long getRelatedId() { return relatedId; }
    public boolean isSuccess() { return success; }
    public String getErrorCode() { return errorCode; }
    public String getErrorReason() { return errorReason; }
    public String getDetails() { return details; }
    public boolean isDetailsTruncated() { return detailsTruncated; }
}
