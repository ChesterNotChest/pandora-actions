package com.pandora.server.schema;

/**
 * 任务状态。
 *
 * <p>五态各有独立语义，<b>不可互相顶替</b>：待审核不是进行中，已驳回不是已关闭。
 * 把待审核伪装成进行中，会让「谁在等审核」无从查起；把已驳回伪装成已关闭，
 * 会让完成率把驳回算成完成。
 *
 * <p>以<b>名字字符串</b>持久化（{@code VARCHAR(16)}），不存序号：序号随枚举声明
 * 顺序变化而改义 —— 一次重排就能把「进行中」读成「已驳回」，而且不会有任何编译错误。
 *
 * <p>见 openspec/specs/backend--task/spec.md。
 */
public enum TaskStatus {

    /** 待审核：需要审核的创建进入此态，等待严格高于创建者职位的上级处理。 */
    PENDING_REVIEW,

    /** 已驳回：上级驳回后的状态，可修改并重新提交；<b>不记录完成时间</b>。 */
    REJECTED,

    /** 进行中：正在执行。只表示正在执行，不推算完成程度。 */
    IN_PROGRESS,

    /** 已关闭：关闭审批通过后的状态，表示完成，并记录完成时间。 */
    CLOSED,

    /** 待关闭：已申请关闭，等待上级审核；尚未完成。 */
    TO_BE_CLOSED;

    /**
     * 是否已进入执行阶段（进行中、待关闭或已关闭）。
     *
     * <p>完成率的分母取此判据：待审核与已驳回同时排除在分子和分母之外。
     * 判据放在枚举上而不是散在服务层的条件表达式里，是为了让「哪些状态算执行阶段」
     * 只有一个答案。
     */
    public boolean enteredExecution() {
        return this == IN_PROGRESS || this == TO_BE_CLOSED || this == CLOSED;
    }
}
