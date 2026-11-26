package com.pandora.server.services.HolidayCalendarModule;


import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Objects;

/**
 * 来源明确声明的覆盖区间，左闭右开 {@code [startInclusive, endExclusive)}。
 *
 * <p>只有落在该区间内的日期才允许由快照分类；区间外一律是未知，不能按星期猜测。
 */
public record HolidayCalendarCoverage(LocalDate startInclusive, LocalDate endExclusive) {

    public HolidayCalendarCoverage {
        Objects.requireNonNull(startInclusive, "startInclusive");
        Objects.requireNonNull(endExclusive, "endExclusive");
        if (!startInclusive.isBefore(endExclusive)) {
            throw new IllegalArgumentException(
                    "覆盖区间必须满足 startInclusive < endExclusive");
        }
    }

    public boolean covers(LocalDate date) {
        Objects.requireNonNull(date, "date");
        return !date.isBefore(startInclusive) && date.isBefore(endExclusive);
    }

    public boolean coversRange(LocalDate start, LocalDate endExclusive) {
        Objects.requireNonNull(start, "start");
        Objects.requireNonNull(endExclusive, "endExclusive");
        if (start.isAfter(endExclusive)) {
            throw new IllegalArgumentException("范围必须满足 start <= endExclusive");
        }
        return !start.isBefore(startInclusive) && !endExclusive.isAfter(this.endExclusive);
    }

    public long dayCount() {
        return ChronoUnit.DAYS.between(startInclusive, endExclusive);
    }
}
