package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDay;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import io.swagger.v3.oas.annotations.media.Schema;

import java.time.LocalDate;
import java.util.Objects;

/**
 * 公共节假日日历接口的单日结果。
 *
 * <p>接口只返回消费方组装月历所需的最小字段：日期、类型和可选的公告名称。
 * 未知日期同样逐日返回，{@code kind} 为 {@link HolidayCalendarDayKind#UNKNOWN}，
 * 不带名称，也不附带来源或推断理由；客户端因此不会把缺数据误当成普通日。
 *
 * <p>{@code name} 只对公告放假日/补班日可能非空；普通工作日、普通周末与未知
 * 日期一律省略该字段。
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record HolidayCalendarDayView(
        @Schema(type = "string", format = "date",
                requiredMode = Schema.RequiredMode.REQUIRED,
                description = "中国大陆民用日期，YYYY-MM-DD")
        LocalDate date,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "单日类型；UNKNOWN 表示没有可信数据")
        HolidayCalendarDayKind kind,

        @Schema(requiredMode = Schema.RequiredMode.NOT_REQUIRED,
                description = "公告放假或补班名称；普通日与未知日期省略")
        String name
) {

    public HolidayCalendarDayView {
        Objects.requireNonNull(date, "date");
        Objects.requireNonNull(kind, "kind");
        name = normalizeName(name);
        if (kind == HolidayCalendarDayKind.UNKNOWN && name != null) {
            throw new IllegalArgumentException("未知日期不能带名称");
        }
        if ((kind == HolidayCalendarDayKind.REGULAR_WORK
                || kind == HolidayCalendarDayKind.WEEKEND_REST) && name != null) {
            throw new IllegalArgumentException("普通日不能带公告名称");
        }
        if (kind == HolidayCalendarDayKind.HOLIDAY_REST && name == null) {
            throw new IllegalArgumentException("公告放假日必须有名称");
        }
    }

    /** 把领域查询结果映射为独立接口形状；未知结果不猜测星期。 */
    public static HolidayCalendarDayView from(HolidayCalendarLookup lookup) {
        Objects.requireNonNull(lookup, "lookup");
        if (lookup instanceof HolidayCalendarLookup.Known known) {
            HolidayCalendarDay day = known.day();
            return new HolidayCalendarDayView(
                    known.date(), kindOf(day.type()), day.name());
        }
        if (lookup instanceof HolidayCalendarLookup.Unknown unknown) {
            return new HolidayCalendarDayView(
                    unknown.date(), HolidayCalendarDayKind.UNKNOWN, null);
        }
        throw new IllegalArgumentException("不支持的查询结果类型: " + lookup.getClass().getName());
    }

    private static HolidayCalendarDayKind kindOf(HolidayCalendarDayType type) {
        return switch (type) {
            case HOLIDAY_REST -> HolidayCalendarDayKind.HOLIDAY_REST;
            case MAKEUP_WORK -> HolidayCalendarDayKind.MAKEUP_WORK;
            case REGULAR_WORK -> HolidayCalendarDayKind.REGULAR_WORK;
            case WEEKEND_REST -> HolidayCalendarDayKind.WEEKEND_REST;
        };
    }

    private static String normalizeName(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
