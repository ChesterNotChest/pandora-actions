package com.pandora.server.tests;

import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.controller.TaskController;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.context.annotation.Import;

import java.time.Instant;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** 任务名称/详情 200/20000 UTF-16 代码单元的 HTTP 边界。 */
@WebMvcTest(controllers = TaskController.class)
@Import(ApiTimeJsonConfig.class)
class TaskTextLimitHttpTest {

    private static final long 员工 = 5L;
    private static final String AUTHORIZATION = "Bearer task-text-limit";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TaskService taskService;

    @MockitoBean
    private PermissionService permissions;

    @MockitoBean
    private RelationReadGate relationReadGate;

    @BeforeEach
    void setUp() {
        when(permissions.currentActor(any())).thenReturn(new UserFact(员工, Role.EMPLOYEE));
        TaskDetailResponse detail = new TaskDetailResponse(
                1L, "任务", "详情", TaskStatus.IN_PROGRESS, TaskSource.PERSONAL, 员工,
                Instant.parse("2026-10-01T01:00:00Z"),
                Instant.parse("2026-10-05T01:00:00Z"),
                null,
                Instant.parse("2026-10-01T01:00:00Z"),
                List.of());
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenReturn(new TaskSubmissionResponse(detail, null));
    }

    @Test
    @DisplayName("名称 200 个 ASCII 通过，201 拒绝")
    void nameAsciiBoundary() throws Exception {
        post("a".repeat(200), "详情").andExpect(status().isOk());
        post("a".repeat(201), "详情")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.name").exists());
    }

    @Test
    @DisplayName("名称按 UTF-16 单元：100 个 emoji=200 通过，101 个=202 拒绝")
    void nameUtf16Boundary() throws Exception {
        post("😀".repeat(100), "详情").andExpect(status().isOk());
        post("😀".repeat(101), "详情")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.name").exists());
    }

    @Test
    @DisplayName("详情 20000 个 ASCII 通过，20001 拒绝")
    void detailAsciiBoundary() throws Exception {
        post("任务", "d".repeat(20000)).andExpect(status().isOk());
        post("任务", "d".repeat(20001))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.detail").exists());
    }

    @Test
    @DisplayName("详情按 UTF-16 单元：10000 个 emoji=20000 通过，10001 个=20002 拒绝")
    void detailUtf16Boundary() throws Exception {
        post("任务", "😀".repeat(10000)).andExpect(status().isOk());
        post("任务", "😀".repeat(10001))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.detail").exists());
    }

    private org.springframework.test.web.servlet.ResultActions post(String name, String detail)
            throws Exception {
        String body = "{\"name\":\"" + name + "\",\"detail\":\"" + detail
                + "\",\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                + "\"assigneeUserIds\":[2]}";
        return mockMvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders
                .post("/api/tasks")
                .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                .contentType(MediaType.APPLICATION_JSON)
                .content(body));
    }
}
