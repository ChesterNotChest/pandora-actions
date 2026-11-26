package com.pandora.server.services.HolidayCalendarModule;


import java.time.Duration;
import java.time.Instant;
import java.util.Objects;

/**
 * 当前快照的来源、版本、验证状态、覆盖与新鲜度元数据。
 *
 * <p>{@code observedAt} 是来源声明的取得/核验时间，{@code age} 按它计算；
 * {@code loadedAt} 只是本地加载时间，仅作加载元数据，不能用来把旧文件刷新成新鲜。
 * {@code stale} 表示已超过服务配置的可用期限，或当前时钟早于 {@code observedAt}
 * （无法安全判断新鲜度）。{@code lastError} 非空表示最近一次刷新失败，但当前快照
 * 仍可能是上一份完整数据。
 */
public record HolidayCalendarMetadata(
        String sourceId,
        String version,
        HolidayCalendarValidationStatus validationStatus,
        HolidayCalendarCoverage coverage,
        Instant observedAt,
        Instant loadedAt,
        Duration age,
        boolean stale,
        HolidayCalendarError lastError
) {

    public HolidayCalendarMetadata {
        Objects.requireNonNull(sourceId, "sourceId");
        Objects.requireNonNull(version, "version");
        Objects.requireNonNull(validationStatus, "validationStatus");
        Objects.requireNonNull(coverage, "coverage");
        Objects.requireNonNull(observedAt, "observedAt");
        Objects.requireNonNull(loadedAt, "loadedAt");
        Objects.requireNonNull(age, "age");
        if (age.isNegative()) {
            throw new IllegalArgumentException("age 不能为负");
        }
    }
}
