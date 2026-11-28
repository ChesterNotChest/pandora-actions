package com.pandora.server.tests.HolidayCalendarTest;


import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDataException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRemoteSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Arrays;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;

public class HolidayCalendarRemoteSourceTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-06T12:00:00Z"), ZoneOffset.UTC);
    private static final String BASE = "https://stub.test/holiday-calendar/%d.json";

    private static HolidayCalendarRemoteSource source(HolidayHttpStub stub, int... years) {
        return new HolidayCalendarRemoteSource(
                "holiday-calendar",
                BASE,
                Arrays.stream(years).boxed().toList(),
                stub,
                CLOCK);
    }

    private static void put(HolidayHttpStub stub, int year, String body) {
        stub.on(BASE.formatted(year), 200, body);
    }

    @Test
    void normalLoadMapsCalendarYearFilesAndCoversWholeYears() {
        assertTrue(HolidayCalendarRemoteSource.DEFAULT_URL_TEMPLATE.contains("@latest"));
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2026, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate(
                        "2026-01-01", "元旦", "public_holiday"),
                HolidaySourceTestData.calendarDate(
                        "2026-01-04", "元旦补班", "transfer_workday")));
        put(stub, 2027, HolidaySourceTestData.holidayCalendar(2027,
                HolidaySourceTestData.calendarDate(
                        "2027-01-01", "元旦", "public_holiday")));
        put(stub, 2028, HolidaySourceTestData.holidayCalendar(2028,
                HolidaySourceTestData.calendarDate(
                        "2028-01-01", "元旦", "public_holiday")));

        HolidayCalendarSourceData data = source(stub, 2026, 2027).load();

        assertEquals(LocalDate.of(2026, 1, 1), data.coverage().startInclusive());
        assertEquals(LocalDate.of(2028, 1, 1), data.coverage().endExclusive());
        assertEquals(3, stub.requestCount());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(data, "2026-01-01").type());
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK,
                entry(data, "2026-01-04").type());
        assertEquals("元旦补班", entry(data, "2026-01-04").name());
        assertTrue(data.version().startsWith("holiday-calendar-latest-2026-2027-"));
    }

    @Test
    void earliestTwoYearsAreAccepted() {
        assertEquals(2000, HolidayCalendarRemoteSource.EARLIEST_YEAR);
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2000, HolidaySourceTestData.holidayCalendar(2000,
                HolidaySourceTestData.calendarDate(
                        "2000-01-01", "元旦", "public_holiday")));
        put(stub, 2001, HolidaySourceTestData.holidayCalendar(2001,
                HolidaySourceTestData.calendarDate(
                        "2001-01-01", "元旦", "public_holiday")));
        put(stub, 2002, HolidaySourceTestData.holidayCalendar(2002,
                HolidaySourceTestData.calendarDate(
                        "2002-01-01", "元旦", "public_holiday")));

        HolidayCalendarSourceData data = source(stub, 2000, 2001).load();

        assertEquals(LocalDate.of(2000, 1, 1), data.coverage().startInclusive());
        assertEquals(LocalDate.of(2002, 1, 1), data.coverage().endExclusive());
        assertEquals(3, stub.requestCount());
    }

    @Test
    void previousDecemberDatesAreAcceptedAndNewerYearWins() {
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2020, HolidaySourceTestData.holidayCalendar(2020,
                HolidaySourceTestData.calendarDate(
                        "2019-12-31", "旧跨年", "public_holiday"),
                HolidaySourceTestData.calendarDate(
                        "2020-12-31", "旧年末", "public_holiday"),
                HolidaySourceTestData.calendarDate(
                        "2020-01-01", "元旦", "public_holiday")));
        put(stub, 2021, HolidaySourceTestData.holidayCalendar(2021,
                HolidaySourceTestData.calendarDate(
                        "2020-12-31", "新补班", "transfer_workday"),
                HolidaySourceTestData.calendarDate(
                        "2021-01-01", "元旦", "public_holiday")));
        stub.on(BASE.formatted(2022), 404, "");

        HolidayCalendarSourceData data = source(stub, 2020, 2021).load();

        assertEquals(LocalDate.of(2019, 12, 31), data.coverage().startInclusive());
        assertEquals(LocalDate.of(2021, 12, 1), data.coverage().endExclusive());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(data, "2019-12-31").type());
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK,
                entry(data, "2020-12-31").type());
        assertEquals("新补班", entry(data, "2020-12-31").name());
        assertEquals(3, stub.requestCount());
    }

    @Test
    void unpublishedNextYearCapsCoverageAtDecemberFirst() {
        HolidayHttpStub stub = new HolidayHttpStub();
        put(stub, 2026, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate(
                        "2026-01-01", "元旦", "public_holiday")));
        put(stub, 2027, HolidaySourceTestData.holidayCalendar(2027,
                HolidaySourceTestData.calendarDate(
                        "2027-01-01", "元旦", "public_holiday"),
                HolidaySourceTestData.calendarDate(
                        "2027-12-31", "年末", "public_holiday")));
        stub.on(BASE.formatted(2028), 404, "");

        HolidayCalendarSourceData data = source(stub, 2026, 2027).load();

        assertEquals(LocalDate.of(2027, 12, 1), data.coverage().endExclusive());
        assertThrows(AssertionError.class, () -> entry(data, "2027-12-31"));
        assertEquals(3, stub.requestCount());
    }

    @Test
    void missingOrFailedYearIsASourceError() {
        HolidayHttpStub notFound = new HolidayHttpStub();
        notFound.on(BASE.formatted(2026), 404, "");
        assertThrows(HolidayCalendarSourceException.class,
                () -> source(notFound, 2026).load());

        HolidayHttpStub failed = new HolidayHttpStub();
        failed.on(BASE.formatted(2026), 503, "");
        assertThrows(HolidayCalendarSourceException.class,
                () -> source(failed, 2026).load());
    }

    @Test
    void invalidRegionTypeOrFutureYearDateIsRejected() {
        HolidayHttpStub wrongRegion = new HolidayHttpStub();
        put(wrongRegion, 2026, """
                {"year":2026,"region":"US","dates":[
                  {"date":"2026-01-01","name":"元旦","name_cn":"元旦",
                   "name_en":"New Year","type":"public_holiday"}]}
                """);
        assertThrows(HolidayCalendarDataException.class,
                () -> source(wrongRegion, 2026).load());

        HolidayHttpStub unknownType = new HolidayHttpStub();
        put(unknownType, 2026, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate(
                        "2026-01-01", "元旦", "unknown_type")));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(unknownType, 2026).load());

        HolidayHttpStub crossYear = new HolidayHttpStub();
        put(crossYear, 2026, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate(
                        "2027-01-01", "元旦", "public_holiday")));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(crossYear, 2026).load());
    }

    @Test
    void duplicateOrEmptyDatesAreRejected() {
        HolidayHttpStub duplicate = new HolidayHttpStub();
        put(duplicate, 2026, HolidaySourceTestData.holidayCalendar(2026,
                HolidaySourceTestData.calendarDate(
                        "2026-01-01", "元旦", "public_holiday"),
                HolidaySourceTestData.calendarDate(
                        "2026-01-01", "元旦", "public_holiday")));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(duplicate, 2026).load());

        HolidayHttpStub empty = new HolidayHttpStub();
        put(empty, 2026, HolidaySourceTestData.holidayCalendar(2026));
        assertThrows(HolidayCalendarDataException.class,
                () -> source(empty, 2026).load());
    }

    private static com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry entry(
            HolidayCalendarSourceData data, String date) {
        LocalDate target = LocalDate.parse(date);
        return data.entries().stream()
                .filter(entry -> entry.date().equals(target))
                .findFirst()
                .orElseThrow(() -> new AssertionError("missing entry " + date));
    }
}
