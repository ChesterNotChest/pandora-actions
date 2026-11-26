package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRemoteSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import org.junit.jupiter.api.Test;

import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;

class HolidayCalendarFixtureTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-06T12:00:00Z"), ZoneOffset.UTC);
    private static final String BASE = "https://stub.test/holiday-calendar/%d.json";

    @Test
    void preservedUpstreamFixturesDriveTheRemoteAdapter() throws Exception {
        HolidayHttpStub stub = new HolidayHttpStub();
        stub.on(BASE.formatted(2026), 200, resource(
                "/holiday-source/holiday-calendar/2026.json"));
        stub.on(BASE.formatted(2027), 200, resource(
                "/holiday-source/holiday-calendar/2027.json"));
        stub.on(BASE.formatted(2028), 200, """
                {"year":2028,"region":"CN","dates":[
                  {"date":"2028-01-01","name":"元旦","name_cn":"元旦",
                   "name_en":"New Year's Day","type":"public_holiday"}]}
                """);

        HolidayCalendarSourceData data = new HolidayCalendarRemoteSource(
                "holiday-calendar", BASE, List.of(2026, 2027), stub, CLOCK).load();

        assertEquals(LocalDate.of(2026, 1, 1), data.coverage().startInclusive());
        assertEquals(LocalDate.of(2028, 1, 1), data.coverage().endExclusive());
        assertEquals(73, data.entries().size());
        assertEquals("元旦", data.entries().get(0).name());
    }

    @Test
    void realCrossYearFixturesUseNewerYearAndExtendCoverageStart() throws Exception {
        HolidayHttpStub stub = new HolidayHttpStub();
        stub.on(BASE.formatted(2000), 200, resource(
                "/holiday-source/holiday-calendar/2000.json"));
        stub.on(BASE.formatted(2001), 200, resource(
                "/holiday-source/holiday-calendar/2001.json"));
        stub.on(BASE.formatted(2002), 404, "");

        HolidayCalendarSourceData data = new HolidayCalendarRemoteSource(
                "holiday-calendar", BASE, List.of(2000, 2001), stub, CLOCK).load();

        assertEquals(LocalDate.of(1999, 12, 31), data.coverage().startInclusive());
        assertEquals(LocalDate.of(2001, 12, 1), data.coverage().endExclusive());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(data, "1999-12-31").type());
        assertEquals(HolidayCalendarDayType.MAKEUP_WORK,
                entry(data, "2000-12-31").type());
        assertEquals("新跨年补班", entry(data, "2000-12-31").name());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(data, "2000-12-30").type());
    }

    @Test
    void real2019And2023FixturesKeepPreviousDecemberDates() throws Exception {
        HolidayCalendarSourceData y2019 = loadSingle(2019, 2020);
        assertEquals(LocalDate.of(2018, 12, 29), y2019.coverage().startInclusive());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(y2019, "2018-12-29").type());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(y2019, "2018-12-31").type());

        HolidayCalendarSourceData y2023 = loadSingle(2023, 2024);
        assertEquals(LocalDate.of(2022, 12, 31), y2023.coverage().startInclusive());
        assertEquals(HolidayCalendarDayType.HOLIDAY_REST,
                entry(y2023, "2022-12-31").type());
    }

    private static HolidayCalendarSourceData loadSingle(int year, int probeYear)
            throws Exception {
        HolidayHttpStub stub = new HolidayHttpStub();
        stub.on(BASE.formatted(year), 200, resource(
                "/holiday-source/holiday-calendar/" + year + ".json"));
        stub.on(BASE.formatted(probeYear), 404, "");
        return new HolidayCalendarRemoteSource(
                "holiday-calendar", BASE, List.of(year), stub, CLOCK).load();
    }

    private static HolidayCalendarEntry entry(HolidayCalendarSourceData data, String date) {
        LocalDate target = LocalDate.parse(date);
        return data.entries().stream()
                .filter(entry -> entry.date().equals(target))
                .findFirst()
                .orElseThrow(() -> new AssertionError("missing entry " + date));
    }

    private static String resource(String path) throws Exception {
        try (InputStream input = HolidayCalendarFixtureTest.class.getResourceAsStream(path)) {
            if (input == null) {
                throw new IllegalStateException("缺少测试资源: " + path);
            }
            return new String(input.readAllBytes(), StandardCharsets.UTF_8);
        }
    }
}
