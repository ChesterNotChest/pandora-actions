package com.pandora.server.services.HolidayCalendarModule;


/**
 * 某个日期实际使用备选源时，主源不能回答该日期的原因。
 *
 * <p>只在实际由备选源回答的日期范围内产生；主备都无该日期时不会产生降级原因。
 */
public enum HolidayCalendarDegradationReason {

    /** 未配置主来源。 */
    NO_PRIMARY_SOURCE,

    /** 主来源加载失败/不可用，且该日期由备选回答。 */
    SOURCE_UNAVAILABLE,

    /** 主来源数据非法，且该日期由备选回答。 */
    INVALID_DATA,

    /** 主快照过期且调用方要求新鲜值，该日期由备选回答。 */
    STALE_SNAPSHOT,

    /** 主快照新鲜且合法，但明确覆盖区间不包含该日期，该日期由备选回答。 */
    NO_COVERAGE
}
