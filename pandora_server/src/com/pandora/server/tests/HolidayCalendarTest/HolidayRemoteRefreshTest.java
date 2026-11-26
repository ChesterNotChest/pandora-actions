package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRefreshJob;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRangeResult;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRemoteSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import com.pandora.server.services.HolidayCalendarModule.HolidayCnRemoteSource;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

class HolidayRemoteRefreshTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-06T12:00:00Z"), ZoneOffset.UTC);
    private static final String CN_BASE = "https://stub.test/holiday-cn/%d.json";
    private static final String CAL_BASE = "https://stub.test/holiday-calendar/%d.json";
    private static final List<Integer> YEARS = List.of(2026, 2027);

    private static HolidayHttpStub cnStub() {
        HolidayHttpStub stub = new HolidayHttpStub();
        stub.on(CN_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-10-01", "国庆节", true),
                HolidaySourceTestData.cnDay("2026-12-31", "旧公告", true)));
        stub.on(CN_BASE.formatted(2027), 200, HolidaySourceTestData.holidayCn(2027,
                HolidaySourceTestData.cnDay("2026-12-31", "新公告补班", false),
                HolidaySourceTestData.cnDay("2027-01-01", "元旦", true)));
        stub.on(CN_BASE.formatted(2028), 200, HolidaySourceTestData.holidayCn(2028,
                HolidaySourceTestData.cnDay("2028-01-01", "元旦", true)));
        return stub;
    }

    private static HolidayHttpStub calendarStub() {
        HolidayHttpStub stub = new HolidayHttpStub();
        stub.on(CAL_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate("2026-10-01", "备选国庆", "public_holiday"),
                HolidaySourceTestData.calendarDate("2026-10-02", "备选放假", "public_holiday")));
        stub.on(CAL_BASE.formatted(2027), 200, HolidaySourceTestData.holidayCalendar(2027,
                HolidaySourceTestData.calendarDate("2027-01-01", "备选元旦", "public_holiday")));
        stub.on(CAL_BASE.formatted(2028), 404, "");
        return stub;
    }

    private static HolidayCalendarSourcePlan plan(HolidayHttpStub cn,
                                                   HolidayHttpStub calendar) {
        return new HolidayCalendarSourcePlan(
                new HolidayCnRemoteSource("holiday-cn", CN_BASE, YEARS, cn, CLOCK),
                new HolidayCalendarRemoteSource(
                        "holiday-calendar", CAL_BASE, YEARS, calendar, CLOCK));
    }

    @Test
    void normalQueriesUseLoadedDataAndRefreshUpdatesWithoutPerDateRequests() {
        HolidayHttpStub cn = cnStub();
        HolidayHttpStub calendar = calendarStub();
        HolidayCalendarSourcePlan plan = plan(cn, calendar);
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, plan);

        assertEquals(3, cn.requestCount(), "startup loads two target years plus probe");
        assertEquals(3, calendar.requestCount(), "startup loads two target years plus probe");
        HolidayCalendarLookup.Known initial = known(service, "2026-10-01");
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST, initial.day().type());
        assertEquals("国庆节", initial.day().name());
        String initialVersion = initial.metadata().version();

        List<HolidayCalendarLookup> range = service.range(
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 2, 1));
        assertEquals(31, range.size());
        assertEquals(3, cn.requestCount(), "query must not fetch by date");
        assertEquals(3, calendar.requestCount(), "query must not fetch by date");

        cn.on(CN_BASE.formatted(2026), 200, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-10-01", "更新国庆", false),
                HolidaySourceTestData.cnDay("2026-12-31", "旧公告", true)));
        new HolidayCalendarRefreshJob(service, () -> plan).refreshNow();

        assertEquals(6, cn.requestCount(), "one bounded refresh only");
        assertEquals(6, calendar.requestCount(), "one bounded refresh only");
        HolidayCalendarLookup.Known updated = known(service, "2026-10-01");
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK, updated.day().type());
        assertEquals("更新国庆", updated.day().name());
        assertTrue(!initialVersion.equals(updated.metadata().version()),
                "source version must change when source content changes");
        assertEquals("新公告补班", known(service, "2026-12-31").day().name());
    }

    @Test
    void refreshFailureRetainsLastSuccessfulSnapshotsAndExposesError() {
        HolidayHttpStub cn = cnStub();
        HolidayHttpStub calendar = calendarStub();
        HolidayCalendarSourcePlan plan = plan(cn, calendar);
        HolidayCalendarOperations service = new HolidayCalendarOperations(CLOCK, plan);
        HolidayCalendarLookup.Known before = known(service, "2026-10-01");

        cn.failWith(new HolidayCalendarSourceException("合成主源超时"));
        calendar.failWith(new HolidayCalendarSourceException("合成备选超时"));
        new HolidayCalendarRefreshJob(service, () -> plan).refreshNow();

        HolidayCalendarLookup.Known retained = known(service, "2026-10-01");
        assertEquals(before.day().type(), retained.day().type());
        assertEquals(before.day().name(), retained.day().name());
        assertEquals(before.metadata().version(), retained.metadata().version());
        assertTrue(service.lastError().isPresent());
        assertTrue(retained.metadata().lastError() != null);
    }

    @Test
    void primaryFailureDegradesToFallbackWithDiagnostics() {
        HolidayHttpStub cn = new HolidayHttpStub();
        cn.failWith(new HolidayCalendarSourceException("合成主源不可用"));
        HolidayHttpStub calendar = calendarStub();
        HolidayCalendarOperations service = new HolidayCalendarOperations(
                CLOCK, plan(cn, calendar));

        HolidayCalendarRangeResult result = service.rangeWithDiagnostics(
                LocalDate.of(2026, 10, 1), LocalDate.of(2026, 10, 3));

        HolidayCalendarLookup.Known first = assertInstanceOf(
                HolidayCalendarLookup.Known.class, result.days().get(0));
        assertEquals("holiday-calendar", first.metadata().sourceId());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST, first.day().type());
        assertEquals("备选国庆", first.day().name());
        var degradation = result.degradation().orElseThrow();
        assertEquals("holiday-cn", degradation.primarySourceId());
        assertEquals("holiday-calendar", degradation.fallbackSourceId());
        assertEquals(1, degradation.affectedRanges().size());
        assertTrue(service.lastError().isPresent());
    }

    private static HolidayCalendarLookup.Known known(
            HolidayCalendarOperations service, String date) {
        return assertInstanceOf(
                HolidayCalendarLookup.Known.class,
                service.lookup(LocalDate.parse(date)));
    }
}
