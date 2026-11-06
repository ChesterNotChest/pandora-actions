package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonInclude;
import io.swagger.v3.oas.annotations.media.Schema;

import java.util.List;

/**
 * 节假日日历范围响应。
 *
 * <p>顶层 {@code success}/{@code data}/{@code error} 与既有统一响应完全兼容；
 * {@code diagnostics} 是后端检修字段，只在真实降级到备选源时出现，前端不消费。
 * 健康状态和普通失败响应都不会包含该字段。
 *
 * @param success     是否成功
 * @param data        逐日日历结果，成功时非 null
 * @param error       失败时的统一错误；本响应只在成功时构造，此时为 null
 * @param diagnostics 仅降级时出现的后端诊断
 */
@Schema(name = "ApiResponseListHolidayCalendarDayView",
        description = "节假日日历范围响应；diagnostics 仅在真实降级时出现，前端不消费")
public record HolidayCalendarRangeResponse(
        @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
        boolean success,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
        List<HolidayCalendarDayView> data,

        @Schema(requiredMode = Schema.RequiredMode.NOT_REQUIRED,
                description = "统一错误；本成功响应中为 null")
        ApiResponse.ApiError error,

        @JsonInclude(JsonInclude.Include.NON_NULL)
        @Schema(requiredMode = Schema.RequiredMode.NOT_REQUIRED,
                description = "仅真实降级到备选源时出现的后端检修诊断；前端不消费")
        HolidayCalendarDiagnosticsView diagnostics
) {

    public HolidayCalendarRangeResponse {
        data = data == null ? List.of() : List.copyOf(data);
    }

    public static HolidayCalendarRangeResponse ok(
            List<HolidayCalendarDayView> data,
            HolidayCalendarDiagnosticsView diagnostics) {
        return new HolidayCalendarRangeResponse(true, data, null, diagnostics);
    }
}
