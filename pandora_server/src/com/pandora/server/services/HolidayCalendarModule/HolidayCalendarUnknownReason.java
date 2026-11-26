package com.pandora.server.services.HolidayCalendarModule;


/**
 * 单日/范围查询返回 UNKNOWN 的原因。
 */
public enum HolidayCalendarUnknownReason {
    /** 从未注入来源。 */
    NO_SOURCE,
    /** 来源不可用，且没有可用的上一份快照。 */
    SOURCE_UNAVAILABLE,
    /** 来源数据非法，且没有可用的上一份快照。 */
    INVALID_DATA,
    /** 有快照，但已超过可配置可用期限；调用方未明确接受过期值。 */
    STALE_SNAPSHOT,
    /** 早于当前快照明确覆盖的历史范围（不受支持）。 */
    BEFORE_COVERAGE,
    /** 晚于当前快照明确覆盖的范围（年度未公布/尚未覆盖）。 */
    AFTER_COVERAGE,
    /** 主备快照都没有覆盖该日期，处于覆盖空缺或两源均未覆盖。 */
    NO_COVERAGE
}
