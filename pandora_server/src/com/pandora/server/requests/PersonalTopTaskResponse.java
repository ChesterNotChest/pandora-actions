package com.pandora.server.requests;

/**
 * 个人十大任务名单里的一条：任务摘要 + 它在名单中的展示顺序。
 *
 * <p>顺序不写进任务摘要，也不写进任务实体：它只是任务—用户关系行上的一个可空属性，
 * 同一项任务对不同的人可以是不同的顺序，甚至不入选。放进任务摘要就等于把它说成
 * 任务的字段。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md 与
 * openspec/specs/frontend--field-personal-top-tasks/spec.md。
 */
public record PersonalTopTaskResponse(
        int displayOrder,
        TaskSummaryResponse task
) {
}
