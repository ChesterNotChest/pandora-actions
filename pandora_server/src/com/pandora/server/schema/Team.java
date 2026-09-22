package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * 团队。记录其名称与负责人。
 *
 * <p><b>本实体刻意没有指向部门的字段。</b>一个团队归属哪个部门，由<b>该团队负责人
 * 的所属部门</b>推导得出 —— 见 {@code data-model} 的「团队与部门之间没有硬关联」。
 *
 * <p>这不是建模偏好，它决定了两件事：组织架构树怎么长，以及权限的「自己或下级」
 * 如何判定 —— 上下级来自人员关系，而不是来自部门对团队的包含。
 * 见 {@code design.md} D5。
 *
 * <p>这条约束由 {@code TeamSchemaTest} 机械核验：实体与迁移脚本都不得出现
 * 指向部门的列。
 */
@Entity
@Table(name = "team")
public class Team {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 64)
    private String name;

    @Column(name = "leader_id")
    private Long leaderId;

    @Column(name = "record_status", nullable = false, length = 16)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public Long getLeaderId() {
        return leaderId;
    }

    public void setLeaderId(Long leaderId) {
        this.leaderId = leaderId;
    }

    public RecordStatus getRecordStatus() {
        return recordStatus;
    }

    public void setRecordStatus(RecordStatus recordStatus) {
        this.recordStatus = recordStatus;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(LocalDateTime updatedAt) {
        this.updatedAt = updatedAt;
    }
}
