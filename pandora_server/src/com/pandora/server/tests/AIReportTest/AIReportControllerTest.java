package com.pandora.server.tests.AIReportTest;


import com.pandora.server.controller.AIReportController;
import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.InsightRetryService;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * AI 报告接口的对外契约：读取与受限重试。
 *
 * <p>只加载 Web 层，服务被模拟；断言的是端点形状与统一响应字段，业务资格
 * 由服务层测试负责。
 */
@WebMvcTest(controllers = AIReportController.class)
public class AIReportControllerTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 10, 19);

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private PermissionService permissions;

    @MockitoBean
    private InsightService insightService;

    @MockitoBean
    private InsightRetryService insightRetryService;

    @Test
    @DisplayName("POST /api/ai/reports/retry：只凭认证身份重试，返回 canRetry")
    void retryUsesAuthenticatedIdentity() throws Exception {
        UserFact actor = new UserFact(7L, Role.EMPLOYEE);
        when(permissions.currentActor("Bearer token")).thenReturn(actor);
        when(insightRetryService.retry(actor)).thenReturn(new AIReportDtos.ReportReadResult(
                7L, TODAY, "ABSENT", null, null, null, false));

        mockMvc.perform(post("/api/ai/reports/retry")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.holderId").value(7))
                .andExpect(jsonPath("$.data.canRetry").value(false));
    }

    @Test
    @DisplayName("重试端点没有持有者或日期参数，查询参数不能改写目标")
    void retryHasNoTargetParameters() throws Exception {
        UserFact actor = new UserFact(7L, Role.EMPLOYEE);
        when(permissions.currentActor("Bearer token")).thenReturn(actor);
        when(insightRetryService.retry(actor)).thenReturn(new AIReportDtos.ReportReadResult(
                7L, TODAY, "ABSENT", null, null, null, false));

        mockMvc.perform(post("/api/ai/reports/retry")
                        .queryParam("holderId", "999")
                        .queryParam("date", "2020-01-01")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.holderId").value(7));
    }

    @Test
    @DisplayName("未认证不能触发重试")
    void retryRequiresAuthentication() throws Exception {
        when(permissions.currentActor(null)).thenThrow(
                new BusinessException("UNAUTHENTICATED", 401, "身份验证失败，请重新登录"));

        mockMvc.perform(post("/api/ai/reports/retry"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }
}
