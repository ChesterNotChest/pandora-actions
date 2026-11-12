package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.pandora.server.schema.DailyItem;
import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;

/**
 * 每日事项对外形状：只暴露识别所需的最小字段。
 *
 * <p>不返回 owner、创建/更新时间和删除标记；时刻按项目统一规则输出 UTC {@code Z} 毫秒。
 */
public record DailyItemView(
        long id,
        String content,
        @JsonProperty("start_time")
        @Schema(type = "string", format = "date-time", description = "UTC 毫秒时刻")
        Instant startTime,
        @JsonProperty("end_time")
        Instant endTime
) {
    public DailyItemView(long id, String content, Instant startTime) {
        this(id, content, startTime, startTime);
    }

    public static DailyItemView of(DailyItem item) {
        return new DailyItemView(item.getId(), item.getContent(), item.getStartTime(), item.getEndTime());
    }
}
