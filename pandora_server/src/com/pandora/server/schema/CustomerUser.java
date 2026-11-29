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
 * 客户—用户显式授权：一条关系只对应一个客户与一个用户，五个查看开关是事实。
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

    @Column(name = "can_view_contract", nullable = false)
    private boolean canViewContract;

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

    protected CustomerUser() {
    }

    public static CustomerUser grant(long customerId, long userId, long grantedBy,
                                     boolean canViewContact, boolean canViewAddress,
                                     boolean canViewNotes, boolean canViewMembership,
                                     boolean canViewContract) {
        CustomerUser relation = new CustomerUser();
        relation.customerId = customerId;
        relation.userId = userId;
        relation.grantedBy = grantedBy;
        relation.applyGrants(canViewContact, canViewAddress, canViewNotes,
                canViewMembership, canViewContract);
        return relation;
    }

    /** 全量替换五个开关；撤销状态由 {@link #disable(Instant)} 单独表达。 */
    public void applyGrants(boolean canViewContact, boolean canViewAddress, boolean canViewNotes,
                            boolean canViewMembership, boolean canViewContract) {
        this.canViewContact = canViewContact;
        this.canViewAddress = canViewAddress;
        this.canViewNotes = canViewNotes;
        this.canViewMembership = canViewMembership;
        this.canViewContract = canViewContract;
    }

    /**
     * 明确重授：复用原关系行，按本次五项事实覆盖，并清除撤销时间。
     * grantedBy 记录最近一次明确授权的操作者，不改变 created_at。
     */
    public void regrant(long grantedBy, boolean canViewContact, boolean canViewAddress,
                        boolean canViewNotes, boolean canViewMembership,
                        boolean canViewContract) {
        this.grantedBy = grantedBy;
        this.disabledAt = null;
        applyGrants(canViewContact, canViewAddress, canViewNotes,
                canViewMembership, canViewContract);
    }

    /** 撤销授权：只记录首次撤销时刻，不删除关系行。 */
    public void disable(Instant disabledAt) {
        this.disabledAt = disabledAt;
    }

    public boolean isActive() {
        return disabledAt == null;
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

    public boolean isCanViewContract() {
        return canViewContract;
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
}