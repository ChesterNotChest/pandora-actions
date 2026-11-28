package com.pandora.server.tests.HolidayCalendarTest;
import com.pandora.server.services.HolidayCalendarService;


import com.pandora.server.controller.HolidayCalendarController;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarConfig;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;

import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 公共节假日日历 HTTP 合同。
 *
 * <p>测试加载真实的 {@link HolidayCalendarConfig} 与真实领域服务，只把认证边界
 * 换成替身：这样同时验证装配（来源 bean 注入）、领域结果到接口 DTO 的映射、
 * 左闭右开边界、认证顺序、字段级校验和 UNKNOWN 不伪造。全程不连数据库、不联网。
 *
 * <p>fixture 的可信覆盖为 2026-09-28（含）至 2026-10-12（不含）：
 * 2026-10-01/02 为公告休息日，2026-10-10（周六）为补班，2026-10-12 起无覆盖。
 */
@WebMvcTest(controllers = HolidayCalendarController.class)
@Import({HolidayCalendarService.class, HolidayCalendarConfig.class, HolidayCalendarApiTest.FixtureConfig.class})
public class HolidayCalendarApiTest {

    private static final String AUTHORIZATION = "Bearer holiday-calendar-api-token";
    private static final LocalDate COVERAGE_START = LocalDate.of(2026, 9, 28);
    private static final LocalDate COVERAGE_END = LocalDate.of(2026, 10, 12);
    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-09-01T00:00:00Z"), ZoneOffset.UTC);

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private PermissionService permissions;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenAnswer(invocation -> {
            String token = invocation.getArgument(0);
            if (token == null || token.isBlank()) {
                throw ApiException.unauthenticated();
            }
            return new UserFact(7L, Role.EMPLOYEE);
        });
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class FixtureConfig {

        @Bean
        @Primary
        Clock holidayCalendarApiClock() {
            return CLOCK;
        }

        @Bean
        HolidayCalendarSource holidayCalendarApiSource() {
            return HolidayCalendarApiTest::fixtureData;
        }
    }

    private static HolidayCalendarSourceData fixtureData() {
        return new HolidayCalendarSourceData(
                "api-fixture-v1",
                new HolidayCalendarCoverage(COVERAGE_START, COVERAGE_END),
                List.of(
                        new HolidayCalendarEntry(
                                LocalDate.of(2026, 10, 1),
                                HolidayCalendarDayType.HOLIDAY_REST,
                                "国庆节"),
                        new HolidayCalendarEntry(
                                LocalDate.of(2026, 10, 2),
                                HolidayCalendarDayType.HOLIDAY_REST,
                                "国庆节"),
                        new HolidayCalendarEntry(
                                LocalDate.of(2026, 10, 10),
                                HolidayCalendarDayType.MAKEUP_WORK,
                                "国庆节后补班")),
                CLOCK.instant());
    }

    private static MockHttpServletRequestBuilder query(String from, String to) {
        MockHttpServletRequestBuilder request = get(HolidayCalendarController.BASE_PATH)
                .header(HolidayCalendarController.AUTHORIZATION_HEADER, AUTHORIZATION);
        if (from != null) {
            request.param("from", from);
        }
        if (to != null) {
            request.param("to", to);
        }
        return request;
    }

