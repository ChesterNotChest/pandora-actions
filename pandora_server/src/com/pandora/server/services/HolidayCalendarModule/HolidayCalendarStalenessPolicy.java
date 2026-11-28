package com.pandora.server.services.HolidayCalendarModule;


/**
 * 调用方对“过期快照”的显式选择。
 *
 * <p>默认查询使用 {@link #REQUIRE_FRESH}：超过可配置可用期限的快照返回
 * {@link HolidayCalendarUnknownReason#STALE_SNAPSHOT}，不把旧数据伪装成最新。
 * 只有调用方明确选择 {@link #ALLOW_STALE} 时，才允许在覆盖范围内返回旧快照，
 * 且结果元数据仍标记 {@code stale=true}。
 */
public enum HolidayCalendarStalenessPolicy {
    REQUIRE_FRESH,
    ALLOW_STALE
}
