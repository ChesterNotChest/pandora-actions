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
 * 客户—用户显式授权：一条关系只对应一个客户与一个用户，四个查看开关是事实。
 *
 * <p>同一对标识只有一行；撤销只写 {@code disabled_at}，重新授权时复用原行，
 * 不插入第二条。客户范围不沿组织树继承，也不在客户表复制授权结果。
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

    @Column(name = "granted_by", nullable = false)
    private Long grantedBy;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    @Column(name = "disabled_at", columnDefinition = "DATETIME(3)")
    private Instant disabledAt;

    /** 预约收回时刻；NULL 表示未预约收回，到期由清理任务自动销毁关系行。 */
    @Column(name = "revoke_at", columnDefinition = "DATETIME(3)")
    private Instant revokeAt;

    protected CustomerUser() {
    }

    public static CustomerUser grant(long customerId, long userId, long grantedBy,
                                     boolean canViewContact, boolean canViewAddress,
                                     boolean canViewNotes, boolean canViewMembership) {
        CustomerUser relation = new CustomerUser();
        relation.customerId = customerId;
        relation.userId = userId;
        relation.grantedBy = grantedBy;
        relation.applyGrants(canViewContact, canViewAddress, canViewNotes, canViewMembership);
        return relation;
    }

    /** 全量替换四个开关；撤销状态由 {@link #disable(Instant)} 单独表达。 */
    public void applyGrants(boolean canViewContact, boolean canViewAddress, boolean canViewNotes,
                            boolean canViewMembership) {
        this.canViewContact = canViewContact;
        this.canViewAddress = canViewAddress;
        this.canViewNotes = canViewNotes;
        this.canViewMembership = canViewMembership;
    }

    /**
     * 明确重授：复用原关系行，按本次四项事实覆盖，并清除撤销时间。
     * grantedBy 记录最近一次明确授权的操作者，不改变 created_at。
     */
    public void regrant(long grantedBy, boolean canViewContact, boolean canViewAddress,
                        boolean canViewNotes, boolean canViewMembership) {
        this.grantedBy = grantedBy;
        this.disabledAt = null;
        applyGrants(canViewContact, canViewAddress, canViewNotes, canViewMembership);
    }

    /** 撤销授权：只记录首次撤销时刻，不删除关系行。 */
    public void disable(Instant disabledAt) {
        this.disabledAt = disabledAt;
    }

    /**
     * 设置收回时刻；传入 {@code null} 表示清空为长期有效。
     * 只维护 {@code revoke_at} 本身，不恢复或改写 {@code disabled_at}。
     */
    public void updateRevokeAt(Instant revokeAt) {
        this.revokeAt = revokeAt;
    }

    /** 人工撤销状态：只看 disabled_at，与收回时间无关。 */
    public boolean isActive() {
        return disabledAt == null;
    }

    /**
     * 共用有效谓词：未人工撤销且（未预约收回或收回时刻未到）。
     * {@code now >= revoke_at} 即时失权，由各读取入口以同一 Clock 时刻调用。
     */
    public boolean isActiveAt(Instant now) {
        return disabledAt == null && (revokeAt == null || now.isBefore(revokeAt));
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

    public Long getGrantedBy() {
        return grantedBy;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public Instant getDisabledAt() {
        return disabledAt;
    }

    public Instant getRevokeAt() {
        return revokeAt;
    }
}