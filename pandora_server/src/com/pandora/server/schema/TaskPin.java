package com.pandora.server.schema;

import jakarta.persistence.*;

/** 个人列表偏好，与任务关联和十大任务顺序独立。 */
@Entity
@Table(name = "task_pin", uniqueConstraints = @UniqueConstraint(
        name = "uk_task_pin_pair", columnNames = {"user_id", "task_id"}))
public class TaskPin {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "user_id", nullable = false, updatable = false)
    private Long userId;
    @Column(name = "task_id", nullable = false, updatable = false)
    private Long taskId;
    @Column(nullable = false)
    private boolean disabled;

    protected TaskPin() { }
    public static TaskPin create(long userId, long taskId) {
        TaskPin pin = new TaskPin(); pin.userId = userId; pin.taskId = taskId;
        return pin;
    }
    public void setPinned(boolean pinned) { disabled = !pinned; }
    public Long getUserId() { return userId; }
    public Long getTaskId() { return taskId; }
    public boolean isDisabled() { return disabled; }
}
