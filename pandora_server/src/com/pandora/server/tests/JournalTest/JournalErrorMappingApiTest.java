package com.pandora.server.tests.JournalTest;


import com.pandora.server.controller.JournalController;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.controller.ApiTimeJsonConfig;

/**
 * 日志 HTTP 错误族：权限、参数、不存在、历史/窗口冲突与内部失败使用稳定 code。
 */
@WebMvcTest(controllers = JournalController.class)
@Import(com.pandora.server.controller.ApiTimeJsonConfig.class)
public class JournalErrorMappingApiTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 20);
    private static final PermissionEvaluator.UserFact ACTOR =
            new PermissionEvaluator.UserFact(7L, Role.EMPLOYEE);
    private static final String AUTH = "Bearer journal-error";

    @Autowired MockMvc mvc;
    @MockitoBean PermissionService permissions;
    @MockitoBean JournalService service;

    @BeforeEach
    void auth() {
        when(permissions.currentActor(isNull())).thenThrow(ApiException.unauthenticated());
        when(permissions.currentActor(anyString())).thenReturn(ACTOR);
    }

    private void assertSaveFailure(RuntimeException failure, int status, String code) throws Exception {
        doThrow(failure).when(service).save(ACTOR, 7L, DAY, "正文", null);
        mvc.perform(put("/api/journals/daily").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"creatorId\":7,\"date\":\"2026-10-20\",\"content\":\"正文\"}"))
                .andExpect(status().is(status))
                .andExpect(jsonPath("$.error.code").value(code));
    }

    @Test
    void malformedSubordinateDateIsRejectedBeforeReading() throws Exception {
        mvc.perform(get("/api/journals/subordinates").header("Authorization", AUTH)
                        .param("start", "not-a-date").param("end", "2026-10-20"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        verifyNoInteractions(service);
    }

    @Test
    void unexpectedFailureDoesNotExposeExceptionOrInternalMessage() throws Exception {
        doThrow(new IllegalStateException("private-failure-marker"))
                .when(service).save(ACTOR, 7L, DAY, "正文", null);
        String body = mvc.perform(put("/api/journals/daily").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"creatorId\":7,\"date\":\"2026-10-20\",\"content\":\"正文\"}"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                .andExpect(jsonPath("$.error.stackTrace").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        assertFalse(body.contains("private-failure-marker"));
        assertFalse(body.contains("IllegalStateException"));
        assertFalse(body.contains("at com.pandora"));
    }

    @Test
    void mapsValidationAuthNotFoundConflictAndInternalFamilies() throws Exception {
        mvc.perform(put("/api/journals/daily")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"creatorId\":7,\"date\":\"2026-10-20\",\"content\":\"正文\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        assertSaveFailure(ApiException.validation("content", "原文不能为空"), 400, "VALIDATION_FAILED");
        assertSaveFailure(ApiException.forbidden(), 403, "FORBIDDEN");
        assertSaveFailure(ApiException.stateConflict("历史日志不可改写"), 409, "STATE_CONFLICT");
        assertSaveFailure(new BusinessException("INTERNAL_ERROR", 500, "保存失败"),
                500, "INTERNAL_ERROR");

        doThrow(ApiException.taskNotFound()).when(service).rewrite(ACTOR, 9L, "不存在");
        mvc.perform(put("/api/journals/9").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"content\":\"不存在\"}"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    void outsideWindowConflictVersusMissingNotFound() throws Exception {
        doThrow(new BusinessException("STATE_CONFLICT", 409, "窗口外", Map.of()))
                .when(service).save(ACTOR, 7L, DAY.minusDays(3), "正文", null);
        mvc.perform(put("/api/journals/daily").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"creatorId\":7,\"date\":\"2026-10-17\",\"content\":\"正文\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("STATE_CONFLICT"));

        doThrow(ApiException.taskNotFound()).when(service).rewrite(ACTOR, Long.MAX_VALUE, "正文");
        mvc.perform(put("/api/journals/9223372036854775807").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"content\":\"正文\"}"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    void existingHistoricalLogConflictVersusMissingNotFound() throws Exception {
        doThrow(new BusinessException("STATE_CONFLICT", 409, "历史日志不可改"))
                .when(service).rewrite(ACTOR, 12L, "改写");
        mvc.perform(put("/api/journals/12").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"content\":\"改写\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("STATE_CONFLICT"));

        doThrow(ApiException.taskNotFound()).when(service).rewrite(ACTOR, 13L, "改写");
        mvc.perform(put("/api/journals/13").header("Authorization", AUTH)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"content\":\"改写\"}"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }
}
