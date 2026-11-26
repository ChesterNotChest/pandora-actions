package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;
import org.junit.jupiter.api.Test;

import java.time.*;

import static org.junit.jupiter.api.Assertions.*;

/** Fixed expected instants; no reliance on machine timezone or wall-clock sleeps. */
class BusinessTimePartitionTest {
    private static final Instant NOW = Instant.parse("2026-11-17T02:03:04.123Z");
    private final BusinessTime time = new BusinessTime(Clock.fixed(NOW, ZoneOffset.UTC), ZoneOffset.ofHours(8));

    @Test void nowUsesInjectedClock() {
        assertEquals(NOW, time.now());
    }

    @Test void zoneUsesConfiguredOffset() {
        assertEquals(ZoneOffset.ofHours(8), time.zone());
    }

    @Test void dateOfNormal() {
        assertEquals(LocalDate.of(2026, 11, 17), time.dateOf(NOW));
    }

    @Test void dateOfBeforeMidnightBoundary() {
        assertEquals(LocalDate.of(2026, 11, 17), time.dateOf(Instant.parse("2026-11-17T15:59:59.999Z")));
    }

    @Test void dateOfMidnightBoundary() {
        assertEquals(LocalDate.of(2026, 11, 18), time.dateOf(Instant.parse("2026-11-17T16:00:00Z")));
    }

    @Test void dateOfOutOfRangeInstantRejected() {
        // Type-domain edge only: MIN/MAX have no representable business date in +08:00.
        assertThrows(DateTimeException.class, () -> time.dateOf(Instant.MIN));
        assertThrows(DateTimeException.class, () -> time.dateOf(Instant.MAX));
    }

    @Test void startOfDayNormal() {
        assertEquals(Instant.parse("2026-11-16T16:00:00Z"), time.startOfDay(LocalDate.of(2026, 11, 17)));
    }

    @Test void startOfDayLeapBoundary() {
        assertEquals(Instant.parse("2024-02-28T16:00:00Z"), time.startOfDay(LocalDate.of(2024, 2, 29)));
    }

    @Test void startOfDayYearBoundary() {
        assertEquals(Instant.parse("2025-12-31T16:00:00Z"), time.startOfDay(LocalDate.of(2026, 1, 1)));
    }

    @Test void startOfDayAcceptsDateRangeEdges() {
        // LocalDate.MIN/MAX stay representable after the +08:00 offset conversion.
        assertEquals(Instant.parse("-1000000000-12-31T16:00:00Z"), time.startOfDay(LocalDate.MIN));
        assertEquals(Instant.parse("+999999999-12-30T16:00:00Z"), time.startOfDay(LocalDate.MAX));
    }

    @Test void withTimeNormal() {
        assertEquals(Instant.parse("2026-11-18T02:03:04.123Z"), time.withTimeOfDayFrom(
                Instant.parse("2026-11-18T05:00:00Z"), NOW));
    }

    @Test void withTimeMillisBoundary() {
        assertEquals(Instant.parse("2026-11-18T15:59:59.999Z"), time.withTimeOfDayFrom(
                Instant.parse("2026-11-18T05:00:00Z"), Instant.parse("2026-11-17T15:59:59.999Z")));
    }

    @Test void withTimeYearBoundary() {
        // dateSource is Jan 1 locally, timeSource is 00:00:00.001 locally.
        assertEquals(Instant.parse("2025-12-31T16:00:00.001Z"), time.withTimeOfDayFrom(
                Instant.parse("2025-12-31T23:00:00Z"), Instant.parse("2026-11-17T16:00:00.001Z")));
    }

    @Test void withTimeOutOfRangeInstantRejected() {
        // Both arguments pass through the business zone; either type edge can overflow.
        assertThrows(DateTimeException.class, () -> time.withTimeOfDayFrom(Instant.MAX, NOW));
        assertThrows(DateTimeException.class, () -> time.withTimeOfDayFrom(NOW, Instant.MIN));
    }

    @Test void effectiveEndNormal() {
        assertEquals(NOW, time.effectiveEnd(NOW, false));
    }

