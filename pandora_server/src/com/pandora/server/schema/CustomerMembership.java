package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.time.LocalDate;

/**
 * 客户的一次签约事实：客户、会员定义、合同编号与三个 DATE。
 *
 * <p>同一客户允许多条历史记录，不覆盖前一条，也不回写客户表的「当前会员」。
 * 关系行不做物理删除；资格是否有效由日期事实推导，不落派生状态。
 */
@Entity
@Table(name = "customer_membership")
public class CustomerMembership {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "customer_id", nullable = false, updatable = false)
    private Long customerId;

    @Column(name = "membership_id", nullable = false)
    private Long membershipId;

    @Column(name = "contract_no", nullable = false, length = 64)
    private String contractNo;

    @Column(name = "signed_on", nullable = false)
    private LocalDate signedOn;

    @Column(name = "starts_on", nullable = false)
    private LocalDate startsOn;

    @Column(name = "ends_on", nullable = false)
    private LocalDate endsOn;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected CustomerMembership() {
    }

    public CustomerMembership(long customerId, long membershipId, String contractNo,
                              LocalDate signedOn, LocalDate startsOn, LocalDate endsOn) {
        this.customerId = customerId;
        this.membershipId = membershipId;
        this.contractNo = contractNo;
        this.signedOn = signedOn;
        this.startsOn = startsOn;
        this.endsOn = endsOn;
    }

    /** PATCH 是本接口的全量事实替换；membershipId 也允许改到另一个真实定义。 */
    public void update(long membershipId, String contractNo, LocalDate signedOn,
                       LocalDate startsOn, LocalDate endsOn) {
        this.membershipId = membershipId;
        this.contractNo = contractNo;
        this.signedOn = signedOn;
        this.startsOn = startsOn;
        this.endsOn = endsOn;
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

    public String getContractNo() {
        return contractNo;
    }

    public LocalDate getSignedOn() {
        return signedOn;
    }

    public LocalDate getStartsOn() {
        return startsOn;
    }

    public LocalDate getEndsOn() {
        return endsOn;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}