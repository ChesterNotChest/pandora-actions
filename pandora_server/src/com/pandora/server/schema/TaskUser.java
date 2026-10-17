package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

/**
 * 任务—用户关系：一条「任务 — 关联人」关系，以及该关系上的个人展示顺序。
 *
 * <p>字段集合即表结构（{@code V17__task_user.sql}）。三处刻意如此：
 * <ul>
 *   <li><b>没有创建时间</b> —— 本表不按创建时间排序或追溯起点，
 *       {@code standard--backend-data-model-common} 不为此强制加列。</li>
 *   <li><b>只存两端的标识</b> —— 用户与任务的属性各自留在它们的表里；
 *       关联行不是两端的副本，跨模块引用也不加外键。</li>
 *   <li><b>{@code displayOrder} 可空</b> —— 空表示未入选个人十大任务，
 *       非空即 1..10 的顺序；它不是任务优先级，也不是任务字段。</li>
 * </ul>
 *
 * <p>移除关系只置 {@link #disable()}，重新关联时用 {@link #enable()} 复活同一行：
 * 「同一对标识只有一条关系」因此在物理上也成立。本实体<b>没有</b>删除或清空标识的方法。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md。
 */
@Entity
@Table(name = "task_user",
        uniqueConstraints = {
                @UniqueConstraint(name = "uk_task_user_pair", columnNames = {"task_id", "user_id"}),
                @UniqueConstraint(name = "uk_task_user_display_order",
                        columnNames = {"user_id", "display_order"})
        })
public class TaskUser {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "task_id", nullable = false, updatable = false)
    private Long taskId;

    @Column(name = "user_id", nullable = false, updatable = false)
    private Long userId;

    @Column(name = "display_order")
    private Integer displayOrder;

    /** 逻辑删除标记。移除关系即置 true，重新关联即置回 false。 */
    @Column(name = "disabled", nullable = false)
    private boolean disabled;

    /** JPA 用。业务代码请用 {@link #create}。 */
    protected TaskUser() {
    }

    private TaskUser(long taskId, long userId) {
        this.taskId = taskId;
        this.userId = userId;
        this.displayOrder = null;
        this.disabled = false;
    }

    /** 新建一条有效关联。展示顺序一开始为空，入选名单是之后的一次独立写入。 */
    public static TaskUser create(long taskId, long userId) {
        return new TaskUser(taskId, userId);
    }

    /** 重新关联一条已失效的关系。旧的展示顺序在失效时已清空，不会随之复活。 */
    public void enable() {
        this.disabled = false;
    }

    /**
     * 移除关联：只置失效，并**在同一对象上**清空展示顺序。
     *
     * <p>两件事写在同一个方法里，是为了让「关联失效必须同时清空展示顺序」无法只做一半 ——
     * 分两个方法就总有调用方只调一个。
     */
    public void disable() {
        this.disabled = true;
        this.displayOrder = null;
    }

    /**
     * 设置个人展示顺序。
     *
     * <p>取值 1..10 由服务层校验，并由 {@code V17__task_user.sql} 的 CHECK 约束兜底；
     * 本方法不再重复一份业务规则，只负责写入这一列。
     */
    public void showAt(int displayOrder) {
        this.displayOrder = displayOrder;
    }

    /** 取消展示：只清空展示顺序，关联事实保持不变。 */
    public void hide() {
        this.displayOrder = null;
    }

    public Long getId() {
        return id;
    }

    public Long getTaskId() {
        return taskId;
    }

    public Long getUserId() {
        return userId;
    }

    public Integer getDisplayOrder() {
        return displayOrder;
    }

    public boolean isDisabled() {
        return disabled;
    }
}
