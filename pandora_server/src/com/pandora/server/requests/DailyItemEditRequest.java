package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonIgnore;
import com.fasterxml.jackson.annotation.JsonProperty;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.OffsetDateTime;

/**
 * 部分更新每日事项：内容与时间至少提供一个非 null。
 *
 * <p>省略或 null 的字段保持原值；内容为 null 表示只改时间。给出的内容先去除
 * 首尾空白，再用允许 null 的非空白约束和长度约束校验。请求里没有 owner、
 * 删除标记或审计字段。
 */
public record DailyItemEditRequest(

        @Pattern(regexp = "(?s).*\\S.*", message = "内容不能为空")
        @Size(max = 200, message = "内容不超过 200 个 UTF-16 代码单元")
        @Schema(maxLength = 200,
                description = "更新后的内容；省略或 null 表示保持原值；给出时去除首尾空白后须非空且最多 200 个 UTF-16 代码单元")
        String content,

        @JsonProperty("start_time")
        @Schema(type = "string", format = "date-time",
                description = "更新后的开始时刻；省略或 null 表示保持原值；必须带 Z 或偏移")
        OffsetDateTime startTime,
        @JsonProperty("end_time")
        @Schema(type = "string", format = "date-time", description = "结束时刻，不得早于开始时刻")
        OffsetDateTime endTime
) {
    public DailyItemEditRequest(String content, OffsetDateTime startTime) {
        this(content, startTime, null);
    }

    /** 在 Bean Validation 之前去除内容首尾空白，使长度上限按实际内容判断。 */
    public DailyItemEditRequest {
        content = content == null ? null : content.strip();
    }

    /** 空 PATCH 在 Web 层拒绝，Service 另做防御性检查。 */
    @JsonIgnore
    @Schema(hidden = true)
    @AssertTrue(message = "至少提供 content 或 start_time")
    public boolean isAnyFieldPresent() {
        return content != null || startTime != null || endTime != null;
    }
}
