package com.pandora.server.requests;

import java.time.LocalDate;
import java.util.List;

/**
 * 最近 52 周操作结果统计。
 *
 * <p>窗口固定为当前业务日所在周的周一往前 51 周至本周末周日，共 364 个业务日，
 * 含本周。{@code days} 按日期升序且每天都有条目；未来日期仍占位但计数为 0。
 * 总量由分日计数求和，与热力图同源。
 */
public record AuditStatsResponse(
        LocalDate windowStart,
        LocalDate windowEnd,
        LocalDate asOf,
        long total,
        long succeeded,
        long failed,
        List<AuditDayStat> days
) {

    public AuditStatsResponse {
        days = days == null ? List.of() : List.copyOf(days);
    }

    /**
     * 单个业务日的结果计数。
     *
     * @param date    业务日期
     * @param success 成功数
     * @param failed  失败数
     * @param total   当日总数
     * @param future  是否晚于当前业务日；未来日不计入可见统计
     */
    public record AuditDayStat(
            LocalDate date,
            long success,
            long failed,
            long total,
            boolean future
    ) {
    }
}
