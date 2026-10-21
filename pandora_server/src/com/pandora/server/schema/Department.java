package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * 部门（表 {@code department}）。
 *
 * <p>部门不自嵌套，组织层级由人员树形承担；负责人可为空（创建时可暂不任命）。
 * 本表不设创建者字段 —— 部门老总的 {@code crt:edit:dept} 按负责人 id 判定。
 *
 * <p>本类只表达持久化形状，不含业务规则与数据访问。
 */
@Entity
@Table(name = "department")
public class Department {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "dept_id")
    private Integer deptId;

    @Column(name = "dept_name", nullable = false, length = 64)
    private String deptName;

    /** 逻辑外键 → 共享用户事实中的用户标识；部门负责人，可为空。 */
    @Column(name = "leader_id")
    private Long leaderId;

    @Convert(converter = RecordStatus.RecordStatusConverter.class)
    @Column(name = "status", nullable = false, columnDefinition = "ENUM('ENABLED','DISABLED')")
    private RecordStatus status = RecordStatus.ENABLED;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected Department() {
    }

    public Department(String deptName, Long leaderId) {
        this.deptName = deptName;
        this.leaderId = leaderId;
    }

    public Integer getDeptId() {
        return deptId;
    }

    public String getDeptName() {
        return deptName;
    }

    public void setDeptName(String deptName) {
        this.deptName = deptName;
    }

    public Long getLeaderId() {
        return leaderId;
    }

    public void setLeaderId(Long leaderId) {
        this.leaderId = leaderId;
    }

    public RecordStatus getStatus() {
        return status;
    }

    public void setStatus(RecordStatus status) {
        this.status = status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
