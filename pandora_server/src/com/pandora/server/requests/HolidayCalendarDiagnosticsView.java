package com.pandora.server.requests;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradation;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationRange;
import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Objects;

/**
 * 仅在后端检修时使用的逐日降级诊断；前端业务不消费。
 *
 * <p>只列出本次查询中实际由备选源回答的连续日期段。主源正常、双源都没有某日、
 * 或备选源过期/不覆盖的日期不会出现在 {@code affectedRanges} 中；整个响应没有
 * 实际备选日期时不会出现本对象。字段不含来源正文、绝对路径、凭据或原始异常消息。
 */
public record HolidayCalendarDiagnosticsView(
        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "生成诊断的 UTC 时刻")
        Instant degradedAt,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "主来源标识；未配置时为 none")
        String primarySourceId,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "实际回答部分日期的备选来源标识")
        String fallbackSourceId,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "备选快照声明的取得/核验 UTC 时刻")
        Instant fallbackObservedAt,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "备选快照明确覆盖的区间")
        Coverage fallbackCoverage,

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                description = "实际由备选回答的日期段；不含主源日期和双源都未知的日期")
        List<AffectedRange> affectedRanges
) {

    public HolidayCalendarDiagnosticsView {
        Objects.requireNonNull(degradedAt, "degradedAt");
        Objects.requireNonNull(primarySourceId, "primarySourceId");
        Objects.requireNonNull(fallbackSourceId, "fallbackSourceId");
        Objects.requireNonNull(fallbackObservedAt, "fallbackObservedAt");
        Objects.requireNonNull(fallbackCoverage, "fallbackCoverage");
        affectedRanges = List.copyOf(Objects.requireNonNull(affectedRanges, "affectedRanges"));
        if (affectedRanges.isEmpty()) {
            throw new IllegalArgumentException("降级诊断不能没有实际影响范围");
        }
    }

    public static HolidayCalendarDiagnosticsView from(HolidayCalendarDegradation degradation) {
        Objects.requireNonNull(degradation, "degradation");
        HolidayCalendarCoverage coverage = degradation.fallbackCoverage();
        List<AffectedRange> ranges = degradation.affectedRanges().stream()
                .map(AffectedRange::from)
                .toList();
        return new HolidayCalendarDiagnosticsView(
                degradation.at(),
                degradation.primarySourceId(),
                degradation.fallbackSourceId(),
                degradation.fallbackObservedAt(),
                new Coverage(coverage.startInclusive(), coverage.endExclusive()),
                ranges);
    }

    /** 备选快照覆盖区间。 */
    public record Coverage(
            @Schema(type = "string", format = "date",
                    requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "覆盖起点，包含")
            LocalDate startInclusive,
            @Schema(type = "string", format = "date",
                    requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "覆盖终点，不包含")
            LocalDate endExclusive
    ) {
    }

    /** 实际由备选回答的一段日期及主源不能回答该段的真实原因。 */
    public record AffectedRange(
            @Schema(type = "string", format = "date",
                    requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "影响起点，包含")
            LocalDate startInclusive,
            @Schema(type = "string", format = "date",
                    requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "影响终点，不包含")
            LocalDate endExclusive,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "NO_PRIMARY_SOURCE/SOURCE_UNAVAILABLE/INVALID_DATA/"
                            + "STALE_SNAPSHOT/NO_COVERAGE")
            String primaryFailure
    ) {
        public static AffectedRange from(HolidayCalendarDegradationRange range) {
            return new AffectedRange(range.startInclusive(), range.endExclusive(),
                    range.primaryFailure().name());
        }
    }
}
