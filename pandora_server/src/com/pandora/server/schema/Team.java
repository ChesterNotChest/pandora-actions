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
 * 团队（表 {@code team}）。
 *
 * <p>团队归属由本类的 {@code deptId} 显式表达，不从负责人的用户—部门关系推导；
 * 创建后不得改属，管理员与创始人也不例外。本表不设创建者字段 ——
 * 团队修改的 {@code crt} 判据取负责人 id。
 *
 * <p>本类只表达持久化形状，不含业务规则与数据访问。
 */
@Entity
@Table(name = "team")
public class Team {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "team_id")
    private Integer teamId;

    @Column(name = "team_name", nullable = false, length = 64)
    private String teamName;

    /** 逻辑外键 → {@code department.dept_id}；团队所属部门，非空且创建后不变。 */
    @Column(name = "dept_id", nullable = false)
    private Integer deptId;

    /** 逻辑外键 → 共享用户事实中的用户标识；团队负责人，可为空。 */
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

    protected Team() {
    }

    public Team(String teamName, Integer deptId, Long leaderId) {
        this.teamName = teamName;
        this.deptId = deptId;
        this.leaderId = leaderId;
    }

    public Integer getTeamId() {
        return teamId;
    }

    public String getTeamName() {
        return teamName;
    }

    public void setTeamName(String teamName) {
        this.teamName = teamName;
    }

    public Integer getDeptId() {
        return deptId;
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
