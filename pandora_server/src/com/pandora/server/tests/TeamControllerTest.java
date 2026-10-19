package com.pandora.server.tests;

import com.pandora.server.controller.TeamController;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.TeamService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 团队接口的对外契约。
 *
 * <p>只加载 Web 层，不需要数据库。
 */
@WebMvcTest(controllers = TeamController.class)
class TeamControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TeamService teamService;

    @Test
    @DisplayName("创建：缺少所属部门映射为 400，并指明字段")
    void createWithoutDepartmentIsValidationFailure() throws Exception {
        when(teamService.createTeam(any())).thenThrow(new BusinessException(
                "VALIDATION_FAILED", 400, "请求参数校验失败", Map.of("deptId", "所属部门不能为空")));

        mockMvc.perform(post("/api/teams")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"研发一队\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.deptId").exists());
    }

    @Test
    @DisplayName("创建：团队名为空映射为 400")
    void blankTeamNameIsValidationFailure() throws Exception {
        mockMvc.perform(post("/api/teams")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"\",\"deptId\":3,\"leaderId\":77}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.teamName").exists());
    }

    @Test
    @DisplayName("创建：缺少负责人映射为 400，并指明字段")
    void createWithoutLeaderIsValidationFailure() throws Exception {
        mockMvc.perform(post("/api/teams")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"研发一队\",\"deptId\":3}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.leaderId").exists());
    }

    @Test
    @DisplayName("创建：负责人显式为 null 映射为 400，并指明字段")
    void createWithNullLeaderIsValidationFailure() throws Exception {
        mockMvc.perform(post("/api/teams")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"研发一队\",\"deptId\":3,\"leaderId\":null}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.leaderId").exists());
    }

    @Test
    @DisplayName("创建：无权限映射为 403")
    void forbiddenCreateIsForbidden() throws Exception {
        when(teamService.createTeam(any()))
                .thenThrow(BusinessException.forbidden());

        mockMvc.perform(post("/api/teams")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"研发一队\",\"deptId\":3,\"leaderId\":77}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("修改：请求携带部门标识时按改属拒绝，返回 403")
    void updateWithDepartmentIsForbidden() throws Exception {
        when(teamService.updateTeam(eq(21), any()))
                .thenThrow(BusinessException.forbidden());

        mockMvc.perform(put("/api/teams/21")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"研发一队\",\"deptId\":9}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("修改：不带部门标识时成功，返回团队详情")
    void updateWithoutDepartmentSucceeds() throws Exception {
        when(teamService.updateTeam(eq(21), any())).thenReturn(
                new TeamDetail(21, "研发二队", 3, "研发部", 77L, "王五", "ENABLED", null));

        mockMvc.perform(put("/api/teams/21")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"teamName\":\"研发二队\",\"leaderId\":77}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.teamName").value("研发二队"))
                .andExpect(jsonPath("$.data.deptId").value(3))
                .andExpect(jsonPath("$.data.deptName").value("研发部"));
    }
}
