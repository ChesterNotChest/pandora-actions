package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * 客户基础资料；字段集合即 {@code customer} 表（V53）。
 *
 * <p>客户没有逻辑删除列，也没有「当前会员」缓存列：会员关系全部落在
 * {@link CustomerMembership}，客户表不复制可派生的资格状态。
 */
@Entity
@Table(name = "customer")
public class Customer {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "name", nullable = false, length = 128)
    private String name;

    @Enumerated(EnumType.STRING)
    @Column(name = "customer_type", nullable = false, length = 16)
    private CustomerType customerType;

    @Column(name = "contact_name", length = 64)
    private String contactName;

    @Column(name = "contact_phone", length = 32)
    private String contactPhone;

    @Column(name = "address", length = 512)
    private String address;

    @Column(name = "notes", columnDefinition = "TEXT")
    private String notes;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected Customer() {
    }

    public Customer(String name, CustomerType customerType) {
        this(name, customerType, null, null, null, null);
    }

    public Customer(String name, CustomerType customerType, String contactName,
                    String contactPhone, String address, String notes) {
        this.name = name;
        this.customerType = customerType;
        this.contactName = contactName;
        this.contactPhone = contactPhone;
        this.address = address;
        this.notes = notes;
    }

    public Long getId() {
        return id;
    }

    /** 全量替换可写资料；调用方必须先完成字段校验和操作前快照。 */
    public void update(String name, CustomerType customerType, String contactName,
                       String contactPhone, String address, String notes) {
        this.name = name;
        this.customerType = customerType;
        this.contactName = contactName;
        this.contactPhone = contactPhone;
        this.address = address;
        this.notes = notes;
    }

    public String getName() {
        return name;
    }

    public CustomerType getCustomerType() {
        return customerType;
    }

    public String getContactName() {
        return contactName;
    }

    public String getContactPhone() {
        return contactPhone;
    }

    public String getAddress() {
        return address;
    }

    public String getNotes() {
        return notes;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}