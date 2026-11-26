package com.pandora.server.services.HolidayCalendarModule;


import java.time.LocalDate;
import java.util.Objects;
import java.util.Optional;

/**
 * 单日查询结果。未知是一等结果，不是 null，也不是 false。
 *
 * <p>已知结果一定带来源/版本/覆盖/新鲜度元数据；未知结果在存在快照时也带
 * 同一份元数据（例如日期越界或快照过期），完全没有快照时元数据为空。
 */
public sealed interface HolidayCalendarLookup {

    LocalDate date();

    /** 日期在可用快照的明确覆盖区间内，且按调用方策略可返回。 */
    record Known(LocalDate date, HolidayCalendarDay day, HolidayCalendarMetadata metadata)
            implements HolidayCalendarLookup {

        public Known {
            Objects.requireNonNull(date, "date");
            Objects.requireNonNull(day, "day");
            Objects.requireNonNull(metadata, "metadata");
            if (!date.equals(day.date())) {
                throw new IllegalArgumentException("date 与 day.date 不一致");
            }
        }
    }

    /** 没有可用快照，日期不在覆盖区间内，或快照过期且调用方要求新鲜值。 */
    record Unknown(LocalDate date,
                   HolidayCalendarUnknownReason reason,
                   Optional<HolidayCalendarMetadata> metadata)
            implements HolidayCalendarLookup {

        public Unknown {
            Objects.requireNonNull(date, "date");
            Objects.requireNonNull(reason, "reason");
            Objects.requireNonNull(metadata, "metadata");
        }
    }
}
