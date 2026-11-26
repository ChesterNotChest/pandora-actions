package com.pandora.server.services.HolidayCalendarModule;


import java.time.LocalDate;
import java.util.Objects;

/**
 * 来源给出的显式异常日。
 *
 * <p>普通工作日/周末不必逐日给出，由快照在来源明确声明的覆盖区间内按星期补齐；
 * 公告放假与补班必须显式给出。普通日类型也允许出现在条目里，但必须与星期一致，
 * 供来源做显式确认。
 */
public record HolidayCalendarEntry(
        LocalDate date,
        HolidayCalendarDayType type,
        String name
) {

    public HolidayCalendarEntry {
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

    private static String normalizeName(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
