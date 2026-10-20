package com.pandora.server.requests;

/**
 * 提交任务的结果：创建、已通过任务关键内容变更后的重判与「驳回后修改并重新提交」共用。
 *
 * <p>三者共享同一段判定 —— 按提交时创建者的当前职位决定任务进入待审核还是进行中。
 * 共用一种返回形状使那段判定的结果对客户端表现一致。
 *
 * <p>{@code notice} 保留为响应形状的一部分，避免无必要的契约漂移。审核判定只看职位层级，
 * 不查询是否存在更高的实际账号，因此当前不会因「缺少审核人」生成提示，该字段恒为
 * {@code null}；客户端可以继续读取，但不应依赖非空值。
 *
 * <p>没有需要提示的事时 {@code notice} 为 {@code null}，客户端据此不显示任何提示。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的
 * 「审核范围按创建者当前职位判定」与「上级审核是有状态约束的独立动作」。
 *
 * @param task   提交后的任务详情
 * @param notice 保留的提示字段；当前恒为 {@code null}
 */
public record TaskSubmissionResponse(TaskDetailResponse task, String notice) {
}
