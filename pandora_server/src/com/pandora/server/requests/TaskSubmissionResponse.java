package com.pandora.server.requests;

/**
 * 提交任务的结果：创建与「驳回后修改并重新提交」共用。
 *
 * <p>两者形状相同，因为它们共享同一段判定 —— 按提交时创建者的职位与审核起始层
 * 决定任务进入待审核还是进行中。共用一种返回形状使那段判定的结果对客户端表现一致。
 *
 * <p>比任务详情多一个 {@code notice}：提交<b>成功</b>时也可能需要告诉调用方一件事 ——
 * 任务需要上级审核、但系统中没有可用的审核人，于是它保持待审核。
 *
 * <p>这不是失败，所以不能借错误通道表达（那会让客户端以为任务没提交成功）；
 * 也不能静默丢弃（那会让提交者以为任务已经在办了）。规格要求
 * 「保持待审核并明确提示原因，不自动通过」，于是原因随成功结果一起返回。
 *
 * <p>没有需要提示的事时 {@code notice} 为 {@code null}，客户端据此不显示任何提示。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的
 * 「上级审核是有状态约束的独立动作」之「没有可用上级」。
 *
 * @param task   提交后的任务详情
 * @param notice 需要提示提交者的说明；无则为 {@code null}
 */
public record TaskSubmissionResponse(TaskDetailResponse task, String notice) {
}
