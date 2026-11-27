package com.pandora.server.requests;

import com.pandora.server.services.TaskModule.TaskPermission;

import jakarta.validation.constraints.NotNull;

/**
 * 审核决定：接受或驳回。
 *
 * <p>接受与驳回共用一个入口而不是两个端点，因为两者共享同一条前提 ——
 * 「任务此刻处于待审核或待验收」。拆成两个端点会让这条前提的判定写两遍，
 * 而两处判定迟早在并发下出现不同结论。
 *
 * <p>通过或驳回是受状态约束的审核动作，<b>不借此取得一般编辑权限</b>：
 * 审核资格与任务增改走两条独立的判定（见 {@code TaskPermission}）。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「上级审核是有状态约束的独立动作」。
 */
public record TaskReviewRequest(

        @NotNull(message = "审核决定不能为空")
        ReviewDecision decision,
        @jakarta.validation.constraints.Positive Long requestNotificationId
) {

    public TaskReviewRequest(ReviewDecision decision) { this(decision,null); }

    /** 审核决定。 */
    public enum ReviewDecision {

        /** 接受：待审核转为进行中，待验收转为已完成。 */
        ACCEPT,

        /** 驳回：待审核转为已驳回，待验收恢复进行中；<b>不记录完成时间</b>。 */
        REJECT
    }
}
