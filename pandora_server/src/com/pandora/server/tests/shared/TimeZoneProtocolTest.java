package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.shared.ServerClock;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/** 固定偏移配置、业务日/月边界与 API 时刻文本精度。 */
class TimeZoneProtocolTest {

    private static final Clock CLOCK = Clock.fixed(Instant.parse("2026-10-15T16:00:00Z"), ZoneOffset.UTC);

    @Test
    @DisplayName("业务时区只接受 -12:00..+14:00 的 ±HH:MM")
    void businessOffsetIsFixedAndBounded() {
        assertEquals(ZoneOffset.ofHours(8), ServerClock.parseBusinessOffset("+08:00"));
        assertEquals(ZoneOffset.ofHours(-12), ServerClock.parseBusinessOffset("-12:00"));
        assertEquals(ZoneOffset.ofHours(14), ServerClock.parseBusinessOffset("+14:00"));
        for (String invalid : new String[]{"", " ", "Asia/Shanghai", "Z", "+8:00",
                "+14:01", "-12:01", "+15:00", "+08:60", "UTC+08:00"}) {
            assertThrows(IllegalArgumentException.class,
                    () -> ServerClock.parseBusinessOffset(invalid), invalid);
        }
    }

    @Test
    @DisplayName("同一 UTC 瞬时在 +08:00 与 -07:00 属于不同业务日")
    void businessDayDependsOnConfiguredOffset() {
        assertEquals(LocalDate.of(2026, 10, 16),
                new BusinessDate(CLOCK, "+08:00").today());
        assertEquals(LocalDate.of(2026, 10, 15),
                new BusinessDate(CLOCK, "-07:00").today());
    }

    @Test
    @DisplayName("自然月边界按业务时区换算为 UTC 瞬时")
    void monthBoundaryIsConvertedToUtc() {
        BusinessTime plusEight = new BusinessTime(CLOCK, ZoneOffset.ofHours(8));
        BusinessTime minusSeven = new BusinessTime(CLOCK, ZoneOffset.ofHours(-7));

        assertEquals(Instant.parse("2026-09-30T16:00:00Z"),
                plusEight.startOfMonth(YearMonth.of(2026, 10)));
        assertEquals(Instant.parse("2026-10-01T07:00:00Z"),
                minusSeven.startOfMonth(YearMonth.of(2026, 10)));
    }

    @Test
    @DisplayName("API 时刻必须带偏移，小数位最多 3 位")
    void apiInstantRequiresOffsetAndMillis() {
        assertEquals(Instant.parse("2026-10-01T01:00:00Z"),
                BusinessTime.parseApiInstant("2026-10-01T09:00:00+08:00", "startTime"));
        assertEquals(Instant.parse("2026-10-01T01:00:00.123Z"),
                BusinessTime.parseApiInstant("2026-10-01T01:00:00.123Z", "startTime"));

        for (String invalid : new String[]{"2026-10-01T09:00:00",
                "2026-10-01T09:00:00.123000+08:00",
                "2026-10-01T09:00:00.1234+08:00",
                "2026-10-01T09:00:00+14:01",
                "2026-10-01T09:00:00-12:01",
                "2026-10-01T09:00:00+0800"}) {
            ApiException failure = assertThrows(ApiException.class,
                    () -> BusinessTime.parseApiInstant(invalid, "startTime"), invalid);
            assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
            assertEquals(true, failure.getFields().containsKey("startTime"));
        }
    }

    @Test
    @DisplayName("响应时刻固定 3 位小数 + Z")
    void outputHasFixedMillis() {
        assertEquals("2026-10-01T01:00:00.000Z",
                BusinessTime.formatInstant(Instant.parse("2026-10-01T01:00:00Z")));
        assertEquals("2026-10-01T01:00:00.123Z",
                BusinessTime.formatInstant(Instant.parse("2026-10-01T01:00:00.123Z")));
    }
}
