package com.pandora.server.services.TaskModule;
import com.pandora.server.services.shared.BusinessTime;

import com.pandora.server.services.*;


import java.time.Instant;

/**
 * 任务对外呈现的起止时刻。
 *
 * <p>非全天任务原样返回存储时刻；<b>全天任务</b>按业务时区归整为覆盖整日：
 * 开始取开始业务日 {@code 00:00:00.000}，结束取结束业务日 {@code 23:59:59.999}。
 * 归整只发生在读取装配 —— 数据库里始终是客户端提交的原始时刻
 * （见 {@code openspec/changes/feat-work-all-day/design.md} 决策 D2/D3）。
 *
 * <p>闭区间末日取 {@code 23:59:59.999} 而不是次日 {@code 00:00}：既有
 * {@code end_time} 是包含式截止，前者不会让详情出现「次日 00:00 截止」的含混显示。
 * 周视图的整日判定已对齐这个闭区间（覆盖到当日最后一毫秒即为完整业务日），
 * 因此两种口径不会互相漏判。
 */
public record TaskTimes(Instant startTime, Instant endTime) {

    /**
     * 按全天标记换算对外时刻。
     *
     * @param startTime 存储的开始时刻
     * @param endTime   存储的结束时刻
     * @param allDay    是否全天任务
     * @param time      业务时区换算器
     */
    public static TaskTimes of(Instant startTime, Instant endTime, boolean allDay, BusinessTime time) {
        if (!allDay) {
            return new TaskTimes(startTime, endTime);
        }
        Instant start = time.startOfDay(time.dateOf(startTime));
        // 与写入排序键共用同一换算，避免展示与排序口径漂移。
        Instant end = time.effectiveEnd(endTime, true);
        return new TaskTimes(start, end);
    }
}
