package com.pandora.server.services.holiday;

import java.time.LocalDate;
import java.util.Objects;

/**
 * 同一日期在两个公告年/两条记录中的明确冲突证据。
 *
 * <p>冲突不并入可发布的日类型；服务在查询时对该日期返回 UNKNOWN，并保留双方
 * 类型、名称与安全证据。旧完整快照仍可继续回答其他日期。
 */
public record HolidayCalendarConflict(
        LocalDate date,
        HolidayCalendarEntry existing,
        HolidayCalendarEntry candidate,
        String evidence
) {

    public HolidayCalendarConflict {
        Objects.requireNonNull(date, "date");
        Objects.requireNonNull(existing, "existing");
        Objects.requireNonNull(candidate, "candidate");
        if (!date.equals(existing.date()) || !date.equals(candidate.date())) {
            throw new IllegalArgumentException("冲突证据的日期必须与条目日期一致");
        }
        Objects.requireNonNull(evidence, "evidence");
        evidence = evidence.strip();
        if (evidence.isEmpty()) {
            throw new IllegalArgumentException("冲突证据不能为空");
        }
    }
}
