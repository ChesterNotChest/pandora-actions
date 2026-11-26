package com.pandora.server.services.HolidayCalendarModule;


import java.util.List;
import java.util.Objects;
import java.util.Optional;

/**
 * 一次范围查询的完整结果：逐日领域结果与同一状态下的降级诊断。
 *
 * <p>诊断和逐日结果从同一个 {@link HolidayCalendarOperations} 状态快照读取，避免查询
 * 与诊断之间发生刷新时互相矛盾。没有降级时 {@code degradation} 为空。
 */
public record HolidayCalendarRangeResult(
        List<HolidayCalendarLookup> days,
        Optional<HolidayCalendarDegradation> degradation
) {

    public HolidayCalendarRangeResult {
        days = List.copyOf(Objects.requireNonNull(days, "days"));
        degradation = Objects.requireNonNull(degradation, "degradation");
    }
}
