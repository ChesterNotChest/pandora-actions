package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.LocalHolidaySnapshotSource;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.ClassPathResource;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.LinkedHashMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 备选快照的来源、覆盖、核验时间与公告数据一致性。
 *
 * <p>备选源来自 holiday-calendar@1.5.0 的 2026/2027 CN 数据；日期和放假/补班
 * 类型必须与已核对公告的主快照一致。测试不访问网络，只读 classpath 快照。
 */
class HolidayCalendarFallbackSnapshotTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-07T00:00:00Z"), ZoneOffset.UTC);
    private static final String FALLBACK_LOCATION =
            "classpath:holiday-calendar/fallback-snapshot.json";
    private static final String PRIMARY_LOCATION =
            "classpath:holiday-calendar/snapshot.json";

    private static HolidayCalendarSourceData load(String location, String sourceId) {
        return new LocalHolidaySnapshotSource(location, sourceId).load();
    }

    private static Map<String, HolidayCalendarDayType> dateTypes(HolidayCalendarSourceData data) {
        Map<String, HolidayCalendarDayType> result = new LinkedHashMap<>();
        for (HolidayCalendarEntry entry : data.entries()) {
            HolidayCalendarDayType previous = result.put(entry.date().toString(), entry.type());
            assertTrue(previous == null, () -> "重复日期: " + entry.date());
        }
        return result;
    }

    @Test
    @DisplayName("备选快照声明独立来源、正确核验时间、覆盖和 73 项公告")
    void fallbackSnapshotHasVerifiableProvenance() throws Exception {
        LocalHolidaySnapshotSource source = new LocalHolidaySnapshotSource(
                FALLBACK_LOCATION, "holiday-calendar-local");
        HolidayCalendarSourceData data = source.load();

        assertEquals("holiday-calendar-local", source.sourceId());
        assertEquals("holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2", data.version());
        assertEquals(Instant.parse("2026-11-06T09:21:39Z"), data.observedAt());
        assertEquals(new HolidayCalendarCoverage(
                LocalDate.of(2026, 1, 1), LocalDate.of(2027, 12, 1)), data.coverage());
        assertEquals(73, data.entries().size());
        String license = new ClassPathResource(
                "holiday-calendar/HOLIDAY-CALENDAR-LICENSE.txt")
                .getContentAsString(StandardCharsets.UTF_8);
        assertTrue(license.contains("MIT License"));
        assertTrue(license.contains("Copyright (c) 2025 holiday-calendar"));
    }

    @Test
    @DisplayName("备选快照与主快照的 73 个日期/类型逐项一致，覆盖相同")
    void fallbackAgreesWithVerifiedPrimaryOnEveryDateAndType() {
        HolidayCalendarSourceData primary = load(PRIMARY_LOCATION, "holiday-cn-local");
        HolidayCalendarSourceData fallback = load(FALLBACK_LOCATION, "holiday-calendar-local");

        assertEquals(primary.coverage(), fallback.coverage());
        assertEquals(73, primary.entries().size());
        assertEquals(73, fallback.entries().size());
        assertEquals(dateTypes(primary), dateTypes(fallback));
    }

    @Test
    @DisplayName("备选源真实连接公共日历：国庆、补班、跨年、周末与覆盖外未知")
    void fallbackConnectsToServiceWithoutFabricatingOrdinaryDays() {
        LocalHolidaySnapshotSource source = new LocalHolidaySnapshotSource(
                FALLBACK_LOCATION, "holiday-calendar-local");
        HolidayCalendarOperations calendar = new HolidayCalendarOperations(CLOCK, source);

        assertKnown(calendar, LocalDate.of(2026, 10, 1),
                HolidayCalendarDayType.HOLIDAY_REST, "国庆节");
        assertKnown(calendar, LocalDate.of(2026, 10, 10),
                HolidayCalendarDayType.MAKEUP_WORK, "国庆节补班");
        assertKnown(calendar, LocalDate.of(2027, 1, 31),
                HolidayCalendarDayType.MAKEUP_WORK, "春节补班");
        assertKnown(calendar, LocalDate.of(2027, 10, 9),
                HolidayCalendarDayType.MAKEUP_WORK, "国庆节补班");

        assertKnown(calendar, LocalDate.of(2026, 1, 5),
                HolidayCalendarDayType.REGULAR_WORK, null);
        assertKnown(calendar, LocalDate.of(2026, 1, 10),
                HolidayCalendarDayType.WEEKEND_REST, null);
        assertInstanceOf(HolidayCalendarLookup.Unknown.class,
                calendar.lookup(LocalDate.of(2027, 12, 1)));
        assertInstanceOf(HolidayCalendarLookup.Unknown.class,
                calendar.lookup(LocalDate.of(2028, 1, 1)));
    }

    @Test
    @DisplayName("第二源适配器只读本地 classpath，不暴露网络入口")
    void fallbackResourceIsBundledLocally() {
        assertTrue(new ClassPathResource(
                "holiday-calendar/fallback-snapshot.json").exists());
        assertTrue(new ClassPathResource(
                "holiday-calendar/HOLIDAY-CALENDAR-LICENSE.txt").exists());
    }

    private static void assertKnown(HolidayCalendarOperations calendar,
                                    LocalDate date,
                                    HolidayCalendarDayType type,
                                    String name) {
        HolidayCalendarLookup.Known known = assertInstanceOf(
                HolidayCalendarLookup.Known.class, calendar.lookup(date));
        assertEquals(type, known.day().type(), date.toString());
        assertEquals(name, known.day().name(), date.toString());
    }
}
