package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

import java.time.Instant;

/**
 * 客户当前会员关系：客户与会员定义之间的多对多当前事实。
 *
 * <p>关系只有四个持久化字段，不保存合同、日期、资格、创建时间或停用标记；
 * 同一客户可同时拥有多个会员，同一 {@code (customer_id, membership_id)} 只允许一行。
 * 移除关系直接物理删除该行，再由创始人按需重新加入。
 */
@Entity
@Table(name = "customer_membership",
        uniqueConstraints = @UniqueConstraint(name = "uk_customer_membership_pair",
                columnNames = {"customer_id", "membership_id"}))
public class CustomerMembership {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "customer_id", nullable = false, updatable = false)
    private Long customerId;

    @Column(name = "membership_id", nullable = false, updatable = false)
    private Long membershipId;

    @Column(name = "updated_at", nullable = false, updatable = false,
            columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected CustomerMembership() {
    }

    public CustomerMembership(long customerId, long membershipId, Instant updatedAt) {
        this.customerId = customerId;
        this.membershipId = membershipId;
        this.updatedAt = updatedAt;
    }

    public Long getId() {
        return id;
    }

    public Long getCustomerId() {
        return customerId;
    }

    public Long getMembershipId() {
        return membershipId;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
