package com.pandora.server.services.holiday;

/**
 * 快照验证状态。
 *
 * <p>{@link #VALIDATED} 表示快照没有冲突；{@link #PARTIAL} 表示基础快照可用，
 * 但存在已保留证据的冲突日期，查询会把那些日期标为 UNKNOWN。
 */
public enum HolidayCalendarValidationStatus {
    VALIDATED,
    PARTIAL
}
