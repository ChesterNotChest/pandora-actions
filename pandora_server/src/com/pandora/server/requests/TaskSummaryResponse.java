package com.pandora.server.requests;

import com.pandora.server.schema.TaskStatus;

import java.time.LocalDateTime;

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
 * <p>不含关联人：任务—用户关系表属 {@code backend--task-user}，本变更未实现它。
 *
 * <p>见 openspec/specs/standard--api-read-pattern/spec.md。
 */
public record TaskSummaryResponse(
        long id,
        String name,
        TaskStatus status,
        TaskSource source,
        long creatorId,
        LocalDateTime startTime,
        LocalDateTime endTime
) {
}
