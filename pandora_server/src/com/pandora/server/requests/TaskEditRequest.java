package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 修改任务内容：一般编辑与「驳回后修改并重新提交」共用同一份形状。
 *
 * <p>两者形状相同而入口不同，是因为差别不在字段而在<b>判定</b>：一般编辑不许改状态，
 * 重新提交要按提交时的职位与审核起始层重新判定一次。若合并成一个入口，
 * 服务端就得从「当前是不是已驳回」反推调用意图 —— 那条反推会在并发下出错。
 *
 * <p>请求里没有状态字段：状态不能被编辑。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「任务状态」与
 * 「上级审核是有状态约束的独立动作」。
 */
public record TaskEditRequest(

        @NotBlank(message = "任务名称不能为空")
        @Size(max = 200, message = "任务名称不超过 200 字")
        String name,

        @Size(max = 20000, message = "任务详情过长")
        String detail,

        @NotNull(message = "开始时间不能为空")
        LocalDateTime startTime,

        @NotNull(message = "结束时间不能为空")
        LocalDateTime endTime,

        List<@NotNull(message = "关联人标识不能为空") Long> assigneeUserIds
) {
    /** 兼容既有只修改任务内容的调用；null 表示本次不修改关联人。 */
    public TaskEditRequest(String name, String detail,
                           LocalDateTime startTime, LocalDateTime endTime) {
        this(name, detail, startTime, endTime, null);
    }
}
