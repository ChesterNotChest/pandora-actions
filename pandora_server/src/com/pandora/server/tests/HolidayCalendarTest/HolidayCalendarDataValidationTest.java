package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.MutableClock;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarErrorReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarUnknownReason;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 来源坏数据的拒绝语义：任何非法数据都不能发布部分快照，没有旧快照时查询必须是
 * UNKNOWN，不能按星期伪造工作日。来源时间缺失或位于未来同样拒绝。
 */
class HolidayCalendarDataValidationTest {

    private static final LocalDate MON = LocalDate.of(2026, 1, 5);
    private static final LocalDate SAT = MON.plusDays(5);
    private static final LocalDate SUN = MON.plusDays(6);
    private static final MutableClock CLOCK = MutableClock.utc("2026-01-01T00:00:00Z");

    private static HolidayCalendarCoverage coverage(LocalDate start, int days) {
        return new HolidayCalendarCoverage(start, start.plusDays(days));
    }

    private static HolidayCalendarSource source(String version,
                                                Instant observedAt,
                                                HolidayCalendarCoverage coverage,
                                                HolidayCalendarEntry... entries) {
        return () -> new HolidayCalendarSourceData(
                version, coverage, List.of(entries), observedAt);
    }

    private static HolidayCalendarSource source(Supplier<HolidayCalendarSourceData> loader) {
        return loader::get;
    }

    private static HolidayCalendarLookup.Unknown unknown(HolidayCalendarOperations service,
                                                         LocalDate date) {
        HolidayCalendarLookup result = service.lookup(date);
        assertTrue(result instanceof HolidayCalendarLookup.Unknown,
                () -> "expected Unknown at " + date + " but was " + result);
        return (HolidayCalendarLookup.Unknown) result;
    }

    @Test
    void duplicateEntryIsInvalid() {
        HolidayCalendarEntry entry = new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, "重复");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", CLOCK.instant(), coverage(MON, 7), entry, entry));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                service.lastError().orElseThrow().reason());
        assertTrue(service.metadata().isEmpty());
    }

    @Test
    void entryOutsideCoverageIsInvalid() {
        HolidayCalendarEntry outside = new HolidayCalendarEntry(
                SUN, HolidayCalendarDayType.HOLIDAY_REST, "越界");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", CLOCK.instant(), coverage(MON, 2), outside));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }

    @Test
    void regularWorkOnWeekendIsInvalid() {
        HolidayCalendarEntry bad = new HolidayCalendarEntry(
                SAT, HolidayCalendarDayType.REGULAR_WORK, null);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", CLOCK.instant(), coverage(MON, 7), bad));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }

    @Test
    void weekendRestOnWeekdayIsInvalid() {
        HolidayCalendarEntry bad = new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.WEEKEND_REST, null);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", CLOCK.instant(), coverage(MON, 7), bad));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }

    @Test
    void holidayRestRequiresName() {
        assertThrows(IllegalArgumentException.class, () -> new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, null));
        assertThrows(IllegalArgumentException.class, () -> new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, "   "));
    }

    @Test
    void normalDayCannotCarryHolidayName() {
        assertThrows(IllegalArgumentException.class, () -> new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.REGULAR_WORK, "误标"));
        assertThrows(IllegalArgumentException.class, () -> new HolidayCalendarEntry(
                SAT, HolidayCalendarDayType.WEEKEND_REST, "误标"));
    }

    @Test
    void coverageMustBeNonEmpty() {
        assertThrows(IllegalArgumentException.class,
                () -> new HolidayCalendarCoverage(MON, MON));
        assertThrows(IllegalArgumentException.class,
                () -> new HolidayCalendarCoverage(MON, MON.minusDays(1)));
    }

    @Test
    void oversizedCoverageIsRejected() {
        HolidayCalendarCoverage huge = new HolidayCalendarCoverage(
                LocalDate.of(1500, 1, 1), LocalDate.of(2600, 1, 1));
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", CLOCK.instant(), huge));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }

    @Test
    void coverageLongerThanFiftyYearsIsAccepted() {
        HolidayCalendarCoverage longCoverage = new HolidayCalendarCoverage(
                LocalDate.of(2000, 1, 1), LocalDate.of(2061, 1, 1));
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", CLOCK.instant(), longCoverage));

        assertInstanceOf(HolidayCalendarLookup.Known.class,
                service.lookup(LocalDate.of(2050, 1, 5)));
    }

    @Test
    void missingObservedAtIsInvalid() {
        assertThrows(IllegalArgumentException.class, () -> new HolidayCalendarSourceData(
                "v1", coverage(MON, 1), List.of(), null));

        HolidayCalendarSource source = source(() -> new HolidayCalendarSourceData(
                "v1", coverage(MON, 1), List.of(), null));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, source);

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                service.lastError().orElseThrow().reason());
        assertTrue(service.metadata().isEmpty());
    }

    @Test
    void futureObservedAtIsInvalid() {
        Instant future = CLOCK.instant().plusSeconds(1);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source("v1", future, coverage(MON, 1)));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                service.lastError().orElseThrow().reason());
        assertTrue(service.metadata().isEmpty());
    }

    @Test
    void nullSourceDataIsInvalid() {
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source(() -> null));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                service.lastError().orElseThrow().reason());
    }

    @Test
    void nullCoverageIsInvalid() {
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source(() -> new HolidayCalendarSourceData(
                        "v1", null, List.of(), CLOCK.instant())));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }

    @Test
    void nullEntriesIsInvalid() {
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source(() -> new HolidayCalendarSourceData(
                        "v1", coverage(MON, 1), null, CLOCK.instant())));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }

    @Test
    void blankVersionIsInvalid() {
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, source(() -> new HolidayCalendarSourceData(
                        "   ", coverage(MON, 1), List.of(), CLOCK.instant())));

        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA,
                unknown(service, MON).reason());
    }
}
