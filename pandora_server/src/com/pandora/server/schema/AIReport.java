package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.LocalDate;
import java.time.Instant;
import com.pandora.server.services.AIReportModule.AiSchemas;

/**
 * AI 分析报告。以「持有者 + 报告日期」为唯一粒度，一天一份。
 *
 * <p>对应 {@code ai_report} 表。当天为空则新建、已有则编辑，
 * <b>更新保留主键与持有者</b>，不产生第二份。
 *
 * <p>{@code reportContent} 是外部模型返回的完整 JSON，键取自固定集合
 * （画像、近期建议、职业规划建议），集合外的键一律拒绝写入 ——
 * 校验在 {@code AiSchemas}，写入是整体替换，不做部分更新。
 *
 * <p>{@code sourceDigest} 记下这份报告对应的是哪一版日志原文（内容的
 * SHA-256）。它是「这份报告由哪份原文生成」的唯一落点，写入时与日志表
 * 当前内容比对，过时的结果不覆盖新原文对应的报告。
 *
 * <p>报告只能由系统在日志保存后自动生成。用户的直接增改被权限矩阵
 * 的 {@code stp:edit:airp} 拦截 —— 拦截发生在接口层，不在本类。
 */
@Entity
@Table(name = "ai_report")
public class AIReport {

    /** 自增主键。 */
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "report_id")
    private Long id;

    /** 被分析用户。 */
    @Column(name = "holder_id", nullable = false)
    private Long holderId;

    /** 报告日期。与持有者共同构成唯一键。 */
    @Column(name = "report_date", nullable = false)
    private LocalDate reportDate;

    /** 固定键 JSON 内容：portrait / recentAdvice / careerAdvice。 */
    @Column(name = "report_content", nullable = false, columnDefinition = "json")
    private String reportContent;

    /** 本份报告对应的日志原文摘要；用于挡掉过时结果。 */
    @Column(name = "source_digest", length = 64)
    private String sourceDigest;

    /** 逻辑删除标记。 */
    @Column(name = "status", nullable = false)
    private AccountStatus status = AccountStatus.ENABLED;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected AIReport() {
        // JPA 需要无参构造。
    }

    /**
     * 建立一份报告。
     *
     * @param holderId      被分析用户
     * @param reportDate    报告日期
     * @param reportContent 已通过固定键校验的 JSON 内容
     * @param sourceDigest  对应原文的内容摘要
     */
    public AIReport(Long holderId, LocalDate reportDate, String reportContent, String sourceDigest) {
        this.holderId = holderId;
        this.reportDate = reportDate;
        this.reportContent = reportContent;
        this.sourceDigest = sourceDigest;
        this.status = AccountStatus.ENABLED;
    }

    /** 用新一版内容整体替换，保留主键与持有者。 */
    public void replaceContent(String reportContent, String sourceDigest) {
        this.reportContent = reportContent;
        this.sourceDigest = sourceDigest;
        this.status = AccountStatus.ENABLED;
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

    public String getReportContent() {
        return reportContent;
    }

    public String getSourceDigest() {
        return sourceDigest;
    }

    public AccountStatus getStatus() {
        return status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
