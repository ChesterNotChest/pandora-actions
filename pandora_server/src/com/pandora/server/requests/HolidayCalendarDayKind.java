package com.pandora.server.requests;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
/**
 * 公共节假日日历接口的单日类型。
 *
 * <p>这是对外的独立 DTO 枚举，不直接暴露领域层的 {@code HolidayCalendarDayType}：
 * 领域层只有四类“已知”日；接口层额外保留 {@link #UNKNOWN}，用于没有可信覆盖、
 * 来源不可用、数据非法或快照过期的日期。未知不是工作日，也不是周末。
 */
public enum HolidayCalendarDayKind {

    /** 公告安排的休息日。 */
    HOLIDAY_REST,

    /** 公告安排的补班工作日。 */
    MAKEUP_WORK,

    /** 可信覆盖内、公告没有特殊安排的周一至周五。 */
    REGULAR_WORK,

    /** 可信覆盖内、公告没有特殊安排的周六或周日。 */
    WEEKEND_REST,

    /** 没有可信数据，无法判断；不按星期或相邻日期推测。 */
    UNKNOWN
}
