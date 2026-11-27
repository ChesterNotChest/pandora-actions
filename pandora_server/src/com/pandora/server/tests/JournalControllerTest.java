package com.pandora.server.tests;

import com.pandora.server.controller.JournalController;
import com.pandora.server.requests.JournalSaveResult;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.requests.JournalScopeView;
import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.services.JournalReader;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 日志保存的 HTTP 契约：保存成功固定 200，报告只是 background generation 状态。
 */
@WebMvcTest(controllers = JournalController.class)
public class JournalControllerTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 20);

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private PermissionService permissions;

    @MockitoBean
    private JournalService journalService;

    @MockitoBean
    private JournalReader journalReader;

    private final UserFact actor = new UserFact(7L, Role.EMPLOYEE);
    private final JournalView journal = new JournalView(77L, "已保存原文", 7L, DAY);

    @Test
    @DisplayName("投递成功：HTTP 200，accepted/IN_PROGRESS 不表示已生成")
    void acceptedIsNotGenerated() throws Exception {
        when(permissions.currentActor("Bearer token")).thenReturn(actor);
        when(journalService.save(actor, 7L, DAY, "已保存原文", null)).thenReturn(
                new JournalSaveResult(true, journal,
                        new GenerationResult(true, GenerationResult.IN_PROGRESS, null, null)));

        mockMvc.perform(put("/api/journals/daily").header("Authorization", "Bearer token")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"creatorId\":7,\"date\":\"2026-10-20\",\"content\":\"已保存原文\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.saved").value(true))
                .andExpect(jsonPath("$.data.journal.id").value(77))
                .andExpect(jsonPath("$.data.generation.accepted").value(true))
                .andExpect(jsonPath("$.data.generation.state").value("IN_PROGRESS"))
                .andExpect(jsonPath("$.data.generation.report").isEmpty());
    }

    @Test
    @DisplayName("队列拒绝仍是保存成功 200，generation=FAILED")
    void rejectedIsStillSaved() throws Exception {
        when(permissions.currentActor("Bearer token")).thenReturn(actor);
        when(journalService.save(actor, 7L, DAY, "已保存原文", null)).thenReturn(
                new JournalSaveResult(true, journal,
                        new GenerationResult(false, GenerationResult.FAILED, "INTERNAL_ERROR", null)));

        mockMvc.perform(put("/api/journals/daily").header("Authorization", "Bearer token")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"creatorId\":7,\"date\":\"2026-10-20\",\"content\":\"已保存原文\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.saved").value(true))
                .andExpect(jsonPath("$.data.generation.accepted").value(false))
                .andExpect(jsonPath("$.data.generation.state").value("FAILED"))
                .andExpect(jsonPath("$.data.generation.code").value("INTERNAL_ERROR"));
    }

    @Test
    @DisplayName("按创建人读取日志必须显式提供起止日期")
    void pageRequiresStartAndEnd() throws Exception {
        mockMvc.perform(get("/api/journals")
                        .header("Authorization", "Bearer token")
                        .param("creatorId", "7"))
                .andExpect(status().isBadRequest());
    }

    @Test
    @DisplayName("下级日志列表：缺省日期与分页交给读取器，响应带创建人姓名与职位")
    void subordinateListCarriesAuthorFacts() throws Exception {
        when(permissions.currentActor("Bearer token")).thenReturn(actor);
        when(journalReader.subordinates(actor, null, null, 0, 20)).thenReturn(new PageResult<>(
                java.util.List.of(new JournalScopeView(88L, "下属原文", 12L, "张三", "员工", DAY, java.util.List.of())),
                0, 20, 1, true));

        mockMvc.perform(get("/api/journals/subordinates").header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].id").value(88))
                .andExpect(jsonPath("$.data.items[0].creatorId").value(12))
                .andExpect(jsonPath("$.data.items[0].creatorName").value("张三"))
                .andExpect(jsonPath("$.data.items[0].positionName").value("员工"))
                .andExpect(jsonPath("$.data.items[0].date").value("2026-10-20"))
                .andExpect(jsonPath("$.data.total").value(1));
    }
}
