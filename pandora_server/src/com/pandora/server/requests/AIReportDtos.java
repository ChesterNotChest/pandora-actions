package com.pandora.server.requests;

import java.time.LocalDate;
import java.time.Instant;

/**
 * AI 分析报告模块的请求与响应形状。
 *
 * <p>读取结果把三件事分开表达：<b>缺席</b>、<b>既有报告</b>、<b>最近一次
 * 生成的结果</b>。旧报告与「本次生成失败」因此不会混为一谈 —— 旧报告照它
 * 自己的报告日期可读，本次失败照实呈现。{@code canRetry} 是服务端按
 * 「本人 + 业务时区（默认 +08:00）今天 + 最近一次真实 FAILED + 当前仍有原文」派生的只读
 * 资格，客户端不能提交或改写。
 */
public final class AIReportDtos {

    private AIReportDtos() {
        // 形状容器，不实例化。
    }

    /** 读取结果的三种情形。 */
    public enum ReportStatus {

        /** 该持有者该日期已有报告。 */
        AVAILABLE,

        /** 该持有者存在、该日期确实没有报告。这是成功的缺席，不是 404。 */
        ABSENT;

        /** 对外字面量。 */
        public String value() {
            return name();
        }
    }

    /** 最近一次生成尝试的结局。 */
    public enum GenerationOutcome {

        /** 生成正在进行，尚未产生成功或失败结果。 */
        IN_PROGRESS,

        /** 生成成功并落库。 */
        SUCCEEDED,

        /** 模型不可用或输出不合格，本次失败。 */
        FAILED,

        /** 该日期没有已保存的原文，按规则没有调用模型。 */
        NO_CONTENT;

        /** 对外字面量。 */
        public String value() {
            return name();
        }
    }

    /**
     * 最近一次生成尝试。
     *
     * @param outcome 结局
     * @param reason  失败原因摘要；成功或无原文时为 {@code null}
     * @param at      发生时刻
     */
    public record GenerationAttempt(String outcome, String reason, Instant at) {

        /** 生成中。 */
        public static GenerationAttempt inProgress() {
            return new GenerationAttempt(GenerationOutcome.IN_PROGRESS.value(), null, now());
        }

        /** 成功。 */
        public static GenerationAttempt succeeded() {
            return new GenerationAttempt(GenerationOutcome.SUCCEEDED.value(), null, now());
        }

        /** 失败。 */
        public static GenerationAttempt failed(String reason) {
            return new GenerationAttempt(GenerationOutcome.FAILED.value(), reason, now());
        }

        /** 该日期无原文，未调用模型。 */
        public static GenerationAttempt noContent() {
            return new GenerationAttempt(GenerationOutcome.NO_CONTENT.value(), null, now());
        }

        private static Instant now() {
            return Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        }
    }

    /**
     * 报告读取结果。
     *
     * @param holderId   被分析用户
     * @param reportDate 本次查询的业务日期
     * @param status     {@link ReportStatus} 的字面量
     * @param report     报告内容；缺席时为 {@code null}
     * @param generatedAt 该份报告的生成时间（最近一次成功的落库时间）；缺席时为 {@code null}
     * @param lastAttempt 该持有者该日期最近一次生成尝试；没有尝试过时为 {@code null}
     * @param canRetry   是否满足受限重试资格；只由服务端派生，不接受客户端写入
     */
    public record ReportReadResult(
            Long holderId,
            LocalDate reportDate,
            String status,
            ReportContent report,
            Instant generatedAt,
            GenerationAttempt lastAttempt,
            boolean canRetry
    ) {
    }
}
