package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonProperty;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.OffsetDateTime;

/**
 * 创建每日事项。
 *
 * <p>请求里没有 owner：owner 只能由服务端从当前认证身份派生。内容先去除首尾空白，
 * 再交给 Bean Validation 和 Service 校验；时刻必须带偏移且最多 3 位小数。
 */
public record DailyItemCreateRequest(

        @NotBlank(message = "内容不能为空")
        @Size(max = 200, message = "内容不超过 200 个 UTF-16 代码单元")
        @Schema(maxLength = 200,
                description = "每日事项内容；去除首尾空白后最多 200 个 UTF-16 代码单元")
        String content,

        @NotNull(message = "开始时间不能为空")
        @JsonProperty("start_time")
        @Schema(type = "string", format = "date-time",
                description = "ISO-8601 时刻，必须带 Z 或偏移；服务端按同一瞬时保存")
        OffsetDateTime startTime,
        @JsonProperty("end_time")
        @Schema(type = "string", format = "date-time", description = "结束时刻，不得早于开始时刻")
        OffsetDateTime endTime
) {
    public DailyItemCreateRequest(String content, OffsetDateTime startTime) {
        this(content, startTime, null);
    }

    /** 在 Bean Validation 之前去除内容首尾空白，使长度上限按实际内容判断。 */
    public DailyItemCreateRequest {
        content = content == null ? null : content.strip();
    }
}
