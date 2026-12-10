package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * 客户—用户显式授权：一条关系只对应一个客户与一个用户，六个查看开关是事实。
 *
 * <p>同一对标识至多一行；人工收回与到期清理都物理删除关系行，重新授权走新建。
 * 客户范围不沿组织树继承，也不在客户表复制授权结果。
 */
@Entity
@Table(name = "customer_user",
        uniqueConstraints = @UniqueConstraint(name = "uk_customer_user_pair",
                columnNames = {"customer_id", "user_id"}))
public class CustomerUser {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "customer_id", nullable = false, updatable = false)
    private Long customerId;

    @Column(name = "user_id", nullable = false, updatable = false)
    private Long userId;

    @Column(name = "can_view_contact", nullable = false)
    private boolean canViewContact;

    @Column(name = "can_view_address", nullable = false)
    private boolean canViewAddress;

    @Column(name = "can_view_notes", nullable = false)
    private boolean canViewNotes;

    @Column(name = "can_view_membership", nullable = false)
    private boolean canViewMembership;

    @Column(name = "can_view_activity_participation_count", nullable = false)
    private boolean canViewActivityParticipationCount;

    @Column(name = "can_view_no_win_count", nullable = false)
    private boolean canViewNoWinCount;

    @Column(name = "granted_by", nullable = false)
    private Long grantedBy;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    /** 预约收回时刻；NULL 表示长期有效，到期由清理任务物理删除关系行。 */
    @Column(name = "revoke_at", columnDefinition = "DATETIME(3)")
    private Instant revokeAt;

    protected CustomerUser() {
    }

    public static CustomerUser grant(long customerId, long userId, long grantedBy,
                                     boolean canViewContact, boolean canViewAddress,
                                     boolean canViewNotes, boolean canViewMembership) {
        return grant(customerId, userId, grantedBy, canViewContact, canViewAddress,
                canViewNotes, canViewMembership, false, false);
    }

    public static CustomerUser grant(long customerId, long userId, long grantedBy,
                                     boolean canViewContact, boolean canViewAddress,
                                     boolean canViewNotes, boolean canViewMembership,
                                     boolean canViewActivityParticipationCount,
                                     boolean canViewNoWinCount) {
        CustomerUser relation = new CustomerUser();
        relation.customerId = customerId;
        relation.userId = userId;
        relation.grantedBy = grantedBy;
        relation.applyGrants(canViewContact, canViewAddress, canViewNotes, canViewMembership,
                canViewActivityParticipationCount, canViewNoWinCount);
        return relation;
    }

    /** 全量替换六个开关；旧四参调用只用于兼容既有测试夹具。 */
    public void applyGrants(boolean canViewContact, boolean canViewAddress, boolean canViewNotes,
                            boolean canViewMembership) {
        applyGrants(canViewContact, canViewAddress, canViewNotes, canViewMembership,
                false, false);
    }

    public void applyGrants(boolean canViewContact, boolean canViewAddress, boolean canViewNotes,
                            boolean canViewMembership,
                            boolean canViewActivityParticipationCount,
                            boolean canViewNoWinCount) {
        this.canViewContact = canViewContact;
        this.canViewAddress = canViewAddress;
        this.canViewNotes = canViewNotes;
        this.canViewMembership = canViewMembership;
        this.canViewActivityParticipationCount = canViewActivityParticipationCount;
        this.canViewNoWinCount = canViewNoWinCount;
    }

    /**
     * 设置收回时刻；传入 {@code null} 表示清空为长期有效。
     */
    public void updateRevokeAt(Instant revokeAt) {
        this.revokeAt = revokeAt;
    }

    /**
     * 共用有效谓词：关系存在且未到收回时刻。
     * {@code now >= revoke_at} 即时失权，由各读取入口以同一 Clock 时刻调用。
     */
    public boolean isActiveAt(Instant now) {
        return revokeAt == null || now.isBefore(revokeAt);
    }

    public Long getId() {
        return id;
    }

    public Long getCustomerId() {
        return customerId;
    }

    public Long getUserId() {
        return userId;
    }

    public boolean isCanViewContact() {
        return canViewContact;
    }

    public boolean isCanViewAddress() {
        return canViewAddress;
    }

    public boolean isCanViewNotes() {
        return canViewNotes;
    }

    public boolean isCanViewMembership() {
        return canViewMembership;
    }

    public boolean isCanViewActivityParticipationCount() {
        return canViewActivityParticipationCount;
    }

    public boolean isCanViewNoWinCount() {
        return canViewNoWinCount;
    }

    public Long getGrantedBy() {
        return grantedBy;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public Instant getRevokeAt() {
        return revokeAt;
    }
}