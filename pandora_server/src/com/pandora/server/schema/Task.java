package com.pandora.server.schema;

import com.pandora.server.repositories.TaskRepository.TaskRepository;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * 任务。
 *
 * <p>字段集合即表结构（{@code V16__task.sql}）。三处<b>刻意缺席</b>：
 * <ul>
 *   <li><b>来源</b> —— 由「创建者是谁」与「当前用户是谁」派生，不是任务的固有属性。
 *       同一条上级派发的任务，对下级是「公司」、对上级本人是「个人」，
 *       一列数据无法同时是这两个值。</li>
 *   <li><b>进度</b> —— 进度以状态表达，不换算百分比。</li>
 *   <li><b>优先级</b> —— 该概念与字段已废除。</li>
 * </ul>
 *
 * <p>可写字段只有名称、详情与起止时间。状态、完成时间、创建者与创建时间
 * <b>没有公开写入器</b>：状态只经
 * {@code TaskRepository#updateStatusIfCurrent} 的条件更新流转，完成时间随之写入，
 * 创建时间是不可变生命周期元数据。把这几条从类型上挡住，比在注释里写「不要改」可靠。
 *
 * <p>见 openspec/specs/backend--task/spec.md 与
 * openspec/specs/standard--backend-data-model-common/spec.md。
 */
@Entity
@Table(name = "task")
public class Task {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "name", nullable = false, length = 200)
    private String name;

    @Column(name = "detail", columnDefinition = "TEXT")
    private String detail;

    @Column(name = "creator_id", nullable = false, updatable = false)
    private Long creatorId;

    /** 任务创建时固定的所属部门；创建后不可由人工或普通编辑改写。 */
    @Column(name = "department_id", nullable = false, updatable = false)
    private Integer departmentId;

    /** 当前任务负责人；只由创建初始或未完成且未归档任务的系统顺延改写。 */
    @Column(name = "responsible_user_id", nullable = false)
    private Long responsibleUserId;

    @Column(name = "start_time", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant startTime;

    @Column(name = "end_time", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant endTime;

    @Column(nullable=false) private long notificationRevision;
    private Long activeRequestNotificationId;
    public long getNotificationRevision() { return notificationRevision; }
    public long nextNotificationRevision() { return ++notificationRevision; }
    public Long getActiveRequestNotificationId() { return activeRequestNotificationId; }
    public void setActiveRequestNotificationId(Long id) { activeRequestNotificationId=id; }

    /**
     * 对外截止时刻的排序键（{@code V36__task_effective_end_time.sql}）。
     *
     * <p>全天任务为结束业务日 {@code 23:59:59.999}，其余等于 {@link #endTime}。
     * 列表、首页与个人关联都在 SQL 内排序与分页，排序发生在读取装配之前，因此
     * 「对外截止」必须落在可比较的列上，不能取回后再按装配值重排。
     */
    @Column(name = "effective_end_time", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant effectiveEndTime;

    @Column(name = "completed_time", columnDefinition = "DATETIME(3)")
    private Instant completedTime;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private TaskStatus status;

    /**
     * 全天任务标记（{@code V35__task_all_day.sql}）。
     *
     * <p>它只表示「用户把任务标记为全天」，不参与是否已完成的判定。时刻列仍保存
     * 客户端提交的原始值；按业务日覆盖整天的换算发生在读取装配，不写回这里。
     */
    @Column(name = "all_day", nullable = false)
    private boolean allDay;

    /** 不可变生命周期元数据：首次持久化时由服务端时钟写入，此后不因编辑或改状态而变。 */
    @Column(name = "created_time", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdTime;

    /** JPA 用。业务代码请用 {@link #create}。 */
    protected Task() {
    }

    private Task(String name, String detail, Long creatorId,
                 Integer departmentId, Long responsibleUserId,
                 Instant startTime, Instant endTime,
                 TaskStatus status, Instant createdTime, boolean allDay) {
        this.name = name;
        this.detail = detail;
        this.creatorId = creatorId;
        this.departmentId = departmentId;
        this.responsibleUserId = responsibleUserId;
        this.startTime = startTime;
        this.endTime = endTime;
        // 默认与原始截止一致；服务层在 allDay 时改写为业务日末尾。
        this.effectiveEndTime = endTime;
        this.status = status;
        this.createdTime = createdTime;
        this.allDay = allDay;
        this.completedTime = null;
    }

    /**
     * 新建一条任务。
     *
     * <p>状态由调用方按创建者当前职位判定后给出 —— 那是一次业务判定，不属于数据形状。
     * 完成时间一律为 {@code null}：新建的任务不可能已经完成。
     */
    public static Task create(String name, String detail, Long creatorId,
                              Integer departmentId, Long responsibleUserId,
                              Instant startTime, Instant endTime,
                              TaskStatus status, Instant createdTime) {
        return create(name, detail, creatorId, departmentId, responsibleUserId,
                startTime, endTime, status, createdTime, false);
    }

    /**
     * 新建一条任务，并带上全天标记。
     *
     * <p>标记只表示用户的选择；时刻仍按调用方给出的原始值保存。
     */
    public static Task create(String name, String detail, Long creatorId,
                              Integer departmentId, Long responsibleUserId,
                              Instant startTime, Instant endTime,
                              TaskStatus status, Instant createdTime, boolean allDay) {
        return new Task(name, detail, creatorId, departmentId, responsibleUserId,
                startTime, endTime, status, createdTime, allDay);
    }

    /** 修改名称、详情与起止时间，保持既有全天标记。状态变更不走这里。 */
    public void edit(String name, String detail, Instant startTime, Instant endTime) {
        this.name = name;
        this.detail = detail;
        this.startTime = startTime;
        this.endTime = endTime;
        // 先按非全天对齐；服务层随后用业务日末尾覆盖全天任务。
        this.effectiveEndTime = endTime;
    }

    /**
     * 写入对外截止排序键。只应由服务层按业务时区换算后调用，
     * 避免实体自己去猜时区。
     */
    public void applyEffectiveEndTime(Instant value) {
        this.effectiveEndTime = value;
    }

    /** 修改名称、详情、起止时间与全天标记。状态变更不走这里。 */
    public void edit(String name, String detail, Instant startTime, Instant endTime, boolean allDay) {
        edit(name, detail, startTime, endTime);
        this.allDay = allDay;
    }

    public Long getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getDetail() {
        return detail;
    }

    public Long getCreatorId() {
        return creatorId;
    }

    public Integer getDepartmentId() {
        return departmentId;
    }

    public Long getResponsibleUserId() {
        return responsibleUserId;
    }

    public Instant getStartTime() {
        return startTime;
    }

    public Instant getEndTime() {
        return endTime;
    }

    /** 排序用的对外截止时刻；读取响应用的起止仍由读取装配换算。 */
    public Instant getEffectiveEndTime() {
        return effectiveEndTime;
    }

    public Instant getCompletedTime() {
        return completedTime;
    }

    public TaskStatus getStatus() {
        return status;
    }

    /** 是否全天任务；换算成「覆盖整天」的起止发生在读取装配，不在这里。 */
    public boolean isAllDay() {
        return allDay;
    }

    public Instant getCreatedTime() {
        return createdTime;
    }
}
