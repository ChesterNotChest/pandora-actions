package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.Immutable;

/**
 * V24 历史任务主页槽位的只读事实。
 *
 * <p>{@code task_id} 只作为可空标识读取，不映射 Task 实体，因此槽位不能绕过
 * Task 普通/归档 getter 取任务内容。该表仍存在于当前迁移链；本映射不恢复旧
 * 主页业务、写入或自动工作。
 */
@Entity
@Immutable
@Table(name = "task_home_slot")
public class TaskHomeSlot {

    @Id
    @Column(name = "position", nullable = false)
    private Integer position;

    @Column(name = "task_id")
    private Long taskId;

    @Column(name = "displayed", nullable = false)
    private boolean displayed;

    @Column(name = "disabled", nullable = false)
    private boolean disabled;

    protected TaskHomeSlot() {
    }

    public Integer getPosition() {
        return position;
    }

    public Long getTaskId() {
        return taskId;
    }

    public boolean isDisplayed() {
        return displayed;
    }

    public boolean isDisabled() {
        return disabled;
    }
}
