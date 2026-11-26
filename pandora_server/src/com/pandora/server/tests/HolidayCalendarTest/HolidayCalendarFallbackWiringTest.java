package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarFallbackConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationRange;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDegradationReason;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRangeResult;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;

class HolidayCalendarFallbackWiringTest {

    @Test
    void failingPrimaryWiresBundledFallbackThroughProductionConfig() {
        HolidayCalendarSource primary = new HolidayCalendarSource() {
            @Override
            public String sourceId() {
                return "primary-test";
            }

            @Override
            public HolidayCalendarSourceData load() {
                throw new HolidayCalendarSourceException("primary unavailable in wiring test");
            }
        };

        try (var context = new AnnotationConfigApplicationContext()) {
            context.registerBean(Clock.class, () -> Clock.fixed(
                    Instant.parse("2026-11-07T00:00:00Z"), ZoneOffset.UTC));
            context.registerBean("holidayCalendarSource",
                    HolidayCalendarSource.class, () -> primary);
            context.register(HolidayCalendarFallbackConfig.class,
                    HolidayCalendarConfig.class);
            context.refresh();

            HolidayCalendarOperations service = context.getBean(HolidayCalendarOperations.class);
            LocalDate date = LocalDate.of(2026, 10, 1);
            HolidayCalendarRangeResult result = service.rangeWithDiagnostics(
                    date, date.plusDays(1));
            HolidayCalendarLookup.Known holiday = assertInstanceOf(
                    HolidayCalendarLookup.Known.class, result.days().get(0));
            assertEquals("holiday-calendar", holiday.metadata().sourceId());
            var degradation = result.degradation().orElseThrow();
            assertEquals("primary-test", degradation.primarySourceId());
            assertEquals("holiday-calendar", degradation.fallbackSourceId());
            assertEquals(List.of(new HolidayCalendarDegradationRange(
                            date, date.plusDays(1),
                            HolidayCalendarDegradationReason.SOURCE_UNAVAILABLE)),
                    degradation.affectedRanges());
        }
    }
}
