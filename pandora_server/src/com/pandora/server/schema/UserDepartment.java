package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;

/**
 * 「用户 — 部门」归属 —— <b>多对多</b>。
 *
 * <p>需求材料把「所在部门」写成用户的单值字段，答复明确改为多对多：
 * 一名用户可以归属多个部门，一个部门也可以包含多名用户。
 *
 * <p>归属关系独立成表，故 {@link User} 上没有指向部门的列。
 * 这张表同时是组织架构树的依据，也是「自己或下级」判定中「谁归我管」的来源。
 *
 * <p>解除归属<b>不删行</b>，只把 {@code record_status} 置为 DISABLED ——
 * 全系统只做逻辑删除，关联表不开例外。
 */
@Entity
@Table(name = "user_department")
@IdClass(UserDepartment.Key.class)
public class UserDepartment {

    @Id
    @Column(name = "user_id", nullable = false)
    private Long userId;

    @Id
    @Column(name = "department_id", nullable = false)
    private Long departmentId;

    @Column(name = "record_status", nullable = false, length = 16)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    public UserDepartment() {
    }

    public UserDepartment(Long userId, Long departmentId) {
        this.userId = userId;
        this.departmentId = departmentId;
    }

    public Long getUserId() {
        return userId;
    }

    public void setUserId(Long userId) {
        this.userId = userId;
    }

    public Long getDepartmentId() {
        return departmentId;
    }

    public void setDepartmentId(Long departmentId) {
        this.departmentId = departmentId;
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

    /** 复合主键。JPA 要求它是一个可序列化的普通类，不能是 record。 */
    public static class Key implements Serializable {

        private Long userId;
        private Long departmentId;

        public Key() {
        }

        public Key(Long userId, Long departmentId) {
            this.userId = userId;
            this.departmentId = departmentId;
        }

        public Long getUserId() {
            return userId;
        }

        public void setUserId(Long userId) {
            this.userId = userId;
        }

        public Long getDepartmentId() {
            return departmentId;
        }

        public void setDepartmentId(Long departmentId) {
            this.departmentId = departmentId;
        }

        @Override
        public boolean equals(Object o) {
            if (this == o) {
                return true;
            }
            if (!(o instanceof Key key)) {
                return false;
            }
            return Objects.equals(userId, key.userId)
                    && Objects.equals(departmentId, key.departmentId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(userId, departmentId);
        }
    }
}
