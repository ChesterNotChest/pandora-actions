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
 * 用户—部门关系（表 {@code user_department}）。
 *
 * <p>关联表也是表，故独立成文件，不并入用户或部门任一侧。用户与部门为多对多，
 * 同一对 {@code (userId, deptId)} 由唯一键保证只有一条关系；解除归属置
 * {@link RecordStatus#DISABLED}，不做物理删除。
 *
 * <p>本类只表达持久化形状，不含业务规则与数据访问。
 */
@Entity
@Table(name = "user_department")
public class UserDepartment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id")
    private Integer id;

    /** 逻辑外键 → 共享用户事实中的用户标识。 */
    @Column(name = "user_id", nullable = false)
    private Long userId;

    /** 逻辑外键 → {@code department.dept_id}。 */
    @Column(name = "dept_id", nullable = false)
    private Integer deptId;

    @Convert(converter = RecordStatus.RecordStatusConverter.class)
    @Column(name = "status", nullable = false, columnDefinition = "ENUM('ENABLED','DISABLED')")
    private RecordStatus status = RecordStatus.ENABLED;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected UserDepartment() {
    }

    public UserDepartment(Long userId, Integer deptId) {
        this.userId = userId;
        this.deptId = deptId;
    }

    public Integer getId() {
        return id;
    }

    public Long getUserId() {
        return userId;
    }

    public Integer getDeptId() {
        return deptId;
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
