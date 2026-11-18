package com.pandora.server.tests;

import com.pandora.server.services.holiday.HolidayCalendarDataException;
import com.pandora.server.services.holiday.HolidayCalendarDayType;
import com.pandora.server.services.holiday.HolidayCalendarLookup;
import com.pandora.server.services.holiday.HolidayCalendarService;
import com.pandora.server.services.holiday.HolidayCalendarSourceData;
import com.pandora.server.services.holiday.HolidayCalendarSourceException;
import com.pandora.server.services.holiday.HolidayCalendarSourceLoad;
import com.pandora.server.services.holiday.HolidayCalendarUnknownReason;
import com.pandora.server.services.holiday.HolidayCalendarValidationStatus;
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

    @Test
    void sourceIdDefaultsToLocalSnapshotAndTrimsConfiguredValue() {
        var defaults = new LocalHolidaySnapshotSource("classpath:holiday-calendar/snapshot.json");
        assertEquals("local-snapshot", defaults.sourceId());

        var configured = new LocalHolidaySnapshotSource(
                "  classpath:holiday-calendar/snapshot.json  ", "  verified-source  ");
        assertEquals("verified-source", configured.sourceId());
    }

    @Test
    void constructorRejectsBlankLocationAndBlankSourceId() {
        assertThrows(IllegalArgumentException.class, () -> new LocalHolidaySnapshotSource(null));
        assertThrows(IllegalArgumentException.class, () -> new LocalHolidaySnapshotSource("   "));
        assertThrows(IllegalArgumentException.class,
                () -> new LocalHolidaySnapshotSource("classpath:holiday-calendar/snapshot.json", " "));
        assertThrows(IllegalArgumentException.class,
                () -> new LocalHolidaySnapshotSource("classpath:holiday-calendar/snapshot.json", null));
    }

    @Test
    void sourceIdRemainsConfiguredAfterSuccessfulLoad() {
        var source = new LocalHolidaySnapshotSource(
                "classpath:holiday-calendar/snapshot.json", "stable-source");

        assertEquals("stable-source", source.sourceId());
        source.load();
        assertEquals("stable-source", source.sourceId(), "加载成功不能改写对外来源标识");
    }

    @Test
    void emptyEntryListIsAValidSnapshotBoundary(@TempDir Path directory) throws Exception {
        Path file = directory.resolve("empty-entries.json");
        Files.writeString(file, """
                {
                  "version": "v-empty",
                  "verifiedAt": "2026-11-06T00:00:00Z",
                  "coverage": {"startInclusive": "2026-11-02", "endExclusive": "2026-11-03"},
                  "entries": []
                }
                """);

        HolidayCalendarSourceData data = new LocalHolidaySnapshotSource(file.toString()).load();

        assertEquals("v-empty", data.version());
        assertTrue(data.entries().isEmpty());
        var calendar = new HolidayCalendarService(clock, new LocalHolidaySnapshotSource(file.toString()));
        var day = assertInstanceOf(HolidayCalendarLookup.Known.class,
                calendar.lookup(LocalDate.of(2026, 11, 2)));
        assertEquals(HolidayCalendarDayType.REGULAR_WORK, day.day().type());
    }

    @Test
    void loadRejectsNetworkAddressDirectly() {
        var source = new LocalHolidaySnapshotSource("https://example.invalid/holiday.json");
        assertThrows(HolidayCalendarDataException.class, source::load);
    }

    @Test
    void loadRejectsOversizedSnapshot(@TempDir Path directory) throws Exception {
        Path file = directory.resolve("oversized.json");
        Files.writeString(file, " ".repeat(1_048_577));

        assertThrows(HolidayCalendarDataException.class,
                () -> new LocalHolidaySnapshotSource(file.toString()).load());
    }

    @Test
    void loadRejectsNonObjectRoot(@TempDir Path directory) throws Exception {
        Path file = directory.resolve("array.json");
        Files.writeString(file, "[]");

        assertThrows(HolidayCalendarDataException.class,
                () -> new LocalHolidaySnapshotSource(file.toString()).load());
    }

    @Test
    void loadRejectsMissingCoverageOrEntries(@TempDir Path directory) throws Exception {
        Path file = directory.resolve("missing-fields.json");
        Files.writeString(file, """
                {"version":"v1","verifiedAt":"2026-11-06T00:00:00Z","entries":[]}
                """);

        assertThrows(HolidayCalendarDataException.class,
                () -> new LocalHolidaySnapshotSource(file.toString()).load());
    }

    @Test
    void loadRejectsInvalidEntryType(@TempDir Path directory) throws Exception {
        Path file = directory.resolve("bad-type.json");
        Files.writeString(file, """
                {
                  "version": "v1",
                  "verifiedAt": "2026-11-06T00:00:00Z",
                  "coverage": {"startInclusive": "2026-11-02", "endExclusive": "2026-11-03"},
                  "entries": [{"date": "2026-11-02", "type": "NOT_A_DAY_TYPE"}]
                }
                """);

        assertThrows(HolidayCalendarDataException.class,
                () -> new LocalHolidaySnapshotSource(file.toString()).load());
    }

    @Test
    void loadReportsUnreadableFileAsSourceException(@TempDir Path directory) {
        Path missing = directory.resolve("does-not-exist.json");

        assertThrows(HolidayCalendarSourceException.class,
                () -> new LocalHolidaySnapshotSource(missing.toString()).load());
    }

    @Test
    void conflictsArePreservedAsOverlayWithoutPublishingConflictEntry(
            @TempDir Path directory) throws Exception {
        Path file = directory.resolve("conflict-snapshot.json");
        Files.writeString(file, """
                {
                  "version": "conflict-v1",
                  "verifiedAt": "2026-11-06T00:00:00Z",
                  "coverage": {
                    "startInclusive": "2026-12-30",
                    "endExclusive": "2027-01-02"
                  },
                  "entries": [],
                  "conflicts": [
                    {
                      "date": "2026-12-31",
                      "existingType": "HOLIDAY_REST",
                      "existingName": "旧公告放假",
                      "candidateType": "MAKEUP_WORK",
                      "candidateName": "新公告补班",
                      "evidence": "冲突日期 2026-12-31: HOLIDAY_REST/旧公告放假 与 MAKEUP_WORK/新公告补班"
                    }
                  ]
                }
                """);
        var source = new LocalHolidaySnapshotSource(file.toString());

        assertThrows(HolidayCalendarDataException.class, source::load,
                "四字段 load() 不得静默丢弃冲突证据");
        HolidayCalendarSourceLoad loaded = source.loadWithConflicts();

        assertEquals(1, loaded.conflicts().size());
        assertEquals(LocalDate.of(2026, 12, 31), loaded.conflicts().get(0).date());
        assertTrue(loaded.data().entries().isEmpty());

        var calendar = new HolidayCalendarService(clock, source);
        HolidayCalendarLookup.Unknown conflict = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class,
                calendar.lookup(LocalDate.of(2026, 12, 31)));
        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA, conflict.reason());
        assertTrue(conflict.metadata().orElseThrow().lastError().message()
                .contains("旧公告放假"));
        assertEquals(HolidayCalendarValidationStatus.PARTIAL,
                calendar.metadata().orElseThrow().validationStatus());
        HolidayCalendarLookup.Known normal = assertInstanceOf(
                HolidayCalendarLookup.Known.class,
                calendar.lookup(LocalDate.of(2026, 12, 30)));
        assertEquals(HolidayCalendarDayType.REGULAR_WORK, normal.day().type());
    }
}
