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
 * <p>{@code assigneeIds} 只含用户标识，不含姓名：姓名由用户模块的读取接口提供，
 * 不在关系模块里复制一份可能过期的副本。关联人不等于创建者，也不自动成为审核人。
 *
 * <p>{@code reviewEligible} 是相对<b>当前查看者</b>实时计算的审核入口投影：只有
 * 待审核/待验收、非本人且通过统一下级审核资格判定时为 true。它只用于收窄界面动作，
 * 不是审核授权；审核写入仍会重新校验。已完成、进行中、已驳回与本人一律 false。
 *
 * <p>见 openspec/specs/backend--task/spec.md、openspec/specs/backend--task-user/spec.md
 * 与 openspec/specs/frontend--field-task-detail/spec.md。
 */
public record TaskDetailResponse(
        long id,
        String name,
        String detail,
        TaskStatus status,
        long creatorId,
        Integer departmentId,
        long responsibleUserId,
        Instant startTime,
        Instant endTime,
        Instant completedTime,
        Instant createdTime,
        List<Long> assigneeIds,
        List<TagView> tags,

        /**
         * 是否全天任务。
         *
         * <p>为 {@code true} 时，{@code startTime} / {@code endTime} 已按业务日
         * 归整为覆盖整天的值（开始日 00:00:00.000、结束日 23:59:59.999）；
         * 客户端据此隐藏时分。存储中的原始时刻不受影响。
         */
        boolean allDay,
        boolean reviewEligible,
        HandoverView handoverRequest
) {
    public record HandoverView(long id, long targetResponsibleUserId, boolean reviewEligible) {}
    public TaskDetailResponse(long id, String name, String detail, TaskStatus status, long creatorId, Integer departmentId, long responsibleUserId, Instant startTime, Instant endTime, Instant completedTime, Instant createdTime, List<Long> assigneeIds, List<TagView> tags, boolean allDay, boolean reviewEligible) {
        this(id, name, detail, status, creatorId, departmentId, responsibleUserId, startTime, endTime, completedTime, createdTime, assigneeIds, tags, allDay, reviewEligible, null);
    }
    public TaskDetailResponse(long id, String name, String detail, TaskStatus status,
                              long creatorId, Integer departmentId, long responsibleUserId,
                              Instant startTime, Instant endTime, Instant completedTime,
                              Instant createdTime, List<Long> assigneeIds) {
        this(id, name, detail, status, creatorId, departmentId, responsibleUserId,
                startTime, endTime, completedTime, createdTime, assigneeIds, List.of(), false, false);
    }

    /** 兼容已有测试与装配：不带全天标记、但已带标签。 */
    public TaskDetailResponse(long id, String name, String detail, TaskStatus status,
                              long creatorId, Integer departmentId, long responsibleUserId,
                              Instant startTime, Instant endTime, Instant completedTime,
                              Instant createdTime, List<Long> assigneeIds, List<TagView> tags) {
        this(id, name, detail, status, creatorId, departmentId, responsibleUserId,
                startTime, endTime, completedTime, createdTime, assigneeIds, tags, false, false);
    }

    /** 兼容已有测试与装配：带全天标记、不带审核投影。 */
    public TaskDetailResponse(long id, String name, String detail, TaskStatus status,
                              long creatorId, Integer departmentId, long responsibleUserId,
                              Instant startTime, Instant endTime, Instant completedTime,
                              Instant createdTime, List<Long> assigneeIds, List<TagView> tags,
                              boolean allDay) {
        this(id, name, detail, status, creatorId, departmentId, responsibleUserId,
                startTime, endTime, completedTime, createdTime, assigneeIds, tags, allDay, false);
    }
}
