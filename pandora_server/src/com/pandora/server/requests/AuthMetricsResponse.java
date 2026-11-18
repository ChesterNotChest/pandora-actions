package com.pandora.server.requests;

import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;
import java.util.Map;

/**
 * 一次认证/防护计数查询的有界采样结果。
 *
 * <p>只返回计数与采样元数据，不返回账号、来源值、密码、散列或令牌。时间窗口
 * 为半开区间 {@code [from,to)}；{@code counts} 对全部事件类型给出数值，缺失
 * 类型为 0。{@code droppedSinceStartup} 与 {@code oldestRetainedAt} 描述整个
 * 缓冲；{@code truncated} 表示当前过滤条件下请求窗口可能包含已被环形缓冲覆盖
 * 的事件。
 */
public record AuthMetricsResponse(
        Instant from,
        Instant to,
        Map<String, Long> counts,
        long sampledEvents,
        long droppedSinceStartup,
        @Schema(types = {"string", "null"}, format = "date-time",
                description = "仍保留样本的最早时刻；缓冲为空时为 null")
        Instant oldestRetainedAt,
        boolean truncated
) {

    public AuthMetricsResponse {
        counts = counts == null ? Map.of() : Map.copyOf(counts);
    }
}
