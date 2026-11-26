package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDataException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradation;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationRange;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRangeResult;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarStalenessPolicy;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarUnknownReason;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 主源/备选源逐日选择、影响范围诊断和日志的单元合同。
 *
 * <p>不启动 Spring，不访问网络；来源全部是内存替身。测试覆盖同次范围混合主备、
 * 主备都无该日时 UNKNOWN、主源不可用/非法/过期、备选过期、覆盖空缺、主源恢复
 * 以及重复查询日志去重。
 */
class HolidayCalendarFallbackServiceTest {

    private static final Instant NOW = Instant.parse("2026-11-06T10:00:00Z");
    private static final Clock CLOCK = Clock.fixed(NOW, ZoneOffset.UTC);
    private static final LocalDate MON = LocalDate.of(2026, 10, 5);
    private static final LocalDate TUE = MON.plusDays(1);
    private static final LocalDate WED = MON.plusDays(2);
    private static final LocalDate THU = MON.plusDays(3);
    private static final LocalDate FRI = MON.plusDays(4);

    private final Logger serviceLogger =
            (Logger) LoggerFactory.getLogger(HolidayCalendarOperations.class);
    private final ListAppender<ILoggingEvent> logs = new ListAppender<>();
    private Level previousLevel;

    @BeforeEach
    void attachLogs() {
        previousLevel = serviceLogger.getLevel();
        serviceLogger.setLevel(Level.TRACE);
        logs.start();
        serviceLogger.addAppender(logs);
    }

    @AfterEach
    void detachLogs() {
        serviceLogger.detachAppender(logs);
        logs.stop();
        logs.list.clear();
        serviceLogger.setLevel(previousLevel);
    }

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

    private static HolidayCalendarSource unavailable(String sourceId) {
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return sourceId;
            }

