package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 个人日志 —— 用户写下的<b>原文</b>。
 *
 * <p>「日志」一词在本系统里只指个人日志（Journal，亦称「个人面板」），
 * <b>不指程序运行日志</b>；程序运行日志使用其它命名，不与之混用。
 *
 * <p>以「人 + 日期」为唯一维度，每人每天至多一条，由
 * {@code uk_journal_user_date} 保证。
 *
 * <p>与 {@link JournalEntry} 是两级粒度：日志承载原文，日志条是它被大模型
 * 拆解出的原子构成。见 {@code design.md} D1。
 */
@Entity
@Table(name = "journal")
public class Journal {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "user_id", nullable = false)
    private Long userId;

    @Column(name = "log_date", nullable = false)
    private LocalDate logDate;

    /** 当天的工作。 */
    @Column(name = "content_today", columnDefinition = "TEXT")
    private String contentToday;

    /** 未来的计划。 */
    @Column(name = "content_plan", columnDefinition = "TEXT")
    private String contentPlan;

    @Column(name = "record_status", nullable = false, length = 16)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getUserId() {
        return userId;
    }

    public void setUserId(Long userId) {
        this.userId = userId;
    }

    public LocalDate getLogDate() {
        return logDate;
    }

    public void setLogDate(LocalDate logDate) {
        this.logDate = logDate;
    }

    public String getContentToday() {
        return contentToday;
    }

    public void setContentToday(String contentToday) {
        this.contentToday = contentToday;
    }

    public String getContentPlan() {
        return contentPlan;
    }

    public void setContentPlan(String contentPlan) {
        this.contentPlan = contentPlan;
    }

    public RecordStatus getRecordStatus() {
        return recordStatus;
    }

    public void setRecordStatus(RecordStatus recordStatus) {
        this.recordStatus = recordStatus;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(LocalDateTime updatedAt) {
        this.updatedAt = updatedAt;
    }
}
