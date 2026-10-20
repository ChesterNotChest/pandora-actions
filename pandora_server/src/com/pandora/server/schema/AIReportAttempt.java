package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDate;
import java.time.Instant;

/** 持有者与业务日期维度的最近一次报告生成尝试。 */
@Entity
@Table(name = "ai_report_attempt")
public class AIReportAttempt {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "attempt_id")
    private Long id;

    @Column(name = "holder_id", nullable = false)
    private Long holderId;

    @Column(name = "report_date", nullable = false)
    private LocalDate reportDate;

    @Column(name = "attempt_token", nullable = false, length = 36)
    private String attemptToken;

    @Column(name = "outcome", nullable = false, length = 16)
    private String outcome;

    @Column(name = "failure_reason", length = 500)
    private String failureReason;

    @Column(name = "attempted_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant attemptedAt;

    @Column(name = "completed_at", columnDefinition = "DATETIME(3)")
    private Instant completedAt;

    @Column(name = "disabled", nullable = false)
    private boolean disabled;

    protected AIReportAttempt() {
        // JPA 需要无参构造。
    }

    /** 供不经原生 SQL 的仓储替身建立一条进行中尝试。 */
    public AIReportAttempt(Long holderId, LocalDate reportDate, String attemptToken) {
        this.holderId = holderId;
        this.reportDate = reportDate;
        this.attemptToken = attemptToken;
        this.outcome = "IN_PROGRESS";
        this.attemptedAt = Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        this.disabled = false;
    }

    public Long getId() {
        return id;
    }

    public Long getHolderId() {
        return holderId;
    }

    public LocalDate getReportDate() {
        return reportDate;
    }

    public String getAttemptToken() {
        return attemptToken;
    }

    public String getOutcome() {
        return outcome;
    }

    public String getFailureReason() {
        return failureReason;
    }

    public Instant getAttemptedAt() {
        return attemptedAt;
    }

    public Instant getCompletedAt() {
        return completedAt;
    }

    public boolean isDisabled() {
        return disabled;
    }
}
