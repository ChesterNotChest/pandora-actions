package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarConfig;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarLookup;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarUnknownReason;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 生产装配的默认行为：没有来源 loader 时仍能创建服务，查询明确返回 UNKNOWN，
 * 不把缺少数据说成普通日。来源存在时的真实装载由 API 测试通过本配置覆盖。
 */
class HolidayCalendarConfigTest {

    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-01-01T00:00:00Z"), ZoneOffset.UTC);

    @Test
    @DisplayName("无来源 bean 时服务可创建，查询逐日返回 NO_SOURCE 的 UNKNOWN")
    void absentSourceStillProvidesServiceWithUnknownResults() {
        try (AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext()) {
            context.registerBean(Clock.class, () -> CLOCK);
            context.register(HolidayCalendarConfig.class);
            context.refresh();

            HolidayCalendarOperations service = context.getBean(HolidayCalendarOperations.class);
            HolidayCalendarLookup result = service.lookup(LocalDate.of(2026, 10, 1));

            HolidayCalendarLookup.Unknown unknown = assertInstanceOf(
                    HolidayCalendarLookup.Unknown.class, result);
            assertEquals(HolidayCalendarUnknownReason.NO_SOURCE, unknown.reason());
            assertTrue(unknown.metadata().isEmpty());
            assertTrue(service.metadata().isEmpty());
            assertTrue(service.lastError().isEmpty());
        }
    }
}