    @Test void effectiveEndLastMillisecondBoundary() {
        Instant last = Instant.parse("2026-11-17T15:59:59.999Z");
        assertEquals(last, time.effectiveEnd(NOW, true));
        assertEquals(last, time.effectiveEnd(last, true));
    }

    @Test void effectiveEndLeapBoundary() {
        assertEquals(Instant.parse("2024-02-29T15:59:59.999Z"),
                time.effectiveEnd(Instant.parse("2024-02-29T04:00:00Z"), true));
    }

    @Test void effectiveEndAllDayOutOfRangeInstantRejected() {
        // allDay=false is a pass-through; allDay=true must resolve the next business date.
        assertEquals(Instant.MAX, time.effectiveEnd(Instant.MAX, false));
        assertThrows(DateTimeException.class, () -> time.effectiveEnd(Instant.MAX, true));
    }

    @Test void startOfMonthNormal() {
        assertEquals(Instant.parse("2026-10-31T16:00:00Z"), time.startOfMonth(YearMonth.of(2026, 11)));
    }

    @Test void startOfMonthLeapBoundary() {
        assertEquals(Instant.parse("2024-01-31T16:00:00Z"), time.startOfMonth(YearMonth.of(2024, 2)));
    }

    @Test void startOfMonthYearBoundary() {
        assertEquals(Instant.parse("2025-12-31T16:00:00Z"), time.startOfMonth(YearMonth.of(2026, 1)));
    }

    @Test void startOfMonthMaximumBoundary() {
        // Every valid YearMonth has a first day, including the type maximum.
        assertEquals(Instant.parse("+999999999-11-30T16:00:00Z"),
                time.startOfMonth(YearMonth.of(999999999, 12)));
    }

    @Test void startOfNextMonthNormal() {
        assertEquals(Instant.parse("2026-11-30T16:00:00Z"), time.startOfNextMonth(YearMonth.of(2026, 11)));
    }

    @Test void startOfNextMonthLeapBoundary() {
        assertEquals(Instant.parse("2024-02-29T16:00:00Z"), time.startOfNextMonth(YearMonth.of(2024, 2)));
    }

    @Test void startOfNextMonthYearBoundary() {
        assertEquals(Instant.parse("2026-12-31T16:00:00Z"), time.startOfNextMonth(YearMonth.of(2026, 12)));
    }

    @Test void startOfNextMonthMaximumRejected() {
        // The maximum month itself converts; there is no representable next month.
        assertThrows(DateTimeException.class,
                () -> time.startOfNextMonth(YearMonth.of(999999999, 12)));
    }

    @Test void precisionNormal() {
        assertEquals(NOW, BusinessTime.requireMillisecondPrecision(NOW, "start"));
    }

    @Test void precisionLastMillisecondBoundary() {
        Instant last = Instant.parse("2026-11-17T02:03:04.999Z");
        assertEquals(last, BusinessTime.requireMillisecondPrecision(last, "start"));
    }

    @Test void precisionSubMillisecondRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.requireMillisecondPrecision(NOW.plusNanos(1), "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
    }

    @Test void precisionNullRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.requireMillisecondPrecision(null, "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
    }

    @Test void truncateNormal() {
        assertEquals(NOW, BusinessTime.truncateToMillis(NOW));
    }

    @Test void truncateSubMillisecondBoundary() {
        assertEquals(NOW, BusinessTime.truncateToMillis(Instant.parse("2026-11-17T02:03:04.123999999Z")));
    }

    @Test void truncateNullPreserved() {
        assertNull(BusinessTime.truncateToMillis(null));
    }

    @Test void truncateKeepsInstantRangeEdges() {
        // The helper is total: it must not narrow the Instant domain.
        assertEquals(Instant.MIN, BusinessTime.truncateToMillis(Instant.MIN));
        assertEquals(Instant.parse("+1000000000-12-31T23:59:59.999Z"),
                BusinessTime.truncateToMillis(Instant.MAX));
    }

    @Test void parseInstantNormal() {
        assertEquals(NOW, BusinessTime.parseApiInstant(" 2026-11-17T10:03:04.123+08:00 ", "start"));
    }

