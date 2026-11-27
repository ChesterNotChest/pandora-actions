package com.pandora.server.requests;

import com.pandora.server.services.TaskModule.TaskTimes;

import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;

import java.time.Instant;

/**
 * 任务摘要：集合读取的条目形状。
 *
 * <p>字段按「在列表里识别并选择一项任务」这一场景选取：标识、名称、状态、
 * 创建者与截止时间足够用户决定点哪一条；任务详情不塞进摘要，但也不为「列表不得含详情」
 * 而砍到认不出来。
 *
 * <p>{@code status} 直接用 {@code schema} 的状态枚举：状态取值集合是<b>两端共用的
 * 取值合同</b>，不是可自由裁剪的展示字段，另立一份同义枚举只会制造两个真相。
 * 判据是「它是否随表结构变」—— 状态取值变更是需求变更，不是表结构变更。
 *
 * <p>不含关联人：摘要是为识别与选择服务的；关联人属于详情场景。
 *
 * <p>见 openspec/specs/standard--api-read-pattern/spec.md 与
 * openspec/specs/backend--task/spec.md。
 */
public record TaskSummaryResponse(
        long id,
        String name,
        TaskStatus status,
        long creatorId,
        Instant startTime,
        Instant endTime,
        Instant createdTime,
        java.util.List<TagView> tags,
        boolean pinned,
        Integer departmentId,
        long responsibleUserId
) {
    public TaskSummaryResponse(long id, String name, TaskStatus status, long creatorId,
                               Instant startTime, Instant endTime, Instant createdTime,
                               java.util.List<TagView> tags, Integer departmentId,
                               long responsibleUserId) {
        this(id, name, status, creatorId, startTime, endTime, createdTime, tags, false,
                departmentId, responsibleUserId);
    }

    public TaskSummaryResponse withPinned(boolean value) {
        return new TaskSummaryResponse(id, name, status, creatorId, startTime, endTime, createdTime,
                tags, value, departmentId, responsibleUserId);
    }

    public TaskSummaryResponse(long id, String name, TaskStatus status,
                               long creatorId, Instant startTime, Instant endTime, Instant createdTime,
                               Integer departmentId, long responsibleUserId) {
        this(id, name, status, creatorId, startTime, endTime, createdTime, java.util.List.of(),
                departmentId, responsibleUserId);
    }

    /**
     * 从投影装配摘要，时刻由调用方按业务日归整后给出。
     *
     * <p>读取路径必须用这个重载：全天任务的时刻要在装配前按业务日归整
     * （{@code TaskTimes}），摘要形状本身不带全天标记 —— 列表与日历按归整后的
     * 时刻即可正确呈现。
     */
    public static TaskSummaryResponse of(TaskListRow task, Instant startTime, Instant endTime) {
        return new TaskSummaryResponse(task.id(), task.name(), task.status(),
                task.creatorId(), startTime, endTime, task.createdTime(),
                task.departmentId(), task.responsibleUserId());
    }

    public static TaskSummaryResponse of(Task task, Instant startTime, Instant endTime) {
        return of(TaskListRow.of(task), startTime, endTime);
    }
}
