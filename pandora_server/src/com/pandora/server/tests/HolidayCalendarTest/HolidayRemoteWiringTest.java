package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.MutableClock;

import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarFallbackConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRefreshJob;
import com.pandora.server.services.HolidayCalendarModule.HolidayRemoteSourceConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidaySnapshotSourceConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import com.pandora.server.services.HolidayCalendarModule.HolidayHttpTransport;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.core.env.MapPropertySource;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

class HolidayRemoteWiringTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-06T12:00:00Z"), ZoneOffset.UTC);
    private static final String CN_BASE = "https://stub.test/holiday-cn/%d.json";
    private static final String CAL_BASE = "https://stub.test/holiday-calendar/%d.json";

    @Test
    void remoteConfigStartsFromBootstrapThenRefreshesOrRetainsSafely() {
        HolidayHttpStub transport = new HolidayHttpStub();
        transport.failWith(new HolidayCalendarSourceException("合成启动阶段网络不可用"));

        try (var context = new AnnotationConfigApplicationContext()) {
            context.getEnvironment().getPropertySources().addFirst(new MapPropertySource(
                    "holiday-wiring-test",
                    Map.of(
                            "pandora.holiday.remote.enabled", "true",
                            "pandora.holiday.remote.holiday-cn-earliest-year", "2025",
                            "pandora.holiday.remote.holiday-calendar-earliest-year", "2025",
                            "pandora.holiday.remote.holiday-cn-url", CN_BASE,
                            "pandora.holiday.remote.holiday-calendar-url", CAL_BASE)));
            context.registerBean(Clock.class, () -> CLOCK);
            context.registerBean(BusinessDate.class,
                    () -> new BusinessDate(CLOCK, "+00:00"));
            context.registerBean(HolidayHttpTransport.class, () -> transport);
            context.register(HolidaySnapshotSourceConfig.class,
                    HolidayCalendarFallbackConfig.class,
                    HolidayRemoteSourceConfig.class,
                    HolidayCalendarConfig.class);
            context.refresh();

            HolidayCalendarOperations service = context.getBean(HolidayCalendarOperations.class);
            HolidayCalendarRefreshJob job = context.getBean(HolidayCalendarRefreshJob.class);
            assertEquals(0, transport.requestCount(),
                    "startup must use the bundled bootstrap snapshot, not the network");

            job.refreshNow();

            HolidayCalendarLookup.Known bootstrap = assertInstanceOf(
                    HolidayCalendarLookup.Known.class,
                    service.lookup(LocalDate.of(2026, 10, 1)));
            assertEquals("holiday-cn", bootstrap.metadata().sourceId());
            assertEquals("国庆节", bootstrap.day().name(),
                    "failed refresh must retain the bootstrap snapshot");
            assertTrue(service.lastError().isPresent(), "failed refresh must expose source error");
            assertEquals(2, transport.requestCount(),
                    "one failing primary and one failing fallback request");

            transport.recover();
            transport.on(CN_BASE.formatted(2025), 200, HolidaySourceTestData.holidayCn(2025,
                    HolidaySourceTestData.cnDay("2025-10-01", "历史国庆", true)));
            transport.on(CN_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCn(2026,
                    HolidaySourceTestData.cnDay("2026-10-01", "自动国庆", true)));
            transport.on(CN_BASE.formatted(2027), 404, "");
            transport.on(CAL_BASE.formatted(2025), 200, HolidaySourceTestData.holidayCalendar(2025,
                    HolidaySourceTestData.calendarDate(
                            "2025-10-01", "历史备选", "public_holiday")));
            transport.on(CAL_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCalendar(2026,
                    HolidaySourceTestData.calendarDate(
                            "2026-10-01", "备选国庆", "public_holiday")));
            transport.on(CAL_BASE.formatted(2027), 404, "");

            job.refreshNow();

            HolidayCalendarLookup.Known refreshed = assertInstanceOf(
                    HolidayCalendarLookup.Known.class,
                    service.lookup(LocalDate.of(2026, 10, 1)));
            assertEquals("holiday-cn", refreshed.metadata().sourceId());
            assertEquals(HolidayCalendarDayType.HOLIDAY_REST, refreshed.day().type());
            assertEquals("自动国庆", refreshed.day().name());
            assertEquals(8, transport.requestCount(),
                    "two failed requests plus primary/fallback earliest..current and probes");
            assertTrue(transport.requests().contains(CN_BASE.formatted(2025)));
            assertTrue(transport.requests().contains(CN_BASE.formatted(2026)));
            assertTrue(transport.requests().contains(CN_BASE.formatted(2027)));
            assertTrue(transport.requests().contains(CAL_BASE.formatted(2025)));
            assertTrue(transport.requests().contains(CAL_BASE.formatted(2026)));
            assertTrue(transport.requests().contains(CAL_BASE.formatted(2027)));
        }
    }

    @Test
    void refreshRecalculatesYearWindowAfterBusinessYearRollover() {
        MutableClock clock = MutableClock.utc("2026-12-31T12:00:00Z");
        BusinessDate businessDate = new BusinessDate(clock, "+00:00");
        HolidayHttpStub transport = new HolidayHttpStub();
        transport.on(CN_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-10-01", "国庆节", true)));
        transport.on(CN_BASE.formatted(2027), 200, HolidaySourceTestData.holidayCn(2027,
                HolidaySourceTestData.cnDay("2027-01-01", "元旦", true)));
        transport.on(CN_BASE.formatted(2028), 200, HolidaySourceTestData.holidayCn(2028,
                HolidaySourceTestData.cnDay("2028-01-01", "元旦", true)));
        transport.on(CAL_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate(
                        "2026-10-01", "备选国庆", "public_holiday")));
        transport.on(CAL_BASE.formatted(2027), 200, HolidaySourceTestData.holidayCalendar(2027,
                HolidaySourceTestData.calendarDate(
                        "2027-01-01", "备选元旦", "public_holiday")));
        transport.on(CAL_BASE.formatted(2028), 404, "");

        try (var context = new AnnotationConfigApplicationContext()) {
            context.getEnvironment().getPropertySources().addFirst(new MapPropertySource(
                    "holiday-year-rollover-test",
                    Map.of(
                            "pandora.holiday.remote.enabled", "true",
                            "pandora.holiday.remote.holiday-cn-earliest-year", "2026",
                            "pandora.holiday.remote.holiday-calendar-earliest-year", "2026",
                            "pandora.holiday.remote.holiday-cn-url", CN_BASE,
                            "pandora.holiday.remote.holiday-calendar-url", CAL_BASE)));
            context.registerBean(Clock.class, () -> clock);
            context.registerBean(BusinessDate.class, () -> businessDate);
            context.registerBean(HolidayHttpTransport.class, () -> transport);
            context.register(HolidaySnapshotSourceConfig.class,
                    HolidayCalendarFallbackConfig.class,
                    HolidayRemoteSourceConfig.class,
                    HolidayCalendarConfig.class);
            context.refresh();

            HolidayCalendarRefreshJob job = context.getBean(HolidayCalendarRefreshJob.class);
            job.refreshNow();
            assertEquals(4, transport.requestCount(),
                    "2026: primary 2026 plus 2027 probe, fallback 2026 plus 2027 probe");

            clock.advance(java.time.Duration.ofDays(1));
            job.refreshNow();
            assertEquals(10, transport.requestCount(),
                    "2027: primary 2026/2027 plus 2028 probe, fallback 2026/2027 plus 2028 probe");
            assertTrue(transport.requests().contains(CN_BASE.formatted(2028)));
            assertTrue(transport.requests().contains(CAL_BASE.formatted(2027)));
            assertTrue(transport.requests().contains(CAL_BASE.formatted(2028)));
        }
    }
}
