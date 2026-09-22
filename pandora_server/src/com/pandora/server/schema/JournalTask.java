package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.Objects;

/**
 * 「日志 — 任务」引用关联 —— <b>多对多</b>：一条日志可引用多项任务，
 * 一项任务可被多条日志引用。
 *
 * <p>它记的是用户的<b>动作</b>：在日志里引用（@）一项已有任务，把它拉进
 * 当天这条日志。这与 {@link JournalEntry} 不是一回事 —— 日志条是模型拆解
 * 的<b>结果</b>，引用的任务未必会被模型提到。两者分工：
 *
 * <ul>
 *   <li>本表 —— 用户把哪些任务拉进了这条日志</li>
 *   <li>{@link JournalEntry} —— 这条日志被拆出了哪些条、每条挂在哪个任务下</li>
 * </ul>
 *
 * <p>故日志页的「引用任务」读<b>本表</b>，不由日志条反推：反推的话，用户
 * 勾了而模型没提到的任务会在重进这条日志时凭空消失，编辑时勾的也一并丢失。
 *
 * <p>解除引用（编辑时勾掉）表达为置 {@link RecordStatus#DISABLED}，
 * 记录仍在表里 —— 见 {@code data-model} 的「所有实体只做逻辑删除」。
 */
@Entity
@Table(name = "journal_task")
@IdClass(JournalTask.Key.class)
public class JournalTask {

    @Id
    @Column(name = "journal_id", nullable = false)
    private Long journalId;

    @Id
    @Column(name = "task_id", nullable = false)
    private Long taskId;

    @Column(name = "record_status", nullable = false, length = 16)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    public JournalTask() {
    }

    public JournalTask(Long journalId, Long taskId) {
        this.journalId = journalId;
        this.taskId = taskId;
    }

    public Long getJournalId() {
        return journalId;
    }

    public void setJournalId(Long journalId) {
        this.journalId = journalId;
    }

    public Long getTaskId() {
        return taskId;
    }

    public void setTaskId(Long taskId) {
        this.taskId = taskId;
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

    public static class Key implements Serializable {

        private Long journalId;
        private Long taskId;

        public Key() {
        }

        public Key(Long journalId, Long taskId) {
            this.journalId = journalId;
            this.taskId = taskId;
        }

        public Long getJournalId() {
            return journalId;
        }

        public void setJournalId(Long journalId) {
            this.journalId = journalId;
        }

        public Long getTaskId() {
            return taskId;
        }

        public void setTaskId(Long taskId) {
            this.taskId = taskId;
        }

        @Override
        public boolean equals(Object o) {
            if (this == o) {
                return true;
            }
            if (!(o instanceof Key key)) {
                return false;
            }
            return Objects.equals(journalId, key.journalId) && Objects.equals(taskId, key.taskId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(journalId, taskId);
        }
    }
}
