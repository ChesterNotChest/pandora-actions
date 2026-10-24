package com.pandora.server.requests;

import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;

import java.time.Instant;

/**
 * 任务摘要：集合读取的条目形状。
 *
 * <p>字段按「在列表里识别并选择一项任务」这一场景选取：标识、名称、状态、来源
 * 与截止时间足够用户决定点哪一条；任务详情不塞进摘要，但也不为「列表不得含详情」
 * 而砍到认不出来。
 *
 * <p>{@code status} 直接用 {@code schema} 的状态枚举：状态取值集合是<b>两端共用的
 * 取值合同</b>，不是可自由裁剪的展示字段，另立一份同义枚举只会制造两个真相。
 * 判据是「它是否随表结构变」—— 状态取值变更是需求变更，不是表结构变更。
 *
 * <p>不含关联人：摘要是为识别与选择服务的；关联人属于详情场景。
 *
 * <p>见 openspec/specs/standard--api-read-pattern/spec.md。
 */
public record TaskSummaryResponse(
        long id,
        String name,
        TaskStatus status,
        TaskSource source,
        long creatorId,
        Instant startTime,
        Instant endTime,
        Instant createdTime,
        java.util.List<TagView> tags
) {
    public TaskSummaryResponse(long id, String name, TaskStatus status, TaskSource source,
                               long creatorId, Instant startTime, Instant endTime, Instant createdTime) {
        this(id, name, status, source, creatorId, startTime, endTime, createdTime, java.util.List.of());
    }
    public TaskSummaryResponse(long id, String name, TaskStatus status, TaskSource source,
                               long creatorId, Instant startTime, Instant endTime) {
        this(id, name, status, source, creatorId, startTime, endTime, null);
    }

    /**
     * 从任务实体装配摘要，来源相对<b>查看者</b>派生。
     *
     * <p>这条派生只写在这里：任务集合读取与「本人关联任务」读取都返回同一形状，
     * 两处各写一遍 `creatorId == viewerId` 后，来源的判定就有了两个版本。
     */
    public static TaskSummaryResponse of(TaskListRow task, long viewerId) {
        return of(task, viewerId, task.startTime(), task.endTime());
    }

    /**
     * 从投影装配摘要，时刻由调用方给出。
     *
     * <p>读取路径必须用这个重载：全天任务的时刻要在装配前按业务日归整
     * （{@code TaskTimes}），摘要形状本身不带全天标记 —— 列表与日历按归整后的
     * 时刻即可正确呈现。
     */
    public static TaskSummaryResponse of(TaskListRow task, long viewerId,
                                         Instant startTime, Instant endTime) {
        return new TaskSummaryResponse(task.id(), task.name(), task.status(),
                task.creatorId() != null && task.creatorId() == viewerId
                        ? TaskSource.PERSONAL : TaskSource.COMPANY,
                task.creatorId(), startTime, endTime, task.createdTime());
    }

    public static TaskSummaryResponse of(Task task, long viewerId) {
        return of(TaskListRow.of(task), viewerId);
    }

    /** 实体装配 + 显式时刻；读取路径用它传入按全天标记归整后的起止。 */
    public static TaskSummaryResponse of(Task task, long viewerId,
                                         Instant startTime, Instant endTime) {
        return of(TaskListRow.of(task), viewerId, startTime, endTime);
    }
}
