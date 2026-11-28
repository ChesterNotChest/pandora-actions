package com.pandora.server.tests.HolidayCalendarTest;
import com.pandora.server.services.HolidayCalendarService;


import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.controller.HolidayCalendarController;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarCoverage;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarDayType;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarEntry;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceData;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import com.pandora.server.services.HolidayCalendarModule.LocalHolidaySnapshotSource;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 逐日降级的 HTTP 合同：同一次范围可以混合主源、备选和 UNKNOWN；顶层既有字段
 * 保持不变，diagnostics 只列出实际由备选回答的日期段。
 */
@WebMvcTest(controllers = HolidayCalendarController.class)
@Import({HolidayCalendarService.class, ApiTimeJsonConfig.class, HolidayCalendarDegradationApiTest.MixedConfig.class})
public class HolidayCalendarDegradationApiTest {

    private static final String AUTHORIZATION = "Bearer degradation-api-token";
    private static final Clock CLOCK =
            Clock.fixed(Instant.parse("2026-11-07T00:00:00Z"), ZoneOffset.UTC);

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
    static class MixedConfig {

        @Bean
        HolidayCalendarOperations holidayCalendarOperations() {
            HolidayCalendarSource primary = new HolidayCalendarSource() {
                @Override
                public String sourceId() {
                    return "holiday-cn-primary";
                }

                @Override
                public HolidayCalendarSourceData load() {
                    return new HolidayCalendarSourceData(
                            "primary-v1",
                            new HolidayCalendarCoverage(
                                    LocalDate.of(2026, 10, 1),
                                    LocalDate.of(2026, 10, 2)),
                            List.of(new HolidayCalendarEntry(
                                    LocalDate.of(2026, 10, 1),
                                    HolidayCalendarDayType.HOLIDAY_REST,
                                    "主源国庆")),
                            CLOCK.instant().minusSeconds(60));
                }
            };
            HolidayCalendarSource fallback = new LocalHolidaySnapshotSource(
                    "classpath:holiday-calendar/fallback-snapshot.json",
                    "holiday-calendar-local");
            return new HolidayCalendarOperations(CLOCK,
                    new HolidayCalendarSourcePlan(primary, fallback));
        }
    }

    @Test
    @DisplayName("混合范围逐日取主备，diagnostics 只含备选日期段")
    void mixedRangeAddsOnlyFallbackSegmentsToDiagnostics() throws Exception {
        mockMvc.perform(get(HolidayCalendarController.BASE_PATH)
                        .header(HolidayCalendarController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("from", "2026-09-30")
                        .param("to", "2026-10-03"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.error").isEmpty())
                .andExpect(jsonPath("$.data.length()").value(3))
                .andExpect(jsonPath("$.data[0].date").value("2026-09-30"))
                .andExpect(jsonPath("$.data[0].kind").value("REGULAR_WORK"))
                .andExpect(jsonPath("$.data[0].name").doesNotExist())
                .andExpect(jsonPath("$.data[1].date").value("2026-10-01"))
                .andExpect(jsonPath("$.data[1].kind").value("HOLIDAY_REST"))
                .andExpect(jsonPath("$.data[1].name").value("主源国庆"))
                .andExpect(jsonPath("$.data[2].date").value("2026-10-02"))
                .andExpect(jsonPath("$.data[2].kind").value("HOLIDAY_REST"))
                .andExpect(jsonPath("$.data[2].name").value("国庆节"))
                .andExpect(jsonPath("$.diagnostics.degradedAt")
                        .value("2026-11-07T00:00:00.000Z"))
                .andExpect(jsonPath("$.diagnostics.primarySourceId")
                        .value("holiday-cn-primary"))
                .andExpect(jsonPath("$.diagnostics.fallbackSourceId")
                        .value("holiday-calendar-local"))
                .andExpect(jsonPath("$.diagnostics.fallbackObservedAt")
                        .value("2026-11-06T09:21:39.000Z"))
                .andExpect(jsonPath("$.diagnostics.fallbackCoverage.startInclusive")
                        .value("2026-01-01"))
                .andExpect(jsonPath("$.diagnostics.fallbackCoverage.endExclusive")
                        .value("2027-12-01"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges.length()").value(2))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[0].startInclusive")
                        .value("2026-09-30"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[0].endExclusive")
                        .value("2026-10-01"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[0].primaryFailure")
                        .value("NO_COVERAGE"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[1].startInclusive")
                        .value("2026-10-02"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[1].endExclusive")
                        .value("2026-10-03"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[1].primaryFailure")
                        .value("NO_COVERAGE"));
    }

    @Test
    @DisplayName("整段主源覆盖时无 diagnostics")
    void fullyPrimaryRangeHasNoDiagnostics() throws Exception {
        mockMvc.perform(get(HolidayCalendarController.BASE_PATH)
                        .header(HolidayCalendarController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("from", "2026-10-01")
                        .param("to", "2026-10-02"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].kind").value("HOLIDAY_REST"))
                .andExpect(jsonPath("$.data[0].name").value("主源国庆"))
                .andExpect(jsonPath("$.diagnostics").doesNotExist());
    }

    @Test
    @DisplayName("主备都无该日时为 UNKNOWN，不虚报 diagnostics")
    void fullyUnknownRangeHasNoDiagnostics() throws Exception {
        mockMvc.perform(get(HolidayCalendarController.BASE_PATH)
                        .header(HolidayCalendarController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("from", "2027-12-01")
                        .param("to", "2027-12-02"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].kind").value("UNKNOWN"))
                .andExpect(jsonPath("$.data[0].name").doesNotExist())
                .andExpect(jsonPath("$.diagnostics").doesNotExist());
    }

    @Test
    @DisplayName("备选覆盖边缘混有 UNKNOWN 时，诊断只含实际备选日期")
    void fallbackAndUnknownInSameRangeOnlyClaimFallbackDates() throws Exception {
        mockMvc.perform(get(HolidayCalendarController.BASE_PATH)
                        .header(HolidayCalendarController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("from", "2027-11-30")
                        .param("to", "2027-12-02"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(2))
                .andExpect(jsonPath("$.data[0].date").value("2027-11-30"))
                .andExpect(jsonPath("$.data[0].kind").value("REGULAR_WORK"))
                .andExpect(jsonPath("$.data[1].date").value("2027-12-01"))
                .andExpect(jsonPath("$.data[1].kind").value("UNKNOWN"))
                .andExpect(jsonPath("$.data[1].name").doesNotExist())
                .andExpect(jsonPath("$.diagnostics.affectedRanges.length()").value(1))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[0].startInclusive")
                        .value("2027-11-30"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[0].endExclusive")
                        .value("2027-12-01"))
                .andExpect(jsonPath("$.diagnostics.affectedRanges[0].primaryFailure")
                        .value("NO_COVERAGE"));
    }

    @Test
    @DisplayName("未认证仍先返回 401，不因诊断字段改变认证合同")
    void authenticationStillWins() throws Exception {
        mockMvc.perform(get(HolidayCalendarController.BASE_PATH)
                        .param("from", "2026-09-30")
                        .param("to", "2026-10-03"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }
}