    @Test
    @DisplayName("未认证先于查询参数校验返回 401")
    void bearerIsRequiredBeforeQueryValidation() throws Exception {
        mockMvc.perform(get(HolidayCalendarController.BASE_PATH))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        mockMvc.perform(get(HolidayCalendarController.BASE_PATH)
                        .param("from", "not-a-date")
                        .param("to", "also-not-a-date"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }

    @Test
    @DisplayName("范围左闭右开，普通日省略名称，公告休息日带名称")
    void rangeIsLeftClosedRightOpenAndCarriesKnownKinds() throws Exception {
        mockMvc.perform(query("2026-09-30", "2026-10-03"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.error").isEmpty())
                .andExpect(jsonPath("$.diagnostics").doesNotExist())
                .andExpect(jsonPath("$.data.length()").value(3))
                .andExpect(jsonPath("$.data[0].date").value("2026-09-30"))
                .andExpect(jsonPath("$.data[0].kind").value("REGULAR_WORK"))
                .andExpect(jsonPath("$.data[0].name").doesNotExist())
                .andExpect(jsonPath("$.data[1].date").value("2026-10-01"))
                .andExpect(jsonPath("$.data[1].kind").value("HOLIDAY_REST"))
                .andExpect(jsonPath("$.data[1].name").value("国庆节"))
                .andExpect(jsonPath("$.data[2].date").value("2026-10-02"))
                .andExpect(jsonPath("$.data[2].kind").value("HOLIDAY_REST"))
                .andExpect(jsonPath("$.data[2].name").value("国庆节"));
    }

    @Test
    @DisplayName("补班、普通周末与覆盖外日期逐日区分")
    void makeupWeekendAndUnknownAreReportedTruthfully() throws Exception {
        mockMvc.perform(query("2026-10-10", "2026-10-13"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(3))
                .andExpect(jsonPath("$.data[0].date").value("2026-10-10"))
                .andExpect(jsonPath("$.data[0].kind").value("MAKEUP_WORK"))
                .andExpect(jsonPath("$.data[0].name").value("国庆节后补班"))
                .andExpect(jsonPath("$.data[1].date").value("2026-10-11"))
                .andExpect(jsonPath("$.data[1].kind").value("WEEKEND_REST"))
                .andExpect(jsonPath("$.data[1].name").doesNotExist())
                .andExpect(jsonPath("$.data[2].date").value("2026-10-12"))
                .andExpect(jsonPath("$.data[2].kind").value("UNKNOWN"))
                .andExpect(jsonPath("$.data[2].name").doesNotExist())
                .andExpect(jsonPath("$.data[2].reason").doesNotExist());
    }

    @Test
    @DisplayName("覆盖外的周六仍是 UNKNOWN，不推断为普通周末")
    void uncoveredWeekendIsUnknown() throws Exception {
        mockMvc.perform(query("2026-10-17", "2026-10-18"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].date").value("2026-10-17"))
                .andExpect(jsonPath("$.data[0].kind").value("UNKNOWN"))
                .andExpect(jsonPath("$.data[0].name").doesNotExist());
    }

    @Test
    @DisplayName("恰好 366 天可查询，且无覆盖时全部为 UNKNOWN")
    void exactlyMaximumRangeIsAccepted() throws Exception {
        mockMvc.perform(query("2024-01-01", "2025-01-01"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(366))
                .andExpect(jsonPath("$.data[0].date").value("2024-01-01"))
                .andExpect(jsonPath("$.data[0].kind").value("UNKNOWN"))
                .andExpect(jsonPath("$.data[365].date").value("2024-12-31"))
                .andExpect(jsonPath("$.data[365].kind").value("UNKNOWN"));
    }

    @Test
    @DisplayName("缺失、格式错误、空区间、倒置与超长区间都返回字段级 400")
    void invalidRangesAreRejected() throws Exception {
        mockMvc.perform(query(null, null))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.from").exists());

        mockMvc.perform(query(null, "2026-10-03"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.from").exists());

        mockMvc.perform(query("2026-09-30", null))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.to").exists());

        for (String invalidFrom : List.of(
                "2026-2-01", "2026-02-30", "2026/10/01", "2026-10-01T00:00:00", "")) {
            mockMvc.perform(query(invalidFrom, "2026-10-03"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.from").exists());
        }

        for (String invalidTo : List.of(
                "2026-10-3", "2026-13-01", "2026/10/03", "2026-10-03T00:00:00")) {
            mockMvc.perform(query("2026-09-30", invalidTo))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.to").exists());
        }

        mockMvc.perform(query("2026-10-01", "2026-10-01"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.to").exists());

        mockMvc.perform(query("2026-10-03", "2026-10-01"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.to").exists());

        mockMvc.perform(query("2024-01-01", "2025-01-02"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.to", containsString("366")));
    }
}
