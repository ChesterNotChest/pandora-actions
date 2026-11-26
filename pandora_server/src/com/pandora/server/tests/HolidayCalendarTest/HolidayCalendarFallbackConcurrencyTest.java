package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationRange;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRangeResult;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * 主备快照对在并发刷新时原子替换：同一范围不会混用两代主备快照，
 * 逐日来源与 affectedRanges 必须来自同一代计划。
 */
class HolidayCalendarFallbackConcurrencyTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-06T10:00:00Z"), ZoneOffset.UTC);
    private static final LocalDate MON = LocalDate.of(2026, 10, 5);
    private static final LocalDate TUE = MON.plusDays(1);
    private static final LocalDate WED = MON.plusDays(2);

    private static HolidayCalendarSource source(String sourceId,
                                                String version,
                                                HolidayCalendarCoverage coverage,
                                                LocalDate holidayDate,
                                                String holidayName) {
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return sourceId;
            }

            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        version,
                        coverage,
                        List.of(new HolidayCalendarEntry(
                                holidayDate,
                                HolidayCalendarDayType.HOLIDAY_REST,
                                holidayName)),
                        Instant.parse("2026-11-06T09:59:00Z"));
            }
        };
    }

    private static HolidayCalendarLookup.Known known(HolidayCalendarLookup lookup) {
        return assertInstanceOf(HolidayCalendarLookup.Known.class, lookup);
    }

    @Test
    void refreshPublishesPrimaryAndFallbackPairOnlyAfterBothLoad() throws Exception {
        HolidayCalendarSourcePlan planA = new HolidayCalendarSourcePlan(
                source("primary-a", "P-A", new HolidayCalendarCoverage(MON, TUE),
                        MON, "A-主源"),
                source("fallback-a", "F-A", new HolidayCalendarCoverage(TUE, WED),
                        TUE, "A-备选"));

        CountDownLatch primaryLoadStarted = new CountDownLatch(1);
        CountDownLatch releasePrimaryLoad = new CountDownLatch(1);
        HolidayCalendarSource blockingPrimaryB = new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return "primary-b";
            }

            @Override
            public HolidayCalendarSourceData load() {
                primaryLoadStarted.countDown();
                try {
                    if (!releasePrimaryLoad.await(5, TimeUnit.SECONDS)) {
                        throw new IllegalStateException("blocking primary load timed out");
                    }
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException("blocking primary load interrupted", ex);
                }
                return new HolidayCalendarSourceData(
                        "P-B",
                        new HolidayCalendarCoverage(TUE, WED),
                        List.of(new HolidayCalendarEntry(
                                TUE, HolidayCalendarDayType.HOLIDAY_REST, "B-主源")),
                        Instant.parse("2026-11-06T09:59:00Z"));
            }
        };
        HolidayCalendarSourcePlan planB = new HolidayCalendarSourcePlan(
                blockingPrimaryB,
                source("fallback-b", "F-B", new HolidayCalendarCoverage(MON, TUE),
                        MON, "B-备选"));

        Logger serviceLogger = (Logger) LoggerFactory.getLogger(HolidayCalendarOperations.class);
        Level previousLevel = serviceLogger.getLevel();
        serviceLogger.setLevel(Level.OFF);

        ExecutorService pool = Executors.newSingleThreadExecutor();
        Future<?> refresh = null;
        try {
            HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, planA);
            refresh = pool.submit(() -> {
                service.refresh(planB);
                return null;
            });

            assertTrue(primaryLoadStarted.await(5, TimeUnit.SECONDS));
            HolidayCalendarRangeResult beforePublish = service.rangeWithDiagnostics(MON, WED);
            assertEquals("primary-a",
                    known(beforePublish.days().get(0)).metadata().sourceId());
            assertEquals("P-A",
                    known(beforePublish.days().get(0)).metadata().version());
            assertEquals("fallback-a",
                    known(beforePublish.days().get(1)).metadata().sourceId());
            assertEquals("F-A",
                    known(beforePublish.days().get(1)).metadata().version());
            assertEquals(List.of(new HolidayCalendarDegradationRange(
                            TUE, WED, HolidayCalendarDegradationReason.NO_COVERAGE)),
                    beforePublish.degradation().orElseThrow().affectedRanges());

            releasePrimaryLoad.countDown();
            refresh.get(5, TimeUnit.SECONDS);

            HolidayCalendarRangeResult afterPublish = service.rangeWithDiagnostics(MON, WED);
            assertEquals("fallback-b",
                    known(afterPublish.days().get(0)).metadata().sourceId());
            assertEquals("F-B",
                    known(afterPublish.days().get(0)).metadata().version());
            assertEquals("primary-b",
                    known(afterPublish.days().get(1)).metadata().sourceId());
            assertEquals("P-B",
                    known(afterPublish.days().get(1)).metadata().version());
            assertEquals(List.of(new HolidayCalendarDegradationRange(
                            MON, TUE, HolidayCalendarDegradationReason.NO_COVERAGE)),
                    afterPublish.degradation().orElseThrow().affectedRanges());
        } finally {
            releasePrimaryLoad.countDown();
            if (refresh != null && !refresh.isDone()) {
                refresh.cancel(true);
            }
            pool.shutdownNow();
            serviceLogger.setLevel(previousLevel);
        }
    }

    @Test
    void concurrentRefreshNeverMixesPrimaryAndFallbackGenerations() throws Exception {
        HolidayCalendarSourcePlan planA = new HolidayCalendarSourcePlan(
                source("primary-a", "P-A", new HolidayCalendarCoverage(MON, TUE),
                        MON, "A-主源"),
                source("fallback-a", "F-A", new HolidayCalendarCoverage(TUE, WED),
                        TUE, "A-备选"));
        HolidayCalendarSourcePlan planB = new HolidayCalendarSourcePlan(
                source("primary-b", "P-B", new HolidayCalendarCoverage(TUE, WED),
                        TUE, "B-主源"),
                source("fallback-b", "F-B", new HolidayCalendarCoverage(MON, TUE),
                        MON, "B-备选"));

        Logger serviceLogger = (Logger) LoggerFactory.getLogger(HolidayCalendarOperations.class);
        Level previousLevel = serviceLogger.getLevel();
        serviceLogger.setLevel(Level.OFF);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, planA);
            Future<?> writer = pool.submit(() -> {
                start.await();
                for (int i = 0; i < 200; i++) {
                    service.refresh(i % 2 == 0 ? planB : planA);
                }
                return null;
            });
            Future<?> reader = pool.submit(() -> {
                start.await();
                for (int i = 0; i < 200; i++) {
                    HolidayCalendarRangeResult result =
                            service.rangeWithDiagnostics(MON, WED);
                    assertEquals(2, result.days().size());
                    HolidayCalendarLookup.Known monday = known(result.days().get(0));
                    HolidayCalendarLookup.Known tuesday = known(result.days().get(1));

                    if ("primary-a".equals(monday.metadata().sourceId())) {
                        assertEquals("P-A", monday.metadata().version());
                        assertEquals("fallback-a", tuesday.metadata().sourceId());
                        assertEquals("F-A", tuesday.metadata().version());
                        assertEquals(List.of(new HolidayCalendarDegradationRange(
                                        TUE, WED,
                                        HolidayCalendarDegradationReason.NO_COVERAGE)),
                                result.degradation().orElseThrow().affectedRanges());
                        assertEquals("primary-a",
                                result.degradation().orElseThrow().primarySourceId());
                    } else if ("fallback-b".equals(monday.metadata().sourceId())) {
                        assertEquals("F-B", monday.metadata().version());
                        assertEquals("primary-b", tuesday.metadata().sourceId());
                        assertEquals("P-B", tuesday.metadata().version());
                        assertEquals(List.of(new HolidayCalendarDegradationRange(
                                        MON, TUE,
                                        HolidayCalendarDegradationReason.NO_COVERAGE)),
                                result.degradation().orElseThrow().affectedRanges());
                        assertEquals("primary-b",
                                result.degradation().orElseThrow().primarySourceId());
                    } else {
                        fail("range mixed primary/fallback generations: "
                                + monday.metadata().sourceId() + " / "
                                + tuesday.metadata().sourceId());
                    }
                }
                return null;
            });

            start.countDown();
            writer.get(10, TimeUnit.SECONDS);
            reader.get(10, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
            serviceLogger.setLevel(previousLevel);
        }
    }
}
