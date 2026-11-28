package com.pandora.server.services.HolidayCalendarModule;


import java.time.Instant;
import java.util.Objects;

/**
 * 最近一次来源加载失败的安全信息。
 *
 * <p>{@code message} 只用于日志/诊断，不应包含完整来源正文、凭据或可执行内容。
 */
public record HolidayCalendarError(
        String sourceId,
        HolidayCalendarErrorReason reason,
        String message,
        Instant at
) {

    public HolidayCalendarError {
        Objects.requireNonNull(sourceId, "sourceId");
        Objects.requireNonNull(reason, "reason");
        Objects.requireNonNull(message, "message");
        Objects.requireNonNull(at, "at");
        if (sourceId.isBlank()) {
            throw new IllegalArgumentException("sourceId 不能为空");
        }
        if (message.isBlank()) {
            throw new IllegalArgumentException("message 不能为空");
        }
    }
}
