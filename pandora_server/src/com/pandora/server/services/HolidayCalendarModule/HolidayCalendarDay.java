package com.pandora.server.services.HolidayCalendarModule;


import java.time.LocalDate;
import java.util.Objects;

/**
 * 已分类的单个日期。
 *
 * <p>{@code name} 仅对公告放假日/补班日有值；普通工作日和普通周末必须为 null。
 * 该记录不包含“来源是否覆盖”的信息，覆盖判断由 {@link HolidayCalendarSnapshot} 负责。
 */
public record HolidayCalendarDay(
        LocalDate date,
        HolidayCalendarDayType type,
        String name
) {

    public HolidayCalendarDay {
        Objects.requireNonNull(date, "date");
        Objects.requireNonNull(type, "type");
        name = normalizeName(name);
        if (type == HolidayCalendarDayType.REGULAR_WORK
                || type == HolidayCalendarDayType.WEEKEND_REST) {
            if (name != null) {
                throw new IllegalArgumentException("普通工作日/周末不能带节假日名称");
            }
        } else if (type == HolidayCalendarDayType.HOLIDAY_REST && name == null) {
            throw new IllegalArgumentException("公告放假日必须有名称");
        }
    }

    public boolean isWorkday() {
        return type.isWorkday();
    }

    public boolean isRestDay() {
        return type.isRestDay();
    }

    private static String normalizeName(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
