package com.pandora.server.services.HolidayCalendarModule;


import java.time.LocalDate;
import java.util.Objects;

/**
 * 同一次范围查询中实际由备选源回答的一段连续日期。
 *
 * <p>区间左闭右开。只有备选源真实覆盖且未过期、并且主源不能回答这些日期时
 * 才会产生本记录；相邻日期如果主源不能回答的原因不同，会拆分。
 */
public record HolidayCalendarDegradationRange(
        LocalDate startInclusive,
        LocalDate endExclusive,
        HolidayCalendarDegradationReason primaryFailure
) {

    public HolidayCalendarDegradationRange {
        Objects.requireNonNull(startInclusive, "startInclusive");
        Objects.requireNonNull(endExclusive, "endExclusive");
        Objects.requireNonNull(primaryFailure, "primaryFailure");
        if (!startInclusive.isBefore(endExclusive)) {
            throw new IllegalArgumentException("降级范围必须满足 startInclusive < endExclusive");
        }
    }
}
