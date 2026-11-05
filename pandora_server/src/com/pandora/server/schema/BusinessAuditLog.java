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
 * 目标/关联类型与标识、成功标志、失败安全码/原因，以及操作前/操作后两份 JSON
 * 快照。快照只含标量业务字段，不含请求体、正文长文、密码、凭据或身份证号。
 *
 * <p>{@code afterJson} 为空表示触发式操作（没有可观察的新业务状态，例如改密）。
 * 失败记录的 {@code afterJson} 同样为空，但管理端按 {@code success=false} 区分，
 * 不把它显示成触发式操作。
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

    @Column(name = "before_json", updatable = false, columnDefinition = "TEXT")
    private String beforeJson;

    @Column(name = "after_json", updatable = false, columnDefinition = "TEXT")
    private String afterJson;

    @Column(name = "before_truncated", nullable = false, updatable = false)
    private boolean beforeTruncated;

    @Column(name = "after_truncated", nullable = false, updatable = false)
    private boolean afterTruncated;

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
                            String beforeJson,
                            String afterJson,
                            boolean beforeTruncated,
                            boolean afterTruncated) {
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
        this.beforeJson = beforeJson;
        this.afterJson = afterJson;
        this.beforeTruncated = beforeTruncated;
        this.afterTruncated = afterTruncated;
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
    public String getBeforeJson() { return beforeJson; }
    public String getAfterJson() { return afterJson; }
    public boolean isBeforeTruncated() { return beforeTruncated; }
    public boolean isAfterTruncated() { return afterTruncated; }
}
