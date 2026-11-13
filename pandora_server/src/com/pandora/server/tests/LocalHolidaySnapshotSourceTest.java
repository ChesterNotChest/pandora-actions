package com.pandora.server.tests;

import com.pandora.server.services.holiday.HolidayCalendarDayType;
import com.pandora.server.services.holiday.HolidayCalendarLookup;
import com.pandora.server.services.holiday.HolidayCalendarService;
import com.pandora.server.services.holiday.HolidayCalendarSourceData;
import com.pandora.server.services.holiday.LocalHolidaySnapshotSource;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.*;

class LocalHolidaySnapshotSourceTest {
    private final Clock clock = Clock.fixed(Instant.parse("2026-11-07T00:00:00Z"), ZoneOffset.UTC);

    @Test
    void bundledSnapshotConnectsHolidayAndMakeupDaysToPublicService() {
        var source = new LocalHolidaySnapshotSource("classpath:holiday-calendar/snapshot.json");
        HolidayCalendarSourceData data = source.load();
        assertEquals(Instant.parse("2026-11-06T08:35:36Z"), data.observedAt());
        var calendar = new HolidayCalendarService(clock, source);
        var holiday = assertInstanceOf(HolidayCalendarLookup.Known.class,
                calendar.lookup(LocalDate.of(2026, 10, 1)));
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST, holiday.day().type());
        var makeup = assertInstanceOf(HolidayCalendarLookup.Known.class,
                calendar.lookup(LocalDate.of(2026, 10, 10)));
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK, makeup.day().type());
        var nextYearMakeup = assertInstanceOf(HolidayCalendarLookup.Known.class,
                calendar.lookup(LocalDate.of(2027, 1, 31)));
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK, nextYearMakeup.day().type());
        assertInstanceOf(HolidayCalendarLookup.Unknown.class,
                calendar.lookup(LocalDate.of(2027, 12, 1)));
        assertInstanceOf(HolidayCalendarLookup.Unknown.class,
                calendar.lookup(LocalDate.of(2028, 1, 1)));
    }

    @Test
    void missingOrInvalidSnapshotNeverInventsOrdinaryDays(@TempDir Path directory) throws Exception {
        Path file = directory.resolve("invalid.json");
        Files.writeString(file, "{\"version\":\"old\",\"entries\":[]}");
        var calendar = new HolidayCalendarService(clock, new LocalHolidaySnapshotSource(file.toString()));
        assertInstanceOf(HolidayCalendarLookup.Unknown.class, calendar.lookup(LocalDate.of(2026, 10, 1)));
        assertTrue(calendar.lastError().isPresent());
    }

    @Test
    void networkAddressesCannotBecomeRuntimeDataSources() {
        var calendar = new HolidayCalendarService(clock,
                new LocalHolidaySnapshotSource("https://example.invalid/holiday.json"));
        assertInstanceOf(HolidayCalendarLookup.Unknown.class, calendar.lookup(LocalDate.of(2026, 10, 1)));
        assertTrue(calendar.lastError().isPresent());
    }
}
