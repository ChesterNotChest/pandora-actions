package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.MutableClock;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDataException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarErrorReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarMetadata;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarStalenessPolicy;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarUnknownReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarValidationStatus;
import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 节假日日历公共模块的单元级合同：正常工作日/周末、公告放假、补班、未知、
 * 跨年、左闭右开范围、来源/版本/覆盖/新鲜度元数据与显式过期策略。
 *
 * <p>不启动 Spring，不连数据库，不访问网络；来源全部是内存替身。
 */
class HolidayCalendarServiceTest {

    private static final LocalDate MON = LocalDate.of(2026, 1, 5);
    private static final LocalDate SUN = MON.plusDays(6);

    private static HolidayCalendarCoverage coverage(LocalDate start, int days) {
        return new HolidayCalendarCoverage(start, start.plusDays(days));
    }

    private static HolidayCalendarSource source(String sourceId,
                                                String version,
                                                Instant observedAt,
                                                HolidayCalendarCoverage coverage,
                                                HolidayCalendarEntry... entries) {
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return sourceId;
            }

            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        version, coverage, List.of(entries), observedAt);
            }
        };
    }

    private static HolidayCalendarLookup.Known known(HolidayCalendarOperations service,
                                                     LocalDate date) {
        HolidayCalendarLookup result = service.lookup(date);
        assertTrue(result instanceof HolidayCalendarLookup.Known,
                () -> "expected Known at " + date + " but was " + result);
        return (HolidayCalendarLookup.Known) result;
    }

    private static HolidayCalendarLookup.Unknown unknown(HolidayCalendarOperations service,
                                                         LocalDate date) {
        HolidayCalendarLookup result = service.lookup(date);
        assertTrue(result instanceof HolidayCalendarLookup.Unknown,
                () -> "expected Unknown at " + date + " but was " + result);
        return (HolidayCalendarLookup.Unknown) result;
    }

    @Test
    void noSourceMeansUnknown() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock);

        HolidayCalendarLookup.Unknown unknown = unknown(service, MON);
        assertEquals(HolidayCalendarUnknownReason.NO_SOURCE, unknown.reason());
        assertTrue(unknown.metadata().isEmpty());
        assertTrue(service.metadata().isEmpty());
        assertTrue(service.lastError().isEmpty());

        List<HolidayCalendarLookup> range = service.range(MON, MON.plusDays(3));
        assertEquals(3, range.size());
        assertTrue(range.stream().allMatch(result ->
                result instanceof HolidayCalendarLookup.Unknown value
                        && value.reason() == HolidayCalendarUnknownReason.NO_SOURCE
                        && value.metadata().isEmpty()));
    }

    @Test
    void normalWorkdaysAndWeekendsAreDerivedOnlyInsideExplicitCoverage() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarCoverage coverage = coverage(MON, 7);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v1", clock.instant(), coverage));

        for (int offset = 0; offset < 5; offset++) {
            assertEquals(HolidayCalendarDayType.REGULAR_WORK,
                    known(service, MON.plusDays(offset)).day().type());
        }
        assertEquals(HolidayCalendarDayType.WEEKEND_REST,
                known(service, MON.plusDays(5)).day().type());
        assertEquals(HolidayCalendarDayType.WEEKEND_REST,
                known(service, SUN).day().type());
        assertTrue(known(service, MON).day().isWorkday());
        assertTrue(known(service, SUN).day().isRestDay());

        HolidayCalendarMetadata metadata = known(service, MON).metadata();
        assertEquals("local-test", metadata.sourceId());
        assertEquals("v1", metadata.version());
        assertEquals(coverage, metadata.coverage());
        assertFalse(metadata.stale());
    }

    @Test
    void holidayRestAndMakeupWorkAreExplicit() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        LocalDate start = LocalDate.of(2026, 2, 16);
        HolidayCalendarEntry holiday = new HolidayCalendarEntry(
                LocalDate.of(2026, 2, 17), HolidayCalendarDayType.HOLIDAY_REST, "示例放假");
        HolidayCalendarEntry makeUp = new HolidayCalendarEntry(
                LocalDate.of(2026, 2, 21), HolidayCalendarDayType.MAKEUP_WORK, "示例补班");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v2", clock.instant(),
                        coverage(start, 7), holiday, makeUp));

        HolidayCalendarLookup.Known holidayResult = known(service, LocalDate.of(2026, 2, 17));
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST, holidayResult.day().type());
        assertEquals("示例放假", holidayResult.day().name());
        assertTrue(holidayResult.day().isRestDay());

        HolidayCalendarLookup.Known makeUpResult = known(service, LocalDate.of(2026, 2, 21));
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK, makeUpResult.day().type());
        assertEquals("示例补班", makeUpResult.day().name());
        assertTrue(makeUpResult.day().isWorkday());

        assertEquals(HolidayCalendarDayType.REGULAR_WORK,
                known(service, LocalDate.of(2026, 2, 16)).day().type());
    }

    @Test
    void outsideCoverageIsUnknownNotWeekend() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v1", clock.instant(), coverage(MON, 2)));

        HolidayCalendarLookup.Unknown before = unknown(service, MON.minusDays(1));
        assertEquals(HolidayCalendarUnknownReason.BEFORE_COVERAGE, before.reason());
        assertTrue(before.metadata().isPresent());

        HolidayCalendarLookup.Unknown after = unknown(service, MON.plusDays(6));
        assertEquals(HolidayCalendarUnknownReason.AFTER_COVERAGE, after.reason());
        assertTrue(after.metadata().isPresent());

        HolidayCalendarLookup.Unknown firstOutside = unknown(service, MON.plusDays(2));
        assertEquals(HolidayCalendarUnknownReason.AFTER_COVERAGE, firstOutside.reason());
    }

    @Test
    void rangeIsLeftClosedRightOpenAndCrossesYear() {
        MutableClock clock = MutableClock.utc("2025-12-01T00:00:00Z");
        HolidayCalendarCoverage coverage = new HolidayCalendarCoverage(
                LocalDate.of(2025, 12, 29), LocalDate.of(2026, 1, 5));
        HolidayCalendarEntry holiday = new HolidayCalendarEntry(
                LocalDate.of(2026, 1, 1), HolidayCalendarDayType.HOLIDAY_REST, "示例放假");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v3", clock.instant(), coverage, holiday));

        List<HolidayCalendarLookup> result = service.range(
                LocalDate.of(2025, 12, 31), LocalDate.of(2026, 1, 2));

        assertEquals(2, result.size());
        assertEquals(List.of(LocalDate.of(2025, 12, 31), LocalDate.of(2026, 1, 1)),
                result.stream().map(HolidayCalendarLookup::date).toList());
        assertEquals(HolidayCalendarDayType.REGULAR_WORK,
                known(service, LocalDate.of(2025, 12, 31)).day().type());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                known(service, LocalDate.of(2026, 1, 1)).day().type());
        assertTrue(result.stream().allMatch(value ->
                value instanceof HolidayCalendarLookup.Known known
                        && known.metadata().coverage().equals(coverage)));

        assertTrue(service.range(MON, MON).isEmpty());
        assertThrows(IllegalArgumentException.class,
                () -> service.range(MON, MON.minusDays(1)));
    }

    @Test
    void metadataRetainsSourceVersionCoverageAndFreshness() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarCoverage coverage = coverage(MON, 7);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v7", clock.instant(), coverage));

        HolidayCalendarMetadata metadata = service.metadata().orElseThrow();
        assertEquals("local-test", metadata.sourceId());
        assertEquals("v7", metadata.version());
        assertEquals(HolidayCalendarValidationStatus.VALIDATED, metadata.validationStatus());
        assertEquals(coverage, metadata.coverage());
        assertEquals(clock.instant(), metadata.observedAt());
        assertEquals(clock.instant(), metadata.loadedAt());
        assertEquals(Duration.ZERO, metadata.age());
        assertFalse(metadata.stale());
        assertNull(metadata.lastError());

        clock.advance(Duration.ofHours(2));
        HolidayCalendarMetadata aged = service.metadata().orElseThrow();
        assertEquals(metadata.observedAt(), aged.observedAt());
        assertEquals(Duration.ofHours(2), aged.age());
        assertFalse(aged.stale());
    }

    @Test
    void restartingWithOldFileDoesNotRefreshFreshness() {
        Instant observedAt = Instant.parse("2026-01-01T00:00:00Z");
        HolidayCalendarCoverage coverage = coverage(MON, 7);
        HolidayCalendarSource source = source("local-test", "v1", observedAt, coverage);
        Duration maxAge = Duration.ofDays(30);

        MutableClock firstClock = MutableClock.utc("2026-01-02T00:00:00Z");
        HolidayCalendarOperations first = new HolidayCalendarOperations(
                firstClock, source, maxAge);
        HolidayCalendarMetadata firstMetadata = first.metadata().orElseThrow();
        assertEquals(observedAt, firstMetadata.observedAt());
        assertEquals(firstClock.instant(), firstMetadata.loadedAt());
        assertEquals(Duration.ofDays(1), firstMetadata.age());
        assertFalse(firstMetadata.stale());

        MutableClock restartClock = MutableClock.utc("2026-03-01T00:00:00Z");
        HolidayCalendarOperations restarted = new HolidayCalendarOperations(
                restartClock, source, maxAge);
        HolidayCalendarMetadata restartedMetadata = restarted.metadata().orElseThrow();
        assertEquals(observedAt, restartedMetadata.observedAt());
        assertEquals(restartClock.instant(), restartedMetadata.loadedAt());
        assertEquals(Duration.ofDays(59), restartedMetadata.age());
        assertTrue(restartedMetadata.stale());
        assertEquals(HolidayCalendarUnknownReason.STALE_SNAPSHOT,
                unknown(restarted, MON).reason());
        assertTrue(restarted.lookup(
                MON, HolidayCalendarStalenessPolicy.ALLOW_STALE)
                instanceof HolidayCalendarLookup.Known);

        restartClock.advance(Duration.ofHours(1));
        restarted.refresh(source);
        HolidayCalendarMetadata reread = restarted.metadata().orElseThrow();
        assertEquals(observedAt, reread.observedAt());
        assertEquals(restartClock.instant(), reread.loadedAt());
        assertEquals(Duration.ofDays(59).plusHours(1), reread.age());
        assertTrue(reread.stale());
    }

    @Test
    void sourceIdDefaultsToUnknown() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarSource source = new HolidayCalendarSource() {
            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        "v1", coverage(MON, 1), List.of(), clock.instant());
            }
        };
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock, source);

        assertEquals("unknown", service.metadata().orElseThrow().sourceId());
    }

    @Test
    void staleSnapshotRequiresExplicitOptIn() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarCoverage coverage = coverage(MON, 7);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v1", clock.instant(), coverage),
                Duration.ofHours(1));

        assertFalse(known(service, MON).metadata().stale());

        clock.advance(Duration.ofHours(2));
        assertTrue(service.metadata().orElseThrow().stale());

        HolidayCalendarLookup.Unknown stale = unknown(service, MON);
        assertEquals(HolidayCalendarUnknownReason.STALE_SNAPSHOT, stale.reason());
        assertTrue(stale.metadata().orElseThrow().stale());

        HolidayCalendarLookup allowed = service.lookup(
                MON, HolidayCalendarStalenessPolicy.ALLOW_STALE);
        assertTrue(allowed instanceof HolidayCalendarLookup.Known);
        assertTrue(((HolidayCalendarLookup.Known) allowed).metadata().stale());

        assertTrue(service.range(MON, MON.plusDays(2)).stream().allMatch(value ->
                value instanceof HolidayCalendarLookup.Unknown unknown
                        && unknown.reason() == HolidayCalendarUnknownReason.STALE_SNAPSHOT));
        assertTrue(service.range(
                        MON, MON.plusDays(2), HolidayCalendarStalenessPolicy.ALLOW_STALE)
                .stream().allMatch(value ->
                        value instanceof HolidayCalendarLookup.Known known
                                && known.metadata().stale()));

        service.refresh(source("local-test", "v2", clock.instant(), coverage));
        assertFalse(service.metadata().orElseThrow().stale());
        assertEquals(HolidayCalendarDayType.REGULAR_WORK, known(service, MON).day().type());
    }

    @Test
    void refreshSuccessClearsPreviousError() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarCoverage coverage = coverage(MON, 7);
        HolidayCalendarEntry duplicateA = new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, "重复");
        HolidayCalendarEntry duplicateB = new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, "重复");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "bad", clock.instant(),
                        coverage, duplicateA, duplicateB));

        HolidayCalendarLookup.Unknown unknown = unknown(service, MON);
        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA, unknown.reason());
        assertTrue(unknown.metadata().isEmpty());
        assertTrue(service.lastError().isPresent());

        service.refresh(source("local-test", "good", clock.instant(), coverage));

        assertTrue(service.lastError().isEmpty());
        HolidayCalendarLookup.Known known = known(service, MON);
        assertEquals(HolidayCalendarDayType.REGULAR_WORK, known.day().type());
        assertNull(known.metadata().lastError());
    }

    @Test
    void refreshFailureKeepsLastGoodSnapshot() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarCoverage coverage = coverage(MON, 7);
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local-test", "v1", clock.instant(), coverage));
        HolidayCalendarDayType beforeType = known(service, MON).day().type();

        HolidayCalendarEntry duplicateA = new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, "重复");
        HolidayCalendarEntry duplicateB = new HolidayCalendarEntry(
                MON, HolidayCalendarDayType.HOLIDAY_REST, "重复");
        service.refresh(source("local-test", "v2-bad", clock.instant(),
                coverage, duplicateA, duplicateB));

        HolidayCalendarLookup.Known known = known(service, MON);
        assertEquals(beforeType, known.day().type());
        assertEquals("v1", known.metadata().version());
        assertNotNull(known.metadata().lastError());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                known.metadata().lastError().reason());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                service.lastError().orElseThrow().reason());
    }

    @Test
    void sourceFailureWithoutSnapshotIsUnknown() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarSource failing = new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return "offline";
            }

            @Override
            public HolidayCalendarSourceData load() {
                throw new HolidayCalendarSourceException("本地来源不可用");
            }
        };
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock, failing);

        HolidayCalendarLookup.Unknown unknown = unknown(service, MON);
        assertEquals(HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE, unknown.reason());
        assertTrue(unknown.metadata().isEmpty());
        assertTrue(service.metadata().isEmpty());
        assertEquals("offline", service.lastError().orElseThrow().sourceId());
    }

    @Test
    void dataExceptionWithoutSnapshotIsInvalidData() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarSource invalid = new HolidayCalendarSource() {
            @Override
            public HolidayCalendarSourceData load() {
                throw new HolidayCalendarDataException("覆盖不符");
            }
        };
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock, invalid);

        HolidayCalendarLookup.Unknown unknown = unknown(service, MON);
        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA, unknown.reason());
        assertTrue(unknown.metadata().isEmpty());
        assertTrue(service.metadata().isEmpty());
    }

    @Test
    void refreshInvalidSourceDirectlyPublishesErrorWithoutSnapshot() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock);
        HolidayCalendarSource invalid = () -> {
            throw new HolidayCalendarDataException("直接刷新的坏数据");
        };

        service.refresh(invalid);

        HolidayCalendarLookup.Unknown unknown = unknown(service, MON);
        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA, unknown.reason());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA,
                service.lastError().orElseThrow().reason());
        assertTrue(unknown.metadata().isEmpty());
        assertTrue(service.metadata().isEmpty());
    }

}
