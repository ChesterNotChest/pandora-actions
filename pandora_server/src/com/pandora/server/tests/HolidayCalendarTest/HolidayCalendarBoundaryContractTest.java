package com.pandora.server.tests.HolidayCalendarTest;
import com.pandora.server.tests.shared.MutableClock;


import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDataException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarErrorReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRangeResult;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarStalenessPolicy;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarUnknownReason;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;

/**
 * 节假日服务重载与边界的补充合同：精确新鲜度阈值、显式过期策略、空范围、
 * 逆序范围、主备元数据选择与错误优先级。
 *
 * <p>不访问网络或数据库；来源与时钟全部为测试替身。业务事实仍以
 * {@code backend--holiday-calendar} 的“未知不伪造”“覆盖外未知”“主备降级可审计”
 * 为准，不用 NPE 冒充业务异常。
 */
public class HolidayCalendarBoundaryContractTest {

    private static final LocalDate MON = LocalDate.of(2026, 1, 5);

    private static HolidayCalendarCoverage coverage(LocalDate start, int days) {
        return new HolidayCalendarCoverage(start, start.plusDays(days));
    }

    private static HolidayCalendarSource source(String sourceId,
                                                String version,
                                                Instant observedAt,
                                                HolidayCalendarCoverage coverage) {
        return new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return sourceId;
            }

