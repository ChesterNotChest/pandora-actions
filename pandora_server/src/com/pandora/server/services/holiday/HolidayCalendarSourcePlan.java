package com.pandora.server.services.holiday;

/**
 * 主来源与备选来源的显式组合。
 *
 * <p>主源优先；主源不可用、数据非法或快照过期时才尝试备选源。两个来源都是
 * 本地、不可变的 {@link HolidayCalendarSource}，运行期读取不访问公网。
 * 允许只配置其中一个来源，但不允许两者都为空。
 */
public record HolidayCalendarSourcePlan(
        HolidayCalendarSource primary,
        HolidayCalendarSource fallback
) {

    public HolidayCalendarSourcePlan {
        if (primary == null && fallback == null) {
            throw new IllegalArgumentException("至少需要配置一个节假日来源");
        }
        if (primary != null && primary == fallback) {
            throw new IllegalArgumentException("主来源与备选来源不能是同一个实例");
        }
    }

    public boolean hasFallback() {
        return fallback != null;
    }
}
