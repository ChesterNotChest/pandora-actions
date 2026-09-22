package com.pandora.server.schema;

import java.time.LocalDate;
import java.util.List;

/**
 * AI 分析相关的数据形状。
 */
public final class AiDtos {

    private AiDtos() {
    }

    /**
     * 客观数据 —— 来自既有记录，不需要用户另行录入。
     *
     * @param taskTotal       任务总数
     * @param taskInProgress  进行中
     * @param taskClosed      已关闭
     * @param closedRatio     已关闭占比。规格提到「待办完成率」，而任务没有
     *                        独立于「已关闭」的完成态，故按已关闭占比计算
     * @param journalCount    日志条数
     * @param entryCount      日志条条数
     * @param taskSeries      近若干天的任务时间分布，供图表用
     */
    public record ObjectiveData(
            long taskTotal,
            long taskInProgress,
            long taskClosed,
            double closedRatio,
            long journalCount,
            long entryCount,
            List<DayCount> taskSeries) {
    }

    /** 某一日的一个计数，供折线/柱状图用。 */
    public record DayCount(String date, long count) {
    }

    /**
     * 一份分析报告。
     *
     * @param portrait     用户画像
     * @param recentAdvice 近期建议
     * @param careerAdvice 职业规划建议
     */
    public record ReportView(
            Long id,
            LocalDate reportDate,
            String portrait,
            String recentAdvice,
            String careerAdvice) {
    }

    /**
     * AI 分析页面的整体呈现：客观数据 + 模型给出的报告。
     *
     * <p>{@code report} 可能为空 —— 当天还没有分析。这时不编一份出来，
     * 规格要求不降级、不构建旁路。
     */
    public record InsightView(
            ObjectiveData objective,
            ReportView report,
            /** 报告为空的说明，供界面显示「还没有分析」而不是空屏。 */
            String reportUnavailableReason) {
    }
}
