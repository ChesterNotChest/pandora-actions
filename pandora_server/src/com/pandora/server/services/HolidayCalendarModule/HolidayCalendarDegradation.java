package com.pandora.server.services.HolidayCalendarModule;


import java.time.Instant;
import java.util.List;
import java.util.Objects;

/**
 * 一次范围查询中真实发生的逐日降级诊断。
 *
 * <p>只有本次 {@code [from,to)} 中至少一天实际由备选快照回答时才存在。诊断携带
 * 主备来源、备选核验时间/覆盖，以及实际由备选回答的连续日期段和主源不能回答的
 * 原因。双源都没有某日时该日仍为 UNKNOWN，不会出现在 {@code affectedRanges} 中。
 * 主源正常回答全部日期时不存在本对象。
 *
 * @param at                生成诊断的服务端时刻
 * @param primarySourceId   主来源标识；未配置时为 {@code none}
 * @param fallbackSourceId  实际回答部分日期的备选来源标识
 * @param fallbackObservedAt 备选快照声明的取得/核验时间
 * @param fallbackCoverage   备选快照明确覆盖区间
 * @param affectedRanges     实际由备选回答的日期段；非空、按日期升序、互不重叠
 */
public record HolidayCalendarDegradation(
        Instant at,
        String primarySourceId,
        String fallbackSourceId,
        Instant fallbackObservedAt,
        HolidayCalendarCoverage fallbackCoverage,
        List<HolidayCalendarDegradationRange> affectedRanges
) {

    public HolidayCalendarDegradation {
        Objects.requireNonNull(at, "at");
        Objects.requireNonNull(fallbackObservedAt, "fallbackObservedAt");
        Objects.requireNonNull(fallbackCoverage, "fallbackCoverage");
        primarySourceId = requiredId(primarySourceId, "primarySourceId");
        fallbackSourceId = requiredId(fallbackSourceId, "fallbackSourceId");
        affectedRanges = List.copyOf(
                Objects.requireNonNull(affectedRanges, "affectedRanges"));
        if (affectedRanges.isEmpty()) {
            throw new IllegalArgumentException("发生降级时 affectedRanges 不能为空");
        }
        HolidayCalendarDegradationRange previous = null;
        for (HolidayCalendarDegradationRange range : affectedRanges) {
            Objects.requireNonNull(range, "affectedRange");
            if (previous != null && previous.endExclusive().isAfter(range.startInclusive())) {
                throw new IllegalArgumentException("affectedRanges 必须按日期升序且互不重叠");
            }
            previous = range;
        }
    }

    private static String requiredId(String value, String field) {
        Objects.requireNonNull(value, field);
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            throw new IllegalArgumentException(field + " 不能为空");
        }
        return trimmed;
    }
}
