package com.pandora.server.services.holiday;

import java.util.List;
import java.util.Objects;

/**
 * 一次来源加载的标准数据与冲突证据。
 *
 * <p>{@code data.entries()} 只包含可发布的不冲突日期；冲突日期只在
 * {@code conflicts} 中出现，由查询层标为 UNKNOWN。旧完整快照不会被该结果替换。
 */
public record HolidayCalendarSourceLoad(
        HolidayCalendarSourceData data,
        List<HolidayCalendarConflict> conflicts
) {

    public HolidayCalendarSourceLoad {
        Objects.requireNonNull(data, "data");
        conflicts = List.copyOf(Objects.requireNonNull(conflicts, "conflicts"));
    }
}
