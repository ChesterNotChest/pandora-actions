package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarFallbackConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidaySnapshotSourceConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

class HolidaySnapshotWiringTest {
    @Test
    void productionConfigurationLoadsBundledSnapshot() {
        try (var context = new AnnotationConfigApplicationContext()) {
            context.registerBean(Clock.class, () -> Clock.fixed(
                    Instant.parse("2026-11-07T00:00:00Z"), ZoneOffset.UTC));
            context.register(HolidaySnapshotSourceConfig.class,
                    HolidayCalendarFallbackConfig.class, HolidayCalendarConfig.class);
            context.refresh();
            var service = context.getBean(HolidayCalendarOperations.class);
            var holiday = assertInstanceOf(HolidayCalendarLookup.Known.class,
                    service.lookup(LocalDate.of(2026, 10, 1)));
            var makeup = assertInstanceOf(HolidayCalendarLookup.Known.class,
                    service.lookup(LocalDate.of(2027, 1, 31)));
            assertEquals(HolidayCalendarDayType.HOLIDAY_REST, holiday.day().type());
            assertEquals(HolidayCalendarDayType.MAKEUP_WORK, makeup.day().type());
            assertEquals("holiday-cn", holiday.metadata().sourceId());
            assertTrue(service.rangeWithDiagnostics(
                    LocalDate.of(2026, 10, 1),
                    LocalDate.of(2026, 10, 2)).degradation().isEmpty());
        }
    }
}