            @Override
            public HolidayCalendarSourceData load() {
                return new HolidayCalendarSourceData(
                        version, coverage, List.of(), observedAt);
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
                throw new com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException(
                        "来源不可用");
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
                throw new HolidayCalendarDataException("来源数据非法");
            }
        };
    }

    @Test
    @DisplayName("单日查询与显式策略在 maxAge 恰好相等时仍新鲜，超过 1ms 才过期")
    void lookupSwitchesExactlyAtFreshnessBoundary() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local", "v1", clock.instant(), coverage(MON, 7)),
                Duration.ofHours(1));

        HolidayCalendarLookup.Known fresh = assertInstanceOf(
                HolidayCalendarLookup.Known.class, service.lookup(MON));
        assertFalse(fresh.metadata().stale());

        clock.advance(Duration.ofHours(1));
        HolidayCalendarLookup.Known exact = assertInstanceOf(
                HolidayCalendarLookup.Known.class, service.lookup(MON));
        assertFalse(exact.metadata().stale(), "age == maxAge 仍属于可用范围");
        assertEquals(Duration.ofHours(1), exact.metadata().age());

        clock.advance(Duration.ofMillis(1));
        HolidayCalendarLookup.Unknown stale = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, service.lookup(MON));
        assertEquals(HolidayCalendarUnknownReason.STALE_SNAPSHOT, stale.reason());
        assertTrue(stale.metadata().orElseThrow().stale());

        HolidayCalendarLookup.Known allowed = assertInstanceOf(
                HolidayCalendarLookup.Known.class,
                service.lookup(MON, HolidayCalendarStalenessPolicy.ALLOW_STALE));
        assertTrue(allowed.metadata().stale());
        assertEquals(HolidayCalendarDayType.REGULAR_WORK, allowed.day().type());
    }

    @Test
    @DisplayName("policy 重载直接调用：等值新鲜、+1ms 拒绝、ALLOW_STALE 可读")
    void policyOverloadAppliesExactFreshnessBoundaryDirectly() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local", "v1", clock.instant(), coverage(MON, 7)),
                Duration.ofHours(1));

        HolidayCalendarLookup.Known initial = assertInstanceOf(
                HolidayCalendarLookup.Known.class,
                service.lookup(MON, HolidayCalendarStalenessPolicy.REQUIRE_FRESH));
        assertFalse(initial.metadata().stale());

        clock.advance(Duration.ofHours(1));
        HolidayCalendarLookup.Known exact = assertInstanceOf(
                HolidayCalendarLookup.Known.class,
                service.lookup(MON, HolidayCalendarStalenessPolicy.REQUIRE_FRESH));
        assertFalse(exact.metadata().stale(), "age == maxAge 仍属于可用范围");

        clock.advance(Duration.ofMillis(1));
        HolidayCalendarLookup.Unknown stale = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class,
                service.lookup(MON, HolidayCalendarStalenessPolicy.REQUIRE_FRESH));
        assertEquals(HolidayCalendarUnknownReason.STALE_SNAPSHOT, stale.reason());

        HolidayCalendarLookup.Known allowed = assertInstanceOf(
                HolidayCalendarLookup.Known.class,
                service.lookup(MON, HolidayCalendarStalenessPolicy.ALLOW_STALE));
        assertTrue(allowed.metadata().stale());
    }

    @Test
    @DisplayName("带策略范围：允许过期时可读；空范围成功；逆序范围拒绝")
    void policyRangeHandlesStaleEmptyAndReversedBounds() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("local", "v1", clock.instant(), coverage(MON, 7)),
                Duration.ofHours(1));
        clock.advance(Duration.ofHours(2));

        List<HolidayCalendarLookup> allowed = service.range(
                MON, MON.plusDays(2), HolidayCalendarStalenessPolicy.ALLOW_STALE);
        assertEquals(2, allowed.size());
        assertTrue(allowed.stream().allMatch(result ->
                result instanceof HolidayCalendarLookup.Known known && known.metadata().stale()));

        assertTrue(service.range(MON, MON, HolidayCalendarStalenessPolicy.ALLOW_STALE).isEmpty());
        assertThrows(IllegalArgumentException.class,
                () -> service.range(MON, MON.minusDays(1),
                        HolidayCalendarStalenessPolicy.ALLOW_STALE));
    }

    @Test
    @DisplayName("无策略诊断范围：空范围无诊断；逆序范围拒绝；正常范围保留逐日诊断")
    void diagnosticsRangeHandlesEmptyNormalAndReversedBounds() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarSource primary = source("primary", "P", clock.instant(),
                coverage(MON, 1));
        HolidayCalendarSource fallback = source("fallback", "F", clock.instant(),
                coverage(MON.plusDays(1), 1));
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock,
                new HolidayCalendarSourcePlan(primary, fallback));

        HolidayCalendarRangeResult normal = service.rangeWithDiagnostics(MON, MON.plusDays(3));
        assertEquals(3, normal.days().size());
        assertInstanceOf(HolidayCalendarLookup.Known.class, normal.days().get(0));
        assertInstanceOf(HolidayCalendarLookup.Known.class, normal.days().get(1));
        assertEquals("fallback",
                assertInstanceOf(HolidayCalendarLookup.Known.class, normal.days().get(1))
                        .metadata().sourceId());
        assertInstanceOf(HolidayCalendarLookup.Unknown.class, normal.days().get(2));

        HolidayCalendarRangeResult empty = service.rangeWithDiagnostics(MON, MON);
        assertTrue(empty.days().isEmpty());
        assertTrue(empty.degradation().isEmpty());

        assertThrows(IllegalArgumentException.class,
                () -> service.rangeWithDiagnostics(MON, MON.minusDays(1)));
    }

    @Test
    @DisplayName("带策略诊断范围：允许过期时回到过期主源；要求新鲜时报 UNKNOWN；空范围成功")
    void diagnosticsPolicyHonorsStaleOptIn() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, source("stale-primary", "P", clock.instant(), coverage(MON, 4)),
                Duration.ofHours(1));
        clock.advance(Duration.ofHours(2));

        HolidayCalendarRangeResult freshOnly = service.rangeWithDiagnostics(
                MON, MON.plusDays(2), HolidayCalendarStalenessPolicy.REQUIRE_FRESH);
        assertTrue(freshOnly.days().stream().allMatch(result ->
                result instanceof HolidayCalendarLookup.Unknown unknown
                        && unknown.reason() == HolidayCalendarUnknownReason.STALE_SNAPSHOT));
        assertTrue(freshOnly.degradation().isEmpty());

        HolidayCalendarRangeResult allowStale = service.rangeWithDiagnostics(
                MON, MON.plusDays(2), HolidayCalendarStalenessPolicy.ALLOW_STALE);
        assertEquals(2, allowStale.days().size());
        assertTrue(allowStale.days().stream().allMatch(result ->
                result instanceof HolidayCalendarLookup.Known known && known.metadata().stale()));
        assertTrue(allowStale.degradation().isEmpty());

        assertTrue(service.rangeWithDiagnostics(
                MON, MON, HolidayCalendarStalenessPolicy.ALLOW_STALE).days().isEmpty());
        assertThrows(IllegalArgumentException.class,
                () -> service.rangeWithDiagnostics(MON, MON.minusDays(1),
                        HolidayCalendarStalenessPolicy.ALLOW_STALE));
    }

    @Test
    @DisplayName("元数据优先新鲜备选；主备都过期时保留主源，而不是声称备选仍新鲜")
    void metadataPrefersFreshFallbackThenFallsBackToStalePrimary() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarSourcePlan plan = new HolidayCalendarSourcePlan(
                source("primary-stale", "P", clock.instant().minus(Duration.ofHours(3)),
                        coverage(MON, 4)),
                source("fallback-fresh", "F", clock.instant().minus(Duration.ofMinutes(1)),
                        coverage(MON, 4)));
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                clock, plan, Duration.ofHours(1));

        var freshFallback = service.metadata().orElseThrow();
        assertEquals("fallback-fresh", freshFallback.sourceId());
        assertFalse(freshFallback.stale());

        clock.advance(Duration.ofHours(2));
        var allStale = service.metadata().orElseThrow();
        assertEquals("primary-stale", allStale.sourceId());
        assertTrue(allStale.stale());
    }

    @Test
    @DisplayName("主源缺席时 lastError 暴露备选源错误，不把失败伪装成无错误")
    void lastErrorFallsBackToFallbackErrorWhenPrimaryIsAbsent() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock,
                new HolidayCalendarSourcePlan(null, invalid("fallback-invalid")));

        var error = service.lastError().orElseThrow();
        assertEquals("fallback-invalid", error.sourceId());
        assertEquals(HolidayCalendarErrorReason.INVALID_DATA, error.reason());
    }

    @Test
    @DisplayName("主源缺席、备选可用时同时发布备选元数据并回答覆盖内日期")
    void missingPrimaryPublishesFallbackMetadata() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock,
                new HolidayCalendarSourcePlan(null,
                        source("fallback-only", "F", clock.instant(), coverage(MON, 2))));

        var lookup = assertInstanceOf(HolidayCalendarLookup.Known.class, service.lookup(MON));
        assertEquals("fallback-only", lookup.metadata().sourceId());
        assertEquals("fallback-only", service.metadata().orElseThrow().sourceId());
        assertTrue(service.lastError().isEmpty());
    }

    @Test
    @DisplayName("主源不可用且备选也无快照时 UNKNOWN，而不是抛异常或伪造普通日")
    void primaryUnavailableWithoutFallbackStaysUnknown() {
        MutableClock clock = MutableClock.utc("2026-01-01T00:00:00Z");
        HolidayCalendarOperations service = new HolidayCalendarOperations(clock,
                new HolidayCalendarSourcePlan(unavailable("primary-offline"), null));

        HolidayCalendarLookup.Unknown unknown = assertInstanceOf(
                HolidayCalendarLookup.Unknown.class, service.lookup(MON));
        assertEquals(HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE, unknown.reason());
        assertTrue(unknown.metadata().isEmpty());
        assertEquals(HolidayCalendarErrorReason.SOURCE_UNAVAILABLE,
                service.lastError().orElseThrow().reason());
    }
}
