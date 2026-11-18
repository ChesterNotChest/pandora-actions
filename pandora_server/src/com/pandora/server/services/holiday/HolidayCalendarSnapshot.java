package com.pandora.server.services.holiday;

import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import java.util.Objects;

/**
 * 不可变节假日快照。
 *
 * <p>构造时把来源明确声明的覆盖区间补齐为逐日映射；此后只读，不再访问来源。
 * 补齐普通工作日/周末的前提是来源已经给出明确的 {@link HolidayCalendarCoverage}：
 * 覆盖区间外没有快照条目，查询必须返回 UNKNOWN，不能按星期猜测。
 *
 * <p>{@code observedAt} 是来源声明的取得/核验时间，{@code loadedAt} 只是本地
 * 读取时间。二者都保留，但新鲜度只按 {@code observedAt} 计算，避免旧文件重启后
 * 被当成新数据。
 */
final class HolidayCalendarSnapshot {

    /** 约 50 年；防止坏来源用超大覆盖区间撑爆内存。 */
    private static final long MAX_COVERAGE_DAYS = 18_300L;

    private final String sourceId;
    private final String version;
    private final HolidayCalendarCoverage coverage;
    private final Instant observedAt;
    private final Instant loadedAt;
    private final Map<LocalDate, HolidayCalendarDay> days;

    private HolidayCalendarSnapshot(String sourceId,
                                    String version,
                                    HolidayCalendarCoverage coverage,
                                    Instant observedAt,
                                    Instant loadedAt,
                                    Map<LocalDate, HolidayCalendarDay> days) {
        this.sourceId = sourceId;
        this.version = version;
        this.coverage = coverage;
        this.observedAt = observedAt;
        this.loadedAt = loadedAt;
        this.days = Collections.unmodifiableMap(new HashMap<>(days));
    }

    static HolidayCalendarSnapshot from(String sourceId,
                                        HolidayCalendarSourceData data,
                                        Instant loadedAt) {
        Objects.requireNonNull(sourceId, "sourceId");
        Objects.requireNonNull(data, "data");
        Objects.requireNonNull(loadedAt, "loadedAt");
        Instant observedAt = Objects.requireNonNull(data.observedAt(), "observedAt");
        if (observedAt.isAfter(loadedAt)) {
            throw new HolidayCalendarDataException(
                    "来源时间不能晚于当前时间: " + observedAt);
        }

        String normalizedSourceId = sourceId.strip();
        if (normalizedSourceId.isEmpty()) {
            normalizedSourceId = "unknown";
        }

        HolidayCalendarCoverage coverage = data.coverage();
        if (coverage.dayCount() > MAX_COVERAGE_DAYS) {
            throw new HolidayCalendarDataException(
                    "覆盖区间过大: " + coverage.dayCount() + " 天");
        }

        Map<LocalDate, HolidayCalendarDay> explicit = new HashMap<>();
        for (HolidayCalendarEntry entry : data.entries()) {
            try {
                Objects.requireNonNull(entry, "entry");
                if (!coverage.covers(entry.date())) {
                    throw new HolidayCalendarDataException(
                            "条目超出覆盖区间: " + entry.date());
                }
                if (entry.type() == HolidayCalendarDayType.REGULAR_WORK
                        && isWeekend(entry.date())) {
                    throw new HolidayCalendarDataException(
                            "普通工作日不能落在周末: " + entry.date());
                }
                if (entry.type() == HolidayCalendarDayType.WEEKEND_REST
                        && !isWeekend(entry.date())) {
                    throw new HolidayCalendarDataException(
                            "普通周末必须落在周六/周日: " + entry.date());
                }
                HolidayCalendarDay day = new HolidayCalendarDay(
                        entry.date(), entry.type(), entry.name());
                HolidayCalendarDay previous = explicit.get(entry.date());
                if (previous != null) {
                    String kind = previous.type() == day.type()
                            && Objects.equals(previous.name(), day.name())
                            ? "重复日期" : "冲突日期";
                    throw new HolidayCalendarDataException(kind + " " + entry.date()
                            + ": " + previous.type() + "/" + previous.name()
                            + " 与 " + day.type() + "/" + day.name());
                }
                explicit.put(entry.date(), day);
            } catch (HolidayCalendarDataException ex) {
                throw ex;
            } catch (RuntimeException ex) {
                throw new HolidayCalendarDataException(
                        "非法条目: " + (entry == null ? "null" : entry.date()), ex);
            }
        }

        Map<LocalDate, HolidayCalendarDay> all = new HashMap<>();
        for (LocalDate date = coverage.startInclusive();
             date.isBefore(coverage.endExclusive());
             date = date.plusDays(1)) {
            HolidayCalendarDay day = explicit.get(date);
            if (day == null) {
                HolidayCalendarDayType type = isWeekend(date)
                        ? HolidayCalendarDayType.WEEKEND_REST
                        : HolidayCalendarDayType.REGULAR_WORK;
                day = new HolidayCalendarDay(date, type, null);
            }
            all.put(date, day);
        }

        return new HolidayCalendarSnapshot(
                normalizedSourceId, data.version(), coverage, observedAt, loadedAt, all);
    }

    private static boolean isWeekend(LocalDate date) {
        DayOfWeek day = date.getDayOfWeek();
        return day == DayOfWeek.SATURDAY || day == DayOfWeek.SUNDAY;
    }

    String sourceId() {
        return sourceId;
    }

    String version() {
        return version;
    }

    HolidayCalendarCoverage coverage() {
        return coverage;
    }

    Instant observedAt() {
        return observedAt;
    }

    Instant loadedAt() {
        return loadedAt;
    }

    HolidayCalendarDay day(LocalDate date) {
        HolidayCalendarDay day = days.get(date);
        if (day == null) {
            throw new IllegalStateException("快照缺少日期: " + date);
        }
        return day;
    }
}
