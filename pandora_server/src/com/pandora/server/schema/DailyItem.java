package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * 用户私有每日事项。
 *
 * <p>表结构见 {@code V42__daily_item.sql}。支持开始与结束时间，不含状态、关联人、
 * 标签或审核字段：每日事项不是任务，不进入任务审核、任务列表或公司可见范围。
 *
 * <p>{@code ownerId} 只存共享用户标识，不加跨模块物理外键。创建时间与更新时间
 * 由服务层用服务端时钟写入，创建后 {@code createdAt} 不变；删除只置 {@code disabled}。
 */
@Entity
@Table(name = "daily_item")
public class DailyItem {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "owner_id", nullable = false, updatable = false)
    private long ownerId;

    @Column(name = "content", nullable = false, length = 200)
    private String content;

    @Column(name = "start_time", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant startTime;

    @Column(name = "end_time", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant endTime;

    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    @Column(name = "disabled", nullable = false)
    private boolean disabled;

    /** JPA 用。业务代码请用 {@link #create}。 */
    protected DailyItem() {
    }

    private DailyItem(long ownerId, String content, Instant startTime, Instant now) {
        this.ownerId = ownerId;
        this.content = content;
        this.startTime = startTime;
        this.endTime = startTime;
        this.createdAt = now;
        this.updatedAt = now;
        this.disabled = false;
    }

    /**
     * 新建一条每日事项。
     *
     * <p>归属只由调用方从认证身份取得；创建与更新时刻取同一次服务端时钟。
     */
    public static DailyItem create(long ownerId, String content, Instant startTime, Instant now) {
        return new DailyItem(ownerId, content, startTime, now);
    }

    /** 修改内容或时间；不改变归属、创建时间和删除标记。 */
    public void edit(String content, Instant startTime, Instant updatedAt) {
        this.content = content;
        this.startTime = startTime;
        this.endTime = startTime;
        this.updatedAt = updatedAt;
    }

    /** 逻辑删除：保留数据行，只置删除标记并刷新更新时间。 */
    public void disable(Instant updatedAt) {
        this.disabled = true;
        this.updatedAt = updatedAt;
    }

    public Long getId() {
        return id;
    }

    public long getOwnerId() {
        return ownerId;
    }

    public String getContent() {
        return content;
    }

    public Instant getStartTime() {
        return startTime;
    }

    public Instant getEndTime() { return endTime; }

    public void setEndTime(Instant endTime) { this.endTime = endTime; }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public boolean isDisabled() {
        return disabled;
    }
}
