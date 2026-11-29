package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

import java.time.Instant;

/**
 * 任务—客户关系：一条关系只对应一个任务与一个客户。
 *
 * <p>同一对标识只有一行；解绑只写 {@code disabled_at}，重新绑定复用原行并刷新
 * {@code bound_by}/{@code bound_at}。本实体没有业务删除方法。
 */
@Entity
@Table(name = "customer_task",
        uniqueConstraints = @UniqueConstraint(name = "uk_customer_task_pair",
                columnNames = {"customer_id", "task_id"}))
public class CustomerTask {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "customer_id", nullable = false, updatable = false)
    private Long customerId;

    @Column(name = "task_id", nullable = false, updatable = false)
    private Long taskId;

    @Column(name = "bound_by", nullable = false)
    private Long boundBy;

    @Column(name = "bound_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant boundAt;

    @Column(name = "disabled_at", columnDefinition = "DATETIME(3)")
    private Instant disabledAt;

    protected CustomerTask() {
    }

    public CustomerTask(long customerId, long taskId, long boundBy, Instant boundAt) {
        this.customerId = customerId;
        this.taskId = taskId;
        this.boundBy = boundBy;
        this.boundAt = boundAt;
    }

    /** 解绑：只记录失效时刻，不删除关系行。 */
    public void disable(Instant disabledAt) {
        this.disabledAt = disabledAt;
    }

    public boolean isActive() {
        return disabledAt == null;
    }

    public Long getId() {
        return id;
    }

    public Long getCustomerId() {
        return customerId;
    }

    public Long getTaskId() {
        return taskId;
    }

    public Long getBoundBy() {
        return boundBy;
    }

    public Instant getBoundAt() {
        return boundAt;
    }

    public Instant getDisabledAt() {
        return disabledAt;
    }
}