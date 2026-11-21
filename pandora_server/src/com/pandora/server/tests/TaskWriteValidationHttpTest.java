package com.pandora.server.tests;

import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.controller.TaskController;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskService;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 任务写入与查询参数的 HTTP 校验边界：编辑/重提与创建共用同一 UTF-16 上限，
 * 查询时刻缺偏移被拒，持久化失败映射为 500 且不泄露内部信息。
 */
@WebMvcTest(controllers = TaskController.class)
@Import(ApiTimeJsonConfig.class)
class TaskWriteValidationHttpTest {

    private static final long 员工 = 5L;
    private static final String AUTHORIZATION = "Bearer task-write-validation-token";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TaskService taskService;

    @MockitoBean
    private PermissionService permissions;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenReturn(new UserFact(员工, Role.EMPLOYEE));
    }

    @Test
    @DisplayName("编辑入口与创建共用 200/20,000 上限：超限返回 400 并定位字段")
    void editRejectsOverLimitNameAndDetail() throws Exception {
        mockMvc.perform(put("/api/tasks/1")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body("a".repeat(201), "d".repeat(20_001))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.name").exists())
                .andExpect(jsonPath("$.error.fields.detail").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("重新提交入口与创建共用 200/20,000 上限：超限返回 400 并定位字段")
    void resubmitRejectsOverLimitNameAndDetail() throws Exception {
        mockMvc.perform(post("/api/tasks/1/resubmit")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body("a".repeat(201), "d".repeat(20_001))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.name").exists())
                .andExpect(jsonPath("$.error.fields.detail").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("查询区间缺失 offset：400 并定位 rangeStart，不读取集合")
    void rangeWithoutOffsetIsValidationFailure() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("rangeStart", "2026-10-01T00:00:00")
                        .param("rangeEnd", "2026-10-31T23:59:59"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.rangeStart").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("完成率非法月份：400 并定位 month，不读取统计")
    void completionRateInvalidMonthDoesNotCallService() throws Exception {
        mockMvc.perform(get("/api/tasks/completion-rate")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("month", "2026/10"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.month").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("创建持久化失败：500 INTERNAL_ERROR，且不泄露内部异常或库信息")
    void creationPersistenceFailureReturnsInternalError() throws Exception {
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenThrow(new DataIntegrityViolationException("persistence-down-hunter2"));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body("任务", "详情")))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                .andExpect(content().string(not(containsString("persistence-down-hunter2"))))
                .andExpect(content().string(not(containsString("DataIntegrityViolationException"))));
    }

    @Test
    @DisplayName("根用户未选/选错部门：400 并定位 departmentId，整单不进入写成功路径")
    void rootMustChooseValidDepartment() throws Exception {
        when(taskService.create(eq(员工), any(TaskCreateRequest.class)))
                .thenThrow(ApiException.validation("departmentId",
                        "创始人或管理员必须显式选择有效部门"));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body("任务", "详情")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.departmentId")
                        .value("创始人或管理员必须显式选择有效部门"));

        verify(taskService).create(eq(员工), any(TaskCreateRequest.class));
    }

    private static String body(String name, String detail) {
        return "{\"name\":\"" + name + "\",\"detail\":\"" + detail
                + "\",\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                + "\"assigneeUserIds\":[2]}";
    }
}
