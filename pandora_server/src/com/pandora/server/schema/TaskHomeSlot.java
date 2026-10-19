package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** 固定十个配置槽位；displayed 是业务显示开关，disabled 表示槽位为空。 */
@Entity
@Table(name = "task_home_slot")
public class TaskHomeSlot {
    @Id
    private Integer position;
    @Column(name = "task_id")
    private Long taskId;
    @Column(nullable = false)
    private boolean displayed;
    @Column(nullable = false)
    private boolean disabled;

    protected TaskHomeSlot() {}

    public Long getTaskId() { return taskId; }
    public boolean isDisplayed() { return displayed; }
    public boolean isDisabled() { return disabled; }
    public void assign(Long taskId, boolean displayed) {
        this.taskId = taskId;
        this.displayed = taskId != null && displayed;
        this.disabled = taskId == null;
    }
}
