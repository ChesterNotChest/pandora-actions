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
 * 目标/关联类型与标识。没有请求体、正文、密码、字段差异或自由文本元数据。
 *
 * <p>本实体没有修改方法，仓储也不提供更新或删除入口。名称与职位是写入时的
 * 快照，后续用户资料变化不会回写历史行。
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
                            Long relatedId) {
        this.occurredAt = occurredAt;
        this.actorUserId = actorUserId;
        this.actorName = actorName;
        this.actorPosition = actorPosition;
        this.action = action;
        this.targetType = targetType;
        this.targetId = targetId;
        this.relatedType = relatedType;
        this.relatedId = relatedId;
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
}
