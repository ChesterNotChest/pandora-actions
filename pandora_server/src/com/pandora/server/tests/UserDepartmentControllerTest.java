package com.pandora.server.tests;

import com.pandora.server.controller.UserDepartmentController;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.services.UserDepartmentService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 用户—部门关系接口的对外契约。
 *
 * <p>只加载 Web 层，不需要数据库。
 */
@WebMvcTest(controllers = UserDepartmentController.class)
class UserDepartmentControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private UserDepartmentService userDepartmentService;

    @Test
    @DisplayName("按用户端查询：返回关系集合")
    void readByUserReturnsRelations() throws Exception {
        when(userDepartmentService.readRelations(eq(77), eq(null)))
                .thenReturn(List.of(new UserDepartmentEntry(77, 3)));

        mockMvc.perform(get("/api/user-departments").param("userId", "77"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data[0].userId").value(77))
                .andExpect(jsonPath("$.data[0].deptId").value(3));
    }

    @Test
    @DisplayName("查询：不给任何一端映射为 400，并指明两端字段")
    void readWithoutAnyEndIsValidationFailure() throws Exception {
        when(userDepartmentService.readRelations(null, null)).thenThrow(new BusinessException(
                ErrorCode.VALIDATION_FAILED, "请求参数校验失败",
                Map.of("userId", "按用户端查询时必须给出用户标识", "deptId", "按部门端查询时必须给出部门标识")));

        mockMvc.perform(get("/api/user-departments"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.userId").exists())
                .andExpect(jsonPath("$.error.fields.deptId").exists());
    }

    @Test
    @DisplayName("新增：关系不存在的一端映射为 404")
    void addWithUnknownEndIsNotFound() throws Exception {
        when(userDepartmentService.add(any()))
                .thenThrow(new BusinessException(ErrorCode.NOT_FOUND, "指定的用户不存在"));

        mockMvc.perform(post("/api/user-departments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":999,\"deptId\":3}"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("新增：重复提交保持成功（幂等）")
    void addIsIdempotentOnTheWire() throws Exception {
        when(userDepartmentService.add(any())).thenReturn(new UserDepartmentEntry(77, 3));

        mockMvc.perform(post("/api/user-departments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":77,\"deptId\":3}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.userId").value(77));
    }

    @Test
    @DisplayName("移除：破坏团队一致性映射为 400，并指明字段")
    void removeBlockedByTeamConsistency() throws Exception {
        org.mockito.Mockito.doThrow(new BusinessException(
                        ErrorCode.VALIDATION_FAILED, "请求参数校验失败",
                        Map.of("deptId", "移除该归属会破坏团队归属一致性")))
                .when(userDepartmentService).remove(77, 3);

        mockMvc.perform(delete("/api/user-departments").param("userId", "77").param("deptId", "3"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.deptId").exists());
    }

    @Test
    @DisplayName("移除：成功响应与失败响应同构")
    void removeReturnsUnifiedEnvelope() throws Exception {
        mockMvc.perform(delete("/api/user-departments").param("userId", "77").param("deptId", "3"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error").isEmpty());
    }
}
