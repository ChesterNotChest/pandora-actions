package com.pandora.server.requests;

import com.pandora.server.schema.TaskStatus;

import java.time.Instant;
import java.util.List;

/**
 * 任务详情：单对象读取的形状。
 *
 * <p>比摘要多出的是该场景真正需要的说明性内容：详情正文、开始时间、完成时间、创建时间
 * 与关联人标识。「进度」在这里<b>没有独立字段</b> —— 它由 {@code status} 表达，
 * 不换算百分比。详情页的进度区域直接呈现同一个真实状态，不为它另设一个可能矛盾的数字。
 *
 * <p>不含优先级与紧急程度：两者的概念与字段已废除，也不由其它数据推导出替代取值。
 *
 * <p>{@code source} 是相对<b>发起本次读取的用户</b>算出的判定，因此同一条任务对不同
 * 用户可以得到不同取值 —— 这正是它不能是存储列的原因。
 *
 * <p>{@code assigneeIds} 只含用户标识，不含姓名：姓名由用户模块的读取接口提供，
 * 不在关系模块里复制一份可能过期的副本。关联人不等于创建者，也不自动成为审核人。
 *
 * <p>见 openspec/specs/backend--task/spec.md、openspec/specs/backend--task-user/spec.md
 * 与 openspec/specs/frontend--field-task-detail/spec.md。
 */
public record TaskDetailResponse(
        long id,
        String name,
        String detail,
        TaskStatus status,
        TaskSource source,
        long creatorId,
        Instant startTime,
        Instant endTime,
        Instant completedTime,
        Instant createdTime,
        List<Long> assigneeIds,
        List<TagView> tags
) {
    public TaskDetailResponse(long id, String name, String detail, TaskStatus status, TaskSource source,
                              long creatorId, Instant startTime, Instant endTime, Instant completedTime,
                              Instant createdTime, List<Long> assigneeIds) {
        this(id, name, detail, status, source, creatorId, startTime, endTime, completedTime,
                createdTime, assigneeIds, List.of());
    }
}