    @Test void parseInstantOffsetBounds() {
        assertEquals(Instant.parse("2026-11-17T12:00:00Z"),
                BusinessTime.parseApiInstant("2026-11-17T00:00:00-12:00", "start"));
        assertEquals(Instant.parse("2026-11-16T10:00:00Z"),
                BusinessTime.parseApiInstant("2026-11-17T00:00:00+14:00", "start"));
    }

    @Test void parseInstantPrecisionBoundary() {
        assertEquals(Instant.parse("2026-11-17T02:03:04Z"),
                BusinessTime.parseApiInstant("2026-11-17T02:03:04Z", "start"));
        assertEquals(Instant.parse("2026-11-17T02:03:04.999Z"),
                BusinessTime.parseApiInstant("2026-11-17T02:03:04.999Z", "start"));
    }

    @Test void parseInstantMissingOffsetRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.parseApiInstant("2026-11-17T02:03:04", "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
    }

    @Test void parseInstantExcessPrecisionRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.parseApiInstant("2026-11-17T02:03:04.1234Z", "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
        assertThrows(ApiException.class,
                () -> BusinessTime.parseApiInstant("2026-11-17T02:03:04.123000Z", "start"));
    }

    @Test void parseInstantOutOfRangeOffsetRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.parseApiInstant("2026-11-17T00:00:00+14:01", "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
        assertThrows(ApiException.class,
                () -> BusinessTime.parseApiInstant("2026-11-17T00:00:00-12:01", "start"));
    }

    @Test void parseInstantMissingRejected() {
        ApiException ex = assertThrows(ApiException.class, () -> BusinessTime.parseApiInstant(null, "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
        assertThrows(ApiException.class, () -> BusinessTime.parseApiInstant("   ", "start"));
    }

    @Test void parseInstantInvalidDateRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.parseApiInstant("2026-02-30T00:00:00Z", "start"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("start"));
    }

    @Test void parseOffsetNormal() {
        assertEquals(OffsetDateTime.parse("2026-11-17T10:03:04.123+08:00"),
                BusinessTime.parseApiOffsetDateTime(" 2026-11-17T10:03:04.123+08:00 "));
    }

    @Test void parseOffsetBoundary() {
        assertEquals(ZoneOffset.ofHours(-12),
                BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00-12:00").getOffset());
        assertEquals(ZoneOffset.ofHours(14),
                BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00+14:00").getOffset());
    }

    @Test void parseOffsetPrecisionBoundary() {
        assertEquals(0, BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00Z").getNano());
        assertEquals(999_000_000, BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00.999Z").getNano());
    }

    @Test void parseOffsetMissingRejected() {
        assertThrows(IllegalArgumentException.class, () -> BusinessTime.parseApiOffsetDateTime(null));
        assertThrows(IllegalArgumentException.class,
                () -> BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00"));
    }

    @Test void parseOffsetExcessPrecisionRejected() {
        assertThrows(IllegalArgumentException.class,
                () -> BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00.1234Z"));
        assertThrows(IllegalArgumentException.class,
                () -> BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00.123000Z"));
    }

    @Test void parseOffsetOutOfRangeRejected() {
        ApiException ex = assertThrows(ApiException.class,
                () -> BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00+14:01"));
        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("time"));
        assertThrows(ApiException.class,
                () -> BusinessTime.parseApiOffsetDateTime("2026-11-17T00:00:00-12:01"));
    }

    @Test void formatNormal() {
        assertEquals("2026-11-17T02:03:04.123Z", BusinessTime.formatInstant(NOW));
    }

    @Test void formatZeroMillisecondsBoundary() {
        assertEquals("2026-11-17T00:00:00.000Z",
                BusinessTime.formatInstant(Instant.parse("2026-11-17T00:00:00Z")));
    }

    @Test void formatLastMillisecondBoundary() {
        assertEquals("2026-12-31T23:59:59.999Z",
                BusinessTime.formatInstant(Instant.parse("2026-12-31T23:59:59.999Z")));
    }

    @Test void formatOutOfRangeInstantRejected() {
        // Type-domain edge only: formatting requires a representable LocalDateTime.
        assertThrows(DateTimeException.class, () -> BusinessTime.formatInstant(Instant.MIN));
        assertThrows(DateTimeException.class, () -> BusinessTime.formatInstant(Instant.MAX));
    }
}
