package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDataException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCnRemoteSource;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class HolidayCnRemoteSourceTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-06T12:00:00Z"), ZoneOffset.UTC);
    private static final String BASE = "https://stub.test/holiday-cn/%d.json";

    private static HolidayCnRemoteSource source(HolidayHttpStub stub, int... years) {
        return new HolidayCnRemoteSource(
                "holiday-cn",
                BASE,
                Arrays.stream(years).boxed().toList(),
                stub,
                CLOCK);
    }

    private static void put(HolidayHttpStub stub, int year, String body) {
        stub.on(BASE.formatted(year), 200, body);
    }

    @Test
    void normalLoadUsesNewerYearForTypeConflictAndBoundedRequests() {
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2026, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-10-01", "国庆节", true),
                HolidaySourceTestData.cnDay("2026-12-31", "旧公告放假", true)));
        put(stub, 2027, HolidaySourceTestData.holidayCn(2027,
                HolidaySourceTestData.cnDay("2026-12-31", "新公告补班", false),
                HolidaySourceTestData.cnDay("2027-01-01", "元旦", true)));
        put(stub, 2028, HolidaySourceTestData.holidayCn(2028,
                HolidaySourceTestData.cnDay("2028-01-01", "元旦", true)));

        HolidayCalendarSourceData data = source(stub, 2026, 2027).load();

        assertEquals(LocalDate.of(2026, 1, 1), data.coverage().startInclusive());
        assertEquals(LocalDate.of(2028, 1, 1), data.coverage().endExclusive());
        HolidayCalendarEntry conflictDate = entry(data, "2026-12-31");
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK, conflictDate.type());
        assertEquals("新公告补班", conflictDate.name());
        assertEquals(1L, data.entries().stream()
                .filter(entry -> entry.date().equals(LocalDate.of(2026, 12, 31)))
                .count());
        assertEquals(3, stub.requestCount(), "two years plus one completeness probe");
        assertTrue(data.version().startsWith("holiday-cn-remote-2026-2027-"));
    }

    @Test
    void newerYearWinsNameConflictForSameType() {
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2026, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-12-31", "旧名称", true),
                HolidaySourceTestData.cnDay("2026-10-01", "国庆节", true)));
        put(stub, 2027, HolidaySourceTestData.holidayCn(2027,
                HolidaySourceTestData.cnDay("2026-12-31", "新名称", true),
                HolidaySourceTestData.cnDay("2027-01-01", "元旦", true)));
        stub.on(BASE.formatted(2028), 404, "");

        HolidayCalendarSourceData data = source(stub, 2026, 2027).load();

        HolidayCalendarEntry entry = entry(data, "2026-12-31");
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST, entry.type());
        assertEquals("新名称", entry.name());
    }

    @Test
    void unpublishedNextYearCapsCoverageAtDecemberFirst() {
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2026, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-10-01", "国庆节", true)));
        put(stub, 2027, HolidaySourceTestData.holidayCn(2027,
                HolidaySourceTestData.cnDay("2027-01-01", "元旦", true)));
        stub.on(BASE.formatted(2028), 404, "");

        HolidayCalendarSourceData data = source(stub, 2026, 2027).load();

        assertEquals(LocalDate.of(2027, 12, 1), data.coverage().endExclusive());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(data, "2027-01-01").type());
        assertEquals(3, stub.requestCount());
    }

    @Test
    void requiredYearFailuresAreSourceErrorsAndDoNotPublishPartialData() {
        HolidayHttpStub notFound = new HolidayHttpStub();
        notFound.on(BASE.formatted(2026), 404, "");
        assertThrows(HolidayCalendarSourceException.class,
                () -> source(notFound, 2026, 2027).load());

        HolidayHttpStub serverError = new HolidayHttpStub();
        serverError.on(BASE.formatted(2026), 500, "upstream error");
        assertThrows(HolidayCalendarSourceException.class,
                () -> source(serverError, 2026, 2027).load());

        HolidayHttpStub transportFailure = new HolidayHttpStub();
        transportFailure.failWith(new HolidayCalendarSourceException("合成超时"));
        assertThrows(HolidayCalendarSourceException.class,
                () -> source(transportFailure, 2026, 2027).load());
    }

    @Test
    void malformedOrIncompleteAnnualDataIsRejected() {
        HolidayHttpStub emptyDays = new HolidayHttpStub();
        put(emptyDays, 2026, HolidaySourceTestData.holidayCn(2026));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(emptyDays, 2026).load());

        HolidayHttpStub wrongYear = new HolidayHttpStub();
        put(wrongYear, 2026, HolidaySourceTestData.holidayCn(2027,
                HolidaySourceTestData.cnDay("2027-01-01", "元旦", true)));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(wrongYear, 2026).load());

        HolidayHttpStub duplicate = new HolidayHttpStub();
        put(duplicate, 2026, HolidaySourceTestData.holidayCn(2026,
                HolidaySourceTestData.cnDay("2026-01-01", "元旦", true),
                HolidaySourceTestData.cnDay("2026-01-01", "元旦", true)));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(duplicate, 2026).load());
    }

    private static HolidayCalendarEntry entry(HolidayCalendarSourceData data, String date) {
        LocalDate target = LocalDate.parse(date);
        return data.entries().stream()
                .filter(entry -> entry.date().equals(target))
                .findFirst()
                .orElseThrow(() -> new AssertionError("missing entry " + date));
    }
}
