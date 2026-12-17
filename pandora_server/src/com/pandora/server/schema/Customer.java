package com.pandora.server.schema;

import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.UpdateTimestamp;
import org.hibernate.type.SqlTypes;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

/**
 * 客户基础资料；字段集合即 {@code customer} 表（V65）。
 *
 * <p>客户没有逻辑删除列，也没有独立的会员身份缓存列：会员身份只由
 * {@code membershipExpiresOn} 与调用方业务日期派生。
 */
@Entity
@Table(name = "customer")
public class Customer {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "name", nullable = false, length = 128)
    private String name;

    /** 目录分组：0–25 为 A–Z，26 为 #。由 name 通过版本固定纯函数派生。 */
    @Column(name = "directory_group", nullable = false)
    @JdbcTypeCode(SqlTypes.TINYINT)
    private int directoryGroup;

    /** 目录排序键：逐码点转换后拼接的 UTF-8 字节，最多 768 字节。 */
    @Column(name = "directory_key", nullable = false, length = 768)
    private byte[] directoryKey;

    /** 原名二进制序，数据库生成列，仅只读映射用于排序复核。 */
    @Column(name = "directory_name_bytes", nullable = false, length = 512,
            insertable = false, updatable = false)
    private byte[] directoryNameBytes;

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

    /** 会员到期日；null 或早于业务当天为普通客户，不保存派生身份。 */
    @Column(name = "membership_expires_on")
    private LocalDate membershipExpiresOn;

    /** 权益已返金额；DECIMAL(18,2)，对外以十进制字符串投影。 */
    @Column(name = "benefits_returned_amount", precision = 18, scale = 2)
    private BigDecimal benefitsReturnedAmount;

    @Column(name = "activity_participation_count", nullable = false)
    private int activityParticipationCount;

    @Column(name = "no_win_count", nullable = false)
    private int noWinCount;

    @Column(name = "source_order_at", columnDefinition = "DATETIME(3)")
    private Instant sourceOrderAt;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected Customer() {
    }

    public Customer(String name, CustomerType customerType) {
        this(name, customerType, null, null, null, null, null, null, 0, 0);
    }

    public Customer(String name, CustomerType customerType, String contactName,
                    String contactPhone, String address, String notes) {
        this(name, customerType, contactName, contactPhone, address, notes,
                null, null, 0, 0);
    }

    public Customer(String name, CustomerType customerType, String contactName,
                    String contactPhone, String address, String notes,
                    LocalDate membershipExpiresOn, BigDecimal benefitsReturnedAmount,
                    int activityParticipationCount, int noWinCount) {
        this.name = name;
        this.customerType = customerType;
        this.contactName = contactName;
        this.contactPhone = contactPhone;
        this.address = address;
        this.notes = notes;
        this.membershipExpiresOn = membershipExpiresOn;
        this.benefitsReturnedAmount = benefitsReturnedAmount;
        this.activityParticipationCount = activityParticipationCount;
        this.noWinCount = noWinCount;
        applyDirectory(name);
    }

    /** 名称变化时与写入同事务重算目录键，确保新建/改名/导入共用同一规则。 */
    private void applyDirectory(String name) {
        CustomerDirectoryKeys.Key key = CustomerDirectoryKeys.of(name);
        this.directoryGroup = key.group();
        this.directoryKey = key.key();
    }

    public Long getId() {
        return id;
    }

    /** 全量替换可写资料；调用方必须先完成字段校验和操作前快照。 */
    public void update(String name, CustomerType customerType, String contactName,
                       String contactPhone, String address, String notes,
                       LocalDate membershipExpiresOn, BigDecimal benefitsReturnedAmount,
                       int activityParticipationCount, int noWinCount) {
        this.name = name;
        this.customerType = customerType;
        this.contactName = contactName;
        this.contactPhone = contactPhone;
        this.address = address;
        this.notes = notes;
        this.membershipExpiresOn = membershipExpiresOn;
        this.benefitsReturnedAmount = benefitsReturnedAmount;
        this.activityParticipationCount = activityParticipationCount;
        this.noWinCount = noWinCount;
        applyDirectory(name);
    }

    public String getName() {
        return name;
    }

    public int getDirectoryGroup() {
        return directoryGroup;
    }

    public byte[] getDirectoryKey() {
        return directoryKey;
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

    public LocalDate getMembershipExpiresOn() {
        return membershipExpiresOn;
    }

    public BigDecimal getBenefitsReturnedAmount() {
        return benefitsReturnedAmount;
    }

    public int getActivityParticipationCount() {
        return activityParticipationCount;
    }

    public int getNoWinCount() {
        return noWinCount;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public Instant getSourceOrderAt() {
        return sourceOrderAt;
    }

    public void applyImport(CustomerType type, String notes, LocalDate expiresOn,
                            BigDecimal returnedAmount, int activityCount, int misses,
                            Instant orderAt) {
        update(name, type, contactName, contactPhone, address, notes,
                expiresOn, returnedAmount, activityCount, misses);
        sourceOrderAt = orderAt;
    }
}
