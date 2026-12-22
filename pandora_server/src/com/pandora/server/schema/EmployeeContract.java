package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

/**
 * 员工劳动合同的一次签约事实。
 *
 * <p>合同编号不是用户或文件的主键，不假设跨员工全局唯一；附件 Key 非空且唯一。
 * 状态与剩余天数不落库，由 {@code EmployeeContractStatus} 按业务自然日派生。
 * 停用只写一次 {@code disabledAt}，不可恢复；记录与附件永久保留。
 */
@Entity
@Table(name = "employee_contract")
public class EmployeeContract {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "contract_id")
    private Long id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private Long userId;

    @Column(name = "attachment_object_key", nullable = false, updatable = false, length = 255)
    private String attachmentObjectKey;

    @Column(name = "contract_no", nullable = false, length = 64)
    private String contractNo;

    @Column(name = "term_type", nullable = false, length = 16)
    private String termType;

    @Column(name = "signed_on", nullable = false)
    private LocalDate signedOn;

    @Column(name = "starts_on", nullable = false)
    private LocalDate startsOn;

    @Column(name = "ends_on")
    private LocalDate endsOn;

    @Column(name = "salary", nullable = false, precision = 18, scale = 2)
    private BigDecimal salary;


    @Column(name = "disabled_at", columnDefinition = "DATETIME(3)")
    private Instant disabledAt;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected EmployeeContract() {
    }

    public EmployeeContract(long userId, String attachmentObjectKey, String contractNo,
                            String termType, LocalDate signedOn, LocalDate startsOn,
                            LocalDate endsOn, BigDecimal salary) {
        this.userId = userId;
        this.attachmentObjectKey = attachmentObjectKey;
        this.contractNo = contractNo;
        this.termType = termType;
        this.signedOn = signedOn;
        this.startsOn = startsOn;
        this.endsOn = endsOn;
        this.salary = salary;
    }

    /** 首次停用时刻；重复停用不覆盖。 */
    public void disable(Instant at) {
        if (disabledAt == null) {
            disabledAt = at;
        }
    }

    public Long getId() {
        return id;
    }

    public Long getUserId() {
        return userId;
    }

    public String getAttachmentObjectKey() {
        return attachmentObjectKey;
    }

    public String getContractNo() {
        return contractNo;
    }

    public String getTermType() {
        return termType;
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

    public BigDecimal getSalary() {
        return salary;
    }

    public Instant getDisabledAt() {
        return disabledAt;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
