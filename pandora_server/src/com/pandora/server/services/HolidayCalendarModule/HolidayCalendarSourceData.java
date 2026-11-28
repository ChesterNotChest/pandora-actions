package com.pandora.server.services.HolidayCalendarModule;


import java.time.Instant;
import java.util.List;
import java.util.Objects;

/**
 * 来源一次返回的不可变快照数据。
 *
 * <p>{@code observedAt} 与 {@code version}/{@code coverage}/{@code entries} 是同一次
 * 加载返回的不可变字段，服务不需要再向来源发起第二次时间读取，因此不会出现
 * “数据来自新文件、时间来自旧文件”的竞态。{@code coverage} 是来源对“哪些日期已知”
 * 的明确声明，不能由调用方推断；{@code entries} 只包含需要覆盖默认星期规则的异常日。
 * 没有可信时间的来源不能构造本记录，也不会被发布。构造器不访问外部资源，由
 * {@link HolidayCalendarOperations} 在加载时整体校验后再决定是否发布。
 */
public record HolidayCalendarSourceData(
        String version,
        HolidayCalendarCoverage coverage,
        List<HolidayCalendarEntry> entries,
        Instant observedAt
) {

    public HolidayCalendarSourceData {
        Objects.requireNonNull(version, "version");
        version = version.strip();
        if (version.isEmpty()) {
            throw new IllegalArgumentException("version 不能为空");
        }
        Objects.requireNonNull(coverage, "coverage");
        entries = List.copyOf(Objects.requireNonNull(entries, "entries"));
        if (observedAt == null) {
            throw new IllegalArgumentException(
                    "observedAt 不能为空；来源必须显式提供取得/核验时间");
        }
    }

}
