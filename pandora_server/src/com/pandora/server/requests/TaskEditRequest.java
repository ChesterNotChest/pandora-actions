package com.pandora.server.requests;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.OffsetDateTime;

/**
 * 修改任务内容：一般编辑与「驳回后修改并重新提交」共用同一份形状。
 *
 * <p>两者形状相同而入口不同，是因为差别不在字段而在<b>判定</b>：一般编辑不许改状态，
 * 重新提交要按提交时的当前任务负责人与当前唯一审核人重新判定。若合并成一个入口，
 * 服务端就得从「当前是不是已驳回」反推调用意图 —— 那条反推会在并发下出错。
 *
 * <p>请求里没有状态字段：状态不能被编辑。起止时间必须带 {@code Z} 或偏移；
 * 名称与详情按 Java {@code String.length()}（UTF-16 代码单元）计量。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「任务状态」与
 * 「上级审核是有状态约束的独立动作」。
 */
public record TaskEditRequest(

        @NotBlank(message = "任务名称不能为空")
        @Size(max = 200, message = "任务名称不超过 200 个 UTF-16 代码单元")
        @Schema(maxLength = 200,
                description = "任务名称；最多 200 个 UTF-16 代码单元（Java String.length）")
        String name,

        @Size(max = 20000, message = "任务详情不超过 20000 个 UTF-16 代码单元")
        @Schema(maxLength = 20000,
                description = "任务详情；最多 20000 个 UTF-16 代码单元（Java String.length）")
        String detail,

        @NotNull(message = "开始时间不能为空")
        @Schema(type = "string", format = "date-time",
                description = "ISO-8601 时刻，必须带 Z 或偏移；服务端归一为 UTC 毫秒")
        OffsetDateTime startTime,

        @NotNull(message = "结束时间不能为空")
        @Schema(type = "string", format = "date-time",
                description = "ISO-8601 时刻，必须带 Z 或偏移；服务端归一为 UTC 毫秒")
        OffsetDateTime endTime,

        @Schema(description = "是否全天任务；缺省或 null 保持原值，true/false 显式改写")
        Boolean allDay
) {
    /** 兼容不带全天标记的既有调用：保持任务原有标记。 */
    public TaskEditRequest(String name, String detail, OffsetDateTime startTime,
                           OffsetDateTime endTime) {
        this(name, detail, startTime, endTime, null);
    }
}
