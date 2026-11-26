package com.pandora.server.services.HolidayCalendarModule;


/**
 * 快照验证状态。只有通过完整覆盖、条目冲突、类型与星期一致性等校验的快照
 * 才会被发布；因此服务对外可见的快照目前只有 {@link #VALIDATED}。
 */
public enum HolidayCalendarValidationStatus {
    VALIDATED
}
