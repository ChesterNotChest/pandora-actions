package com.pandora.server.tests;

import com.pandora.server.services.holiday.HolidayCalendarConflict;
import com.pandora.server.services.holiday.HolidayCalendarCoverage;
import com.pandora.server.services.holiday.HolidayCalendarDayType;
import com.pandora.server.services.holiday.HolidayCalendarEntry;
import com.pandora.server.services.holiday.HolidayCalendarLookup;
import com.pandora.server.services.holiday.HolidayCalendarService;
import com.pandora.server.services.holiday.HolidayCalendarSource;
import com.pandora.server.services.holiday.HolidayCalendarSourceData;
import com.pandora.server.services.holiday.HolidayCalendarSourceLoad;
import com.pandora.server.services.holiday.HolidayCalendarUnknownReason;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 并发替换快照时，读者只能看到完整旧快照或完整新快照，不能看到部分数据。
 */
class HolidayCalendarConcurrencyTest {

    private static final LocalDate START = LocalDate.of(2026, 1, 5); // 周一
    private static final int DAYS = 5; // 周一至周五
    private static final Instant OBSERVED_AT =
            START.atStartOfDay().toInstant(ZoneOffset.UTC);

    private static HolidayCalendarSource allHolidaysSource() {
        List<HolidayCalendarEntry> entries = new ArrayList<>();
        for (int offset = 0; offset < DAYS; offset++) {
            entries.add(new HolidayCalendarEntry(
                    START.plusDays(offset),
                    HolidayCalendarDayType.HOLIDAY_REST,
                    "A"));
        }
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return "source-a";
            }

            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        "A", new HolidayCalendarCoverage(START, START.plusDays(DAYS)),
                        entries, OBSERVED_AT);
            }
        };
    }

    private static HolidayCalendarSource allWorkdaysSource() {
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return "source-b";
            }

            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        "B", new HolidayCalendarCoverage(START, START.plusDays(DAYS)),
                        List.of(), OBSERVED_AT);
            }
        };
    }

    private static HolidayCalendarSource conflictSource() {
        LocalDate conflictDate = START;
        HolidayCalendarEntry existing = new HolidayCalendarEntry(
                conflictDate, HolidayCalendarDayType.HOLIDAY_REST, "旧公告");
        HolidayCalendarEntry candidate = new HolidayCalendarEntry(
                conflictDate, HolidayCalendarDayType.MAKEUP_WORK, "新公告");
        HolidayCalendarConflict conflict = new HolidayCalendarConflict(
                conflictDate, existing, candidate,
                "冲突日期 " + conflictDate + ": HOLIDAY_REST/旧公告 与 MAKEUP_WORK/新公告");
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return "source-a";
            }

            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        "CONFLICT", new HolidayCalendarCoverage(START, START.plusDays(DAYS)),
                        List.of(), OBSERVED_AT);
            }

            @Override
            public HolidayCalendarSourceLoad loadWithConflicts() {
                return new HolidayCalendarSourceLoad(
                        new HolidayCalendarSourceData(
                                "CONFLICT",
                                new HolidayCalendarCoverage(START, START.plusDays(DAYS)),
                                List.of(), OBSERVED_AT),
                        List.of(conflict));
            }
        };
    }

    private static HolidayCalendarLookup.Known known(HolidayCalendarLookup lookup) {
        assertTrue(lookup instanceof HolidayCalendarLookup.Known,
                () -> "expected Known but was " + lookup);
        return (HolidayCalendarLookup.Known) lookup;
    }

    @Test
    void replacementNeverExposesPartialSnapshot() throws Exception {
        HolidayCalendarSource a = allHolidaysSource();
        HolidayCalendarSource b = allWorkdaysSource();
        HolidayCalendarService service = new HolidayCalendarService(
                Clock.fixed(START.atStartOfDay().toInstant(ZoneOffset.UTC), ZoneOffset.UTC), a);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<?> writer = pool.submit(() -> {
                start.await();
                for (int i = 0; i < 200; i++) {
                    service.refresh(i % 2 == 0 ? b : a);
                }
                return null;
            });

            Future<?> reader = pool.submit(() -> {
                start.await();
                for (int i = 0; i < 200; i++) {
                    List<HolidayCalendarLookup> result = service.range(
                            START, START.plusDays(DAYS));
                    assertEquals(DAYS, result.size());
                    HolidayCalendarDayType firstType = known(result.get(0)).day().type();
                    assertTrue(firstType == HolidayCalendarDayType.HOLIDAY_REST
                                    || firstType == HolidayCalendarDayType.REGULAR_WORK,
                            "unexpected first type: " + firstType);
                    for (HolidayCalendarLookup lookup : result) {
                        assertEquals(firstType, known(lookup).day().type(),
                                "range mixed two snapshots");
                    }
                }
                return null;
            });

            start.countDown();
            writer.get(10, TimeUnit.SECONDS);
            reader.get(10, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }
    }

    @Test
    void conflictOverlayIsAtomicAndRecoversToCompleteSnapshot() throws Exception {
        HolidayCalendarSource good = allHolidaysSource();
        HolidayCalendarService service = new HolidayCalendarService(
                Clock.fixed(START.atStartOfDay().toInstant(ZoneOffset.UTC), ZoneOffset.UTC), good);

        service.refresh(conflictSource());

        HolidayCalendarLookup.Unknown first = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, service.lookup(START));
        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA, first.reason());
        for (int offset = 1; offset < DAYS; offset++) {
            assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                    known(service.lookup(START.plusDays(offset))).day().type());
        }

        service.refresh(good);

        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                known(service.lookup(START)).day().type());
        assertTrue(service.lastError().isEmpty());
    }

    @Test
    void concurrentConflictRefreshNeverMixesConflictOverlayDates() throws Exception {
        HolidayCalendarSource good = allHolidaysSource();
        HolidayCalendarSource conflict = conflictSource();
        HolidayCalendarService service = new HolidayCalendarService(
                Clock.fixed(START.atStartOfDay().toInstant(ZoneOffset.UTC), ZoneOffset.UTC), good);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<?> writer = pool.submit(() -> {
                start.await();
                for (int i = 0; i < 100; i++) {
                    service.refresh(i % 2 == 0 ? conflict : good);
                }
                return null;
            });
            Future<?> reader = pool.submit(() -> {
                start.await();
                for (int i = 0; i < 100; i++) {
                    List<HolidayCalendarLookup> result = service.range(
                            START, START.plusDays(DAYS));
                    HolidayCalendarLookup first = result.get(0);
                    if (first instanceof HolidayCalendarLookup.Unknown unknown) {
                        assertEquals(HolidayCalendarUnknownReason.INVALID_DATA, unknown.reason());
                    } else {
                        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                                known(first).day().type());
                    }
                    for (int offset = 1; offset < DAYS; offset++) {
                        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                                known(result.get(offset)).day().type(),
                                "conflict overlay leaked into non-conflict date");
                    }
                }
                return null;
            });

            start.countDown();
            writer.get(10, TimeUnit.SECONDS);
            reader.get(10, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }
    }
}
