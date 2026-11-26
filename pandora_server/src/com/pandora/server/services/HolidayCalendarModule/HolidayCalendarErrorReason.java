package com.pandora.server.services.HolidayCalendarModule;


/**
 * 快照加载失败的原因分类。只描述“为什么没有可用快照/为什么刷新失败”，
 * 不描述某一天的业务结论。
 */
public enum HolidayCalendarErrorReason {
    SOURCE_UNAVAILABLE,
    INVALID_DATA
}