            @Override
            public HolidayCalendarSourceData load() {
                throw new HolidayCalendarSourceException("synthetic primary unavailable");
            }
        };
    }

    private static HolidayCalendarSource invalid(String sourceId) {
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return sourceId;
            }

            @Override
            public HolidayCalendarSourceData load() {
                throw new HolidayCalendarDataException("synthetic fallback invalid");
            }
        };
    }

    private static HolidayCalendarEntry holiday(LocalDate date, String name) {
        return new HolidayCalendarEntry(date, HolidayCalendarDayType.HOLIDAY_REST, name);
    }

    private static HolidayCalendarEntry makeup(LocalDate date, String name) {
        return new HolidayCalendarEntry(date, HolidayCalendarDayType.MAKEUP_WORK, name);
    }

    private static HolidayCalendarSourcePlan mixedPlan() {
        HolidayCalendarSource primary = source("primary-a", "P-A", NOW.minusSeconds(60),
                coverage(TUE, 1), holiday(TUE, "主源放假"));
        HolidayCalendarSource fallback = source("fallback-a", "F-A", NOW.minusSeconds(120),
                coverage(MON, 4), holiday(MON, "备选一"), makeup(WED, "备选补班"));
        return new HolidayCalendarSourcePlan(primary, fallback);
    }

    private static HolidayCalendarOperations mixedService() {
        return new HolidayCalendarOperations(CLOCK, mixedPlan());
    }

    private static HolidayCalendarLookup.Known knownAt(
            HolidayCalendarRangeResult result, int index) {
        return assertInstanceOf(HolidayCalendarLookup.Known.class, result.days().get(index));
    }

    private static void assertKnown(HolidayCalendarRangeResult result,
                                    int index,
                                    String sourceId,
                                    HolidayCalendarDayType type,
                                    String name) {
        HolidayCalendarLookup.Known known = knownAt(result, index);
        assertEquals(sourceId, known.metadata().sourceId(), "source at index " + index);
        assertEquals(type, known.day().type(), "type at index " + index);
        assertEquals(name, known.day().name(), "name at index " + index);
    }

    private boolean hasLog(Level level, String... fragments) {
        return logs.list.stream()
                .filter(event -> event.getLevel() == level)
                .map(ILoggingEvent::getFormattedMessage)
                .anyMatch(message -> {
                    for (String fragment : fragments) {
                        if (!message.contains(fragment)) {
                            return false;
                        }
                    }
                    return true;
                });
    }

    private long countLogs(Level level, String fragment) {
        return logs.list.stream()
                .filter(event -> event.getLevel() == level)
                .filter(event -> event.getFormattedMessage().contains(fragment))
                .count();
    }

    @Test
    @DisplayName("同次范围混合主备：逐日来源正确，诊断只含备选日期段")
    void mixedRangeUsesCorrectSourcePerDate() {
        HolidayCalendarOperations service = mixedService();

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, FRI);

        assertEquals(4, result.days().size());
        assertKnown(result, 0, "fallback-a", HolidayCalendarDayType.HOLIDAY_REST, "备选一");
        assertKnown(result, 1, "primary-a", HolidayCalendarDayType.HOLIDAY_REST, "主源放假");
        assertKnown(result, 2, "fallback-a", HolidayCalendarDayType.MAKEUP_WORK, "备选补班");
        assertKnown(result, 3, "fallback-a", HolidayCalendarDayType.REGULAR_WORK, null);

        HolidayCalendarDegradation degradation = result.degradation().orElseThrow();
        assertEquals(NOW, degradation.at());
        assertEquals("primary-a", degradation.primarySourceId());
        assertEquals("fallback-a", degradation.fallbackSourceId());
        assertEquals(NOW.minusSeconds(120), degradation.fallbackObservedAt());
        assertEquals(coverage(MON, 4), degradation.fallbackCoverage());
        assertEquals(List.of(
                        new HolidayCalendarDegradationRange(MON, TUE,
                                HolidayCalendarDegradationReason.NO_COVERAGE),
                        new HolidayCalendarDegradationRange(WED, FRI,
                                HolidayCalendarDegradationReason.NO_COVERAGE)),
                degradation.affectedRanges());

        assertTrue(hasLog(Level.WARN, "范围使用备选源",
                "primary=primary-a",
                "fallback=fallback-a",
                "NO_COVERAGE",
                "affectedRanges=",
                "startInclusive=2026-10-05",
                "startInclusive=2026-10-07",
                "at=2026-11-06T10:00:00Z"));
    }

    @Test
    @DisplayName("整段主源覆盖时没有诊断，也不记录范围降级日志")
    void fullyPrimaryRangeHasNoDiagnosticsOrFallbackLog() {
        HolidayCalendarOperations service = mixedService();

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(TUE, WED);

        assertKnown(result, 0, "primary-a", HolidayCalendarDayType.HOLIDAY_REST, "主源放假");
        assertTrue(result.degradation().isEmpty());
        assertFalse(hasLog(Level.WARN, "范围使用备选源"));
    }

    @Test
    @DisplayName("主备覆盖空缺/边界外返回 UNKNOWN，不虚报降级")
    void uncoveredDatesAreUnknownWithoutFakeDegradation() {
        HolidayCalendarSource primary = source("primary-gap", "P", NOW.minusSeconds(60),
                coverage(MON, 1));
        HolidayCalendarSource fallback = source("fallback-gap", "F", NOW.minusSeconds(60),
                coverage(WED, 1));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(primary, fallback));

        HolidayCalendarRangeResult gap = service.rangeWithDiagnostics(TUE, WED);
        HolidayCalendarLookup.Unknown gapUnknown = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, gap.days().get(0));
        assertEquals(HolidayCalendarUnknownReason.NO_COVERAGE, gapUnknown.reason());
        assertTrue(gap.degradation().isEmpty());

        HolidayCalendarRangeResult before = service.rangeWithDiagnostics(MON.minusDays(1), MON);
        assertEquals(HolidayCalendarUnknownReason.BEFORE_COVERAGE,
                assertInstanceOf(HolidayCalendarLookup.Unknown.class, before.days().get(0)).reason());
        assertTrue(before.degradation().isEmpty());

        HolidayCalendarRangeResult after = service.rangeWithDiagnostics(THU, FRI);
        assertEquals(HolidayCalendarUnknownReason.AFTER_COVERAGE,
                assertInstanceOf(HolidayCalendarLookup.Unknown.class, after.days().get(0)).reason());
        assertTrue(after.degradation().isEmpty());
        assertFalse(hasLog(Level.WARN, "范围使用备选源"));
    }

    @Test
    @DisplayName("主源不可用时只有备选覆盖的日期降级，覆盖外仍 UNKNOWN")
    void unavailablePrimaryFallsBackOnlyForCoveredDates() {
        HolidayCalendarSource fallback = source("fallback-only", "F", NOW.minusSeconds(60),
                coverage(MON, 2), holiday(MON, "备选放假"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"), fallback));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, THU);

        assertKnown(result, 0, "fallback-only", HolidayCalendarDayType.HOLIDAY_REST, "备选放假");
        assertKnown(result, 1, "fallback-only", HolidayCalendarDayType.REGULAR_WORK, null);
        HolidayCalendarLookup.Unknown wednesday = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, result.days().get(2));
        assertEquals(HolidayCalendarUnknownReason.AFTER_COVERAGE, wednesday.reason());

        HolidayCalendarDegradation degradation = result.degradation().orElseThrow();
        assertEquals(List.of(new HolidayCalendarDegradationRange(MON, WED,
                        HolidayCalendarDegradationReason.SOURCE_UNAVAILABLE)),
                degradation.affectedRanges());
        assertTrue(hasLog(Level.WARN, "主源当前不可用"));
        assertTrue(hasLog(Level.WARN, "范围使用备选源",
                "affectedRanges=",
                "startInclusive=2026-10-05",
                "endExclusive=2026-10-07",
                "SOURCE_UNAVAILABLE"));
    }

    @Test
    @DisplayName("主源过期时逐日使用新鲜备选；显式允许过期后才回到主源")
    void stalePrimaryUsesFallbackUnlessStaleIsExplicitlyAllowed() {
        HolidayCalendarSource primary = source("primary-stale", "P-old",
                NOW.minus(Duration.ofDays(3)), coverage(MON, 4),
                holiday(MON, "过期主源"));
        HolidayCalendarSource fallback = source("fallback-fresh", "F-new",
                NOW.minusSeconds(60), coverage(MON, 4),
                holiday(TUE, "新鲜备选"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(primary, fallback), Duration.ofDays(1));

        HolidayCalendarRangeResult freshOnly = service.rangeWithDiagnostics(MON, WED);
        assertKnown(freshOnly, 0, "fallback-fresh",
                HolidayCalendarDayType.REGULAR_WORK, null);
        assertKnown(freshOnly, 1, "fallback-fresh",
                HolidayCalendarDayType.HOLIDAY_REST, "新鲜备选");
        assertEquals(List.of(new HolidayCalendarDegradationRange(MON, WED,
                        HolidayCalendarDegradationReason.STALE_SNAPSHOT)),
                freshOnly.degradation().orElseThrow().affectedRanges());

        HolidayCalendarRangeResult allowStale = service.rangeWithDiagnostics(
                MON, WED, HolidayCalendarStalenessPolicy.ALLOW_STALE);
        assertKnown(allowStale, 0, "primary-stale",
                HolidayCalendarDayType.HOLIDAY_REST, "过期主源");
        assertKnown(allowStale, 1, "primary-stale",
                HolidayCalendarDayType.REGULAR_WORK, null);
        assertTrue(allowStale.degradation().isEmpty());
    }

    @Test
    @DisplayName("主源过期且备选只覆盖部分日期时，诊断只含实际备选日期")
    void stalePrimaryWithPartialFallbackCoverageDoesNotClaimUnknownDays() {
        HolidayCalendarSource primary = source("primary-stale", "P-old",
                NOW.minus(Duration.ofDays(3)), coverage(MON, 1),
                holiday(MON, "过期主源"));
        HolidayCalendarSource fallback = source("fallback-partial", "F", NOW.minusSeconds(60),
                coverage(TUE, 1), holiday(TUE, "备选"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(primary, fallback), Duration.ofDays(1));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, WED);

        HolidayCalendarLookup.Unknown monday = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, result.days().get(0));
        assertEquals(HolidayCalendarUnknownReason.STALE_SNAPSHOT, monday.reason());
        assertKnown(result, 1, "fallback-partial",
                HolidayCalendarDayType.HOLIDAY_REST, "备选");
        assertEquals(List.of(new HolidayCalendarDegradationRange(TUE, WED,
                        HolidayCalendarDegradationReason.STALE_SNAPSHOT)),
                result.degradation().orElseThrow().affectedRanges());
    }

    @Test
    @DisplayName("备选过期时不发布、不诊断，主备都无该日仍为 UNKNOWN")
    void staleFallbackIsNotPublishedOrDiagnosed() {
        HolidayCalendarSource fallback = source("fallback-stale", "F-old",
                NOW.minus(Duration.ofDays(3)), coverage(MON, 4));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"), fallback),
                Duration.ofDays(1));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, TUE);

        HolidayCalendarLookup.Unknown unknown = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, result.days().get(0));
        assertEquals(HolidayCalendarUnknownReason.STALE_SNAPSHOT, unknown.reason());
        assertTrue(unknown.metadata().isPresent());
        assertTrue(result.degradation().isEmpty());
        assertFalse(hasLog(Level.WARN, "范围使用备选源"));
        assertTrue(hasLog(Level.ERROR, "主备来源均无可用快照"));
    }

    @Test
    @DisplayName("主备均失败时所有日期 UNKNOWN，不产生假降级")
    void bothSourcesUnavailableWithoutFakeDegradation() {
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"),
                        invalid("fallback-invalid")));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, TUE);

        for (HolidayCalendarLookup lookup : result.days()) {
            HolidayCalendarLookup.Unknown unknown = assertInstanceOf(
                    HolidayCalendarLookup.Unknown.class, lookup);
            assertEquals(HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE, unknown.reason());
            assertTrue(unknown.metadata().isEmpty());
        }
        assertTrue(result.degradation().isEmpty());
        assertFalse(hasLog(Level.WARN, "范围使用备选源"));
        assertTrue(hasLog(Level.ERROR, "主备来源均无可用快照",
                "primary=primary-offline",
                "fallback=fallback-invalid"));
    }

    @Test
    @DisplayName("主源恢复后同范围回到主源，diagnostics 为空并记录恢复")
    void primaryRecoveryClearsRangeDiagnosticsAndLogsStateChange() {
        HolidayCalendarSource fallback = source("fallback-a", "F-A", NOW.minusSeconds(60),
                coverage(MON, 4), holiday(MON, "备选放假"));
        HolidayCalendarSourcePlan degradedPlan = new HolidayCalendarSourcePlan(
                unavailable("primary-offline"), fallback);
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, degradedPlan);

        HolidayCalendarRangeResult degraded = service.rangeWithDiagnostics(MON, WED);
        assertEquals(List.of(new HolidayCalendarDegradationRange(MON, WED,
                        HolidayCalendarDegradationReason.SOURCE_UNAVAILABLE)),
                degraded.degradation().orElseThrow().affectedRanges());
        long warningsBeforeRecovery = countLogs(Level.WARN, "范围使用备选源");
        assertEquals(1, warningsBeforeRecovery);

        HolidayCalendarSource restoredPrimary = source("primary-restored", "P-new",
                NOW.minusSeconds(30), coverage(MON, 4), holiday(MON, "恢复主源"));
        service.refresh(new HolidayCalendarSourcePlan(restoredPrimary, fallback));

        assertTrue(hasLog(Level.INFO, "主源恢复可用",
                "primary=primary-restored",
                "at=2026-11-06T10:00:00Z"));

        HolidayCalendarRangeResult restored = service.rangeWithDiagnostics(MON, WED);
        assertKnown(restored, 0, "primary-restored",
                HolidayCalendarDayType.HOLIDAY_REST, "恢复主源");
        assertKnown(restored, 1, "primary-restored",
                HolidayCalendarDayType.REGULAR_WORK, null);
        assertTrue(restored.degradation().isEmpty());
        assertEquals(warningsBeforeRecovery, countLogs(Level.WARN, "范围使用备选源"));
    }

    @Test
    @DisplayName("刷新失败不覆盖旧完整快照；主源旧覆盖外仍逐日使用备选")
    void refreshFailureRetainsPreviousCompleteSnapshot() {
        HolidayCalendarSource primary = source("primary-partial", "P-old",
                NOW.minusSeconds(60), coverage(MON, 1), holiday(MON, "主源"));
        HolidayCalendarSource fallback = source("fallback-partial", "F",
                NOW.minusSeconds(60), coverage(TUE, 1), holiday(TUE, "备选"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(primary, fallback));

        HolidayCalendarRangeResult before = service.rangeWithDiagnostics(MON, WED);
        assertKnown(before, 0, "primary-partial",
                HolidayCalendarDayType.HOLIDAY_REST, "主源");
        assertKnown(before, 1, "fallback-partial",
                HolidayCalendarDayType.HOLIDAY_REST, "备选");
        assertEquals(List.of(new HolidayCalendarDegradationRange(TUE, WED,
                        HolidayCalendarDegradationReason.NO_COVERAGE)),
                before.degradation().orElseThrow().affectedRanges());

        service.refresh(new HolidayCalendarSourcePlan(
                unavailable("primary-partial"), fallback));

        HolidayCalendarRangeResult after = service.rangeWithDiagnostics(MON, WED);
        assertKnown(after, 0, "primary-partial",
                HolidayCalendarDayType.HOLIDAY_REST, "主源");
        assertKnown(after, 1, "fallback-partial",
                HolidayCalendarDayType.HOLIDAY_REST, "备选");
        assertEquals(List.of(new HolidayCalendarDegradationRange(TUE, WED,
                        HolidayCalendarDegradationReason.NO_COVERAGE)),
                after.degradation().orElseThrow().affectedRanges());
        assertTrue(service.lastError().isPresent());
        assertTrue(knownAt(after, 0).metadata().lastError() != null);
        assertTrue(hasLog(Level.WARN, "来源刷新失败，继续使用可用完整快照",
                "primary=primary-partial",
                "REFRESH_FAILED:SOURCE_UNAVAILABLE",
                "retainedSnapshot"));
    }

    @Test
    @DisplayName("同一代状态重复查询只记录一次范围降级日志，刷新后才允许再次记录")
    void repeatedFallbackRangeLogsOncePerStateGeneration() {
        HolidayCalendarSourcePlan plan = mixedPlan();
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, plan);

        service.rangeWithDiagnostics(MON, FRI);
        assertEquals(1, countLogs(Level.WARN, "范围使用备选源"));

        service.rangeWithDiagnostics(MON, FRI);
        assertEquals(1, countLogs(Level.WARN, "范围使用备选源"));

        service.refresh(plan);
        service.rangeWithDiagnostics(MON, FRI);
        assertEquals(2, countLogs(Level.WARN, "范围使用备选源"));
    }

    @Test
    @DisplayName("同一源级影响段内的逐日/子范围查询不重复刷日志")
    void subRangeQueriesWithinSameSourceFallbackRangeLogOnce() {
        HolidayCalendarOperations service = mixedService();

        HolidayCalendarRangeResult first = service.rangeWithDiagnostics(MON, TUE);
        assertTrue(first.degradation().isPresent());
        assertEquals(1, countLogs(Level.WARN, "范围使用备选源"));

        HolidayCalendarRangeResult second = service.rangeWithDiagnostics(WED, THU);
        assertTrue(second.degradation().isPresent());
        assertEquals(1, countLogs(Level.WARN, "范围使用备选源"));
        assertTrue(hasLog(Level.WARN, "sourceFallbackRanges=",
                "startInclusive=2026-10-05",
                "startInclusive=2026-10-07"));
    }

    @Test
    @DisplayName("未配置主源时逐日使用备选，诊断原因为 NO_PRIMARY_SOURCE")
    void missingPrimaryUsesFallbackWithNoPrimaryReason() {
        HolidayCalendarSource fallback = source("fallback-only", "F", NOW.minusSeconds(60),
                coverage(MON, 2), holiday(MON, "备选"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(null, fallback));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, WED);

        assertKnown(result, 0, "fallback-only",
                HolidayCalendarDayType.HOLIDAY_REST, "备选");
        assertKnown(result, 1, "fallback-only",
                HolidayCalendarDayType.REGULAR_WORK, null);
        HolidayCalendarDegradation degradation = result.degradation().orElseThrow();
        assertEquals("none", degradation.primarySourceId());
        assertEquals(List.of(new HolidayCalendarDegradationRange(MON, WED,
                        HolidayCalendarDegradationReason.NO_PRIMARY_SOURCE)),
                degradation.affectedRanges());
        assertTrue(hasLog(Level.WARN, "primary=none",
                "NO_PRIMARY_SOURCE"));
    }

    @Test
    @DisplayName("单日 lookup 实际使用备选时也记录，且同源段只记一次")
    void lookupUsingFallbackLogsOncePerSourceRange() {
        HolidayCalendarSource fallback = source("fallback-lookup", "F", NOW.minusSeconds(60),
                coverage(MON, 4), holiday(MON, "备选"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"), fallback));

        HolidayCalendarLookup.Known monday = assertInstanceOf(
                HolidayCalendarLookup.Known.class, service.lookup(MON));
        HolidayCalendarLookup.Known tuesday = assertInstanceOf(
                HolidayCalendarLookup.Known.class, service.lookup(TUE));
        assertEquals("fallback-lookup", monday.metadata().sourceId());
        assertEquals("fallback-lookup", tuesday.metadata().sourceId());
        assertEquals(1, countLogs(Level.WARN, "范围使用备选源"));
        assertTrue(hasLog(Level.WARN, "affectedRanges=",
                "startInclusive=2026-10-05",
                "endExclusive=2026-10-06",
                "sourceFallbackRanges=",
                "startInclusive=2026-10-05",
                "endExclusive=2026-10-09"));
    }

    @Test
    @DisplayName("备选覆盖区间外仍为 UNKNOWN，不因已降级而变成普通日")
    void fallbackCoverageBoundaryRemainsUnknown() {
        HolidayCalendarSource fallback = source("fallback-small", "F", NOW.minusSeconds(60),
                coverage(MON, 1), holiday(MON, "备选"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"), fallback));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, WED);

        assertKnown(result, 0, "fallback-small",
                HolidayCalendarDayType.HOLIDAY_REST, "备选");
        HolidayCalendarLookup.Unknown tuesday = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, result.days().get(1));
        assertEquals(HolidayCalendarUnknownReason.AFTER_COVERAGE, tuesday.reason());
        assertEquals(List.of(new HolidayCalendarDegradationRange(MON, TUE,
                        HolidayCalendarDegradationReason.SOURCE_UNAVAILABLE)),
                result.degradation().orElseThrow().affectedRanges());
    }

    @Test
    @DisplayName("备选补班日保持 MAKEUP_WORK，不被降级为普通工作日")
    void fallbackPreservesMakeupWorkType() {
        HolidayCalendarSource fallback = source("fallback-makeup", "F", NOW.minusSeconds(60),
                coverage(MON, 4), makeup(TUE, "国庆节后补班"));
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"), fallback));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(TUE, WED);

        assertKnown(result, 0, "fallback-makeup",
                HolidayCalendarDayType.MAKEUP_WORK, "国庆节后补班");
    }

    @Test
    @DisplayName("直接 refresh(plan)：主备都不可用发布错误，范围不伪造降级")
    void refreshPlanBothUnavailableDirectlyPublishesErrorState() {
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK);

        service.refresh(new HolidayCalendarSourcePlan(
                unavailable("primary-direct"), invalid("fallback-direct")));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(MON, TUE);
        for (HolidayCalendarLookup lookup : result.days()) {
            HolidayCalendarLookup.Unknown unknown = assertInstanceOf(
                    HolidayCalendarLookup.Unknown.class, lookup);
            assertEquals(HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE, unknown.reason());
            assertTrue(unknown.metadata().isEmpty());
        }
        assertTrue(result.degradation().isEmpty());
        assertEquals("primary-direct", service.lastError().orElseThrow().sourceId());
    }
}
