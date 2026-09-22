package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * 任务。
 *
 * <p><b>表里没有「来源」列</b>，也没有「进度」列 —— 两个都是刻意的：
 *
 * <ul>
 *   <li>来源由「创建者是谁」与「当前用户是谁」算出。同一条上级派发的任务，
 *       对下级是「公司」、对上级本人是「个人」，一列数据无法同时是两个值。
 *       见 {@code design.md} D7。</li>
 *   <li>进度由挂在该任务下的日志条解析得出，不是任务自身的属性。</li>
 * </ul>
 *
 * <p>「完成」是动作不是状态：标记完成即把 {@link #status} 置为已关闭，
 * 并记下 {@link #finishedAt}。
 */
@Entity
@Table(name = "task")
public class Task {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 200)
    private String name;

    @Column(columnDefinition = "TEXT")
    private String detail;

    @Column(nullable = false, length = 8)
    private TaskPriority priority;

    /** 创建者。「来源」判定与「标记完成」的资格都看它。 */
    @Column(name = "creator_id", nullable = false)
    private Long creatorId;

    @Column(name = "start_time")
    private LocalDateTime startTime;

    /** 结束时间，即截止时间。 */
    @Column(name = "end_time")
    private LocalDateTime endTime;

    /** 转为已关闭的时刻。进行中的任务为 null。 */
    @Column(name = "finished_at")
    private LocalDateTime finishedAt;

    @Column(nullable = false, length = 16)
    private TaskStatus status = TaskStatus.IN_PROGRESS;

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

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getDetail() {
        return detail;
    }

    public void setDetail(String detail) {
        this.detail = detail;
    }

    public TaskPriority getPriority() {
        return priority;
    }

    public void setPriority(TaskPriority priority) {
        this.priority = priority;
    }

    public Long getCreatorId() {
        return creatorId;
    }

    public void setCreatorId(Long creatorId) {
        this.creatorId = creatorId;
    }

    public LocalDateTime getStartTime() {
        return startTime;
    }

    public void setStartTime(LocalDateTime startTime) {
        this.startTime = startTime;
    }

    public LocalDateTime getEndTime() {
        return endTime;
    }

    public void setEndTime(LocalDateTime endTime) {
        this.endTime = endTime;
    }

    public LocalDateTime getFinishedAt() {
        return finishedAt;
    }

    public void setFinishedAt(LocalDateTime finishedAt) {
        this.finishedAt = finishedAt;
    }

    public TaskStatus getStatus() {
        return status;
    }

    public void setStatus(TaskStatus status) {
        this.status = status;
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
