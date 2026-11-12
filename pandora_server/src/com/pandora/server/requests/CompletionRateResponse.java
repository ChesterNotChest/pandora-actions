package com.pandora.server.requests;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.YearMonth;

/**
 * 任务完成率。
 *
 * <p>分母为零时 {@link #applicable} 为 {@code false} 且 {@link #ratePercent} 为
 * {@code null} —— <b>不是 0%</b>。两者含义完全不同：「一项都没完成」与「这个月根本没有
 * 可统计的任务」在界面上必须能被区分，否则新月份开局就会显示一个刺眼的 0%。
 * 客户端据 {@code applicable} 显示「暂无可统计任务」。
 *
 * @param month       统计所属的自然月，格式 {@code YYYY-MM}，业务时区（默认 +08:00）
 * @param completed   分子：截止日在该月且已完成的任务数
 * @param executable  分母：截止日在该月且已进入执行阶段（进行中或已完成）的任务数
 * @param applicable  分母是否大于零
 * @param ratePercent 完成率百分比（0–100，一位小数）；不适用时为 {@code null}
 */
public record CompletionRateResponse(
        String month,
        long completed,
        long executable,
        boolean applicable,
        BigDecimal ratePercent
) {

    /**
     * 按分子分母算出结果。
     *
     * <p>待审核与已驳回既不在分子也不在分母 —— 由调用方传入的 {@code executable}
     * 已经排除了它们，本方法不重复判定。
     */
    public static CompletionRateResponse of(YearMonth month, long completed, long executable) {
        boolean applicable = executable > 0;
        BigDecimal rate = applicable
                ? BigDecimal.valueOf(completed)
                        .multiply(BigDecimal.valueOf(100))
                        .divide(BigDecimal.valueOf(executable), 1, RoundingMode.HALF_UP)
                : null;
        return new CompletionRateResponse(month.toString(), completed, executable, applicable, rate);
    }
}
