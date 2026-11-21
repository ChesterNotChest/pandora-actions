package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.Immutable;

/**
 * V24 历史任务主页根的单行只读事实。
 *
 * <p>该表仍存在于当前迁移链；本映射只完整映射实际列，不恢复任务主页路由、
 * 自动工作或写入能力。业务代码不得通过本实体绕过 Task 普通/归档 getter。
 */
@Entity
@Immutable
@Table(name = "task_home")
public class TaskHome {

    @Id
    @Column(name = "id", nullable = false)
    private Long id;

    @Column(name = "revision", nullable = false)
    private long revision;

    @Column(name = "disabled", nullable = false)
    private boolean disabled;

    protected TaskHome() {
    }

    public Long getId() {
        return id;
    }

    public long getRevision() {
        return revision;
    }

    public boolean isDisabled() {
        return disabled;
    }
}
