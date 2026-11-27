package com.pandora.server.tests.TaskUserTest;

import com.pandora.server.tests.*;

import com.pandora.server.controller.TaskController;
import com.pandora.server.controller.TaskUserController;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.PersonalTopTaskResponse;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.List;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 任务—用户关系接口的对外契约：统一响应体、五个错误族、请求接入与路径。
 *
 * <p>只加载 Web 层，服务层以替身注入，因此不需要数据库。权限与状态前提的判定
 * 属服务层，由 {@link TaskUserServiceTest} 覆盖；本测试验「服务层给出结果之后，
 * 对外的样子」。
 */
@WebMvcTest(controllers = TaskUserController.class)
@Import(com.pandora.server.controller.ApiTimeJsonConfig.class)
public class TaskUserApiTest {

    private static final long 员工 = 5L;

    private static final String AUTHORIZATION = "Bearer task-user-test-token";

    private static final TaskSummaryResponse TASK = new TaskSummaryResponse(
            1L,
            "写周报",
            TaskStatus.IN_PROGRESS,
            员工,
            Instant.parse("2026-10-01T01:00:00Z"),
            Instant.parse("2026-10-05T01:00:00Z"),
            Instant.parse("2026-10-01T01:00:00Z"),
            10,
            员工);

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TaskUserService taskUserService;

    @MockitoBean
    private TaskService taskService;

    @MockitoBean
    private PermissionService permissions;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenAnswer(invocation -> {
            String token = invocation.getArgument(0);
            if (token == null || token.isBlank()) {
                throw ApiException.unauthenticated();
            }
            return new UserFact(员工, Role.EMPLOYEE);
        });
    }

    // ── 成功响应 ─────────────────────────────────────────────────

    @Test
    @DisplayName("主页前十条：统一响应体，data 为任务摘要数组")
    void homeUsesUnifiedEnvelope() throws Exception {
        when(taskUserService.homeTopTen(员工)).thenReturn(List.of(TASK));

        mockMvc.perform(get("/api/tasks/assigned/home")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data[0].id").value(1))
                .andExpect(jsonPath("$.data[0].status").value("IN_PROGRESS"));
    }

    @Test
    @DisplayName("首页公司十大任务：路径、统一响应体与当前身份")
    void upcomingHomeUsesCurrentActorAndUnifiedEnvelope() throws Exception {
        when(taskUserService.upcomingHome(员工)).thenReturn(List.of(TASK));

        mockMvc.perform(get("/api/tasks/assigned/upcoming-home")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data[0].id").value(1))
                .andExpect(jsonPath("$.data[0].endTime").value("2026-10-05T01:00:00.000Z"));

        verify(taskUserService).upcomingHome(员工);
        verify(taskUserService, org.mockito.Mockito.never()).homeTopTen(员工);
    }

    @Test
    @DisplayName("候选：分页外壳含 last 与 total")
    void candidatesCarryPagingContract() throws Exception {
        when(taskUserService.candidateTasks(员工, 0, 10))
                .thenReturn(PageResult.of(List.of(TASK), 0, 10, 15));

        mockMvc.perform(get("/api/tasks/assigned/candidates")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("page", "0")
                        .param("size", "10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].id").value(1))
                .andExpect(jsonPath("$.data.last").value(false))
                .andExpect(jsonPath("$.data.total").value(15));
    }

    @Test
    @DisplayName("本人名单读取：条目含展示顺序与任务摘要")
    void personalTopReturnsOrderAndTask() throws Exception {
        when(taskUserService.personalTop(员工))
                .thenReturn(List.of(new PersonalTopTaskResponse(1, TASK)));

        mockMvc.perform(get("/api/tasks/assigned/personal-top")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].displayOrder").value(1))
                .andExpect(jsonPath("$.data[0].task.id").value(1));
    }

    @Test
    @DisplayName("名单整次替换：请求体条目原样交给服务层")
    void replacePersonalTopHandsEntriesToService() throws Exception {
        when(taskUserService.replacePersonalTop(anyLong(), anyList()))
                .thenReturn(List.of(new PersonalTopTaskResponse(1, TASK)));

        mockMvc.perform(put("/api/tasks/assigned/personal-top")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"entries\":[{\"taskId\":1,\"displayOrder\":1}]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].displayOrder").value(1));

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<PersonalTopTasksRequest.Entry>> captor =
                ArgumentCaptor.forClass(List.class);
        verify(taskUserService).replacePersonalTop(anyLong(), captor.capture());
        assertEquals(1, captor.getValue().size());
        assertEquals(1L, captor.getValue().get(0).taskId());
        assertEquals(1, captor.getValue().get(0).displayOrder());
    }

    @Test
    @DisplayName("关联人读取与整组替换")
    void assigneesReadAndWrite() throws Exception {
        when(taskUserService.listAssigneeIds(员工, 1L)).thenReturn(List.of(2L, 3L));
        TaskDetailResponse detail = new TaskDetailResponse(
                1L,
                "写周报",
                "详情",
                TaskStatus.PENDING_REVIEW,
                员工,
                10,
                员工,
                Instant.parse("2026-10-01T01:00:00Z"),
                Instant.parse("2026-10-05T01:00:00Z"),
                null,
                Instant.parse("2026-10-01T01:00:00Z"),
                List.of(2L));
        when(taskService.replaceAssignees(anyLong(), anyLong(), anyList())).thenReturn(detail);

        mockMvc.perform(get("/api/tasks/1/assignees")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0]").value(2))
                .andExpect(jsonPath("$.data[1]").value(3));

        mockMvc.perform(put("/api/tasks/1/assignees")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userIds\":[2]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.assigneeIds[0]").value(2))
                .andExpect(jsonPath("$.data.status").value("PENDING_REVIEW"));
    }

    // ── 错误族 ───────────────────────────────────────────────────

    @Test
    @DisplayName("不存在：404 且 code 为 NOT_FOUND")
    void notFoundFamily() throws Exception {
        when(taskUserService.personalTop(员工)).thenThrow(ApiException.assignmentNotFound());

        mockMvc.perform(get("/api/tasks/assigned/personal-top")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("无权限：403 且 code 为 FORBIDDEN")
    void forbiddenFamily() throws Exception {
        when(taskService.replaceAssignees(anyLong(), anyLong(), anyList()))
                .thenThrow(ApiException.forbidden());

        mockMvc.perform(put("/api/tasks/1/assignees")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userIds\":[2]}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("状态冲突：409 且 code 为 STATE_CONFLICT")
    void stateConflictFamily() throws Exception {
        when(taskUserService.replacePersonalTop(anyLong(), anyList()))
                .thenThrow(ApiException.stateConflict("展示顺序冲突，名单未改变"));

        mockMvc.perform(put("/api/tasks/assigned/personal-top")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"entries\":[]}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("STATE_CONFLICT"));
    }

    @Test
    @DisplayName("已关闭任务关联人 PUT：409 且 code 为 STATE_CONFLICT")
    void closedTaskAssigneePutIsStateConflict() throws Exception {
        when(taskService.replaceAssignees(anyLong(), anyLong(), anyList()))
                .thenThrow(ApiException.stateConflict("已关闭的任务不可修改关联人"));

        mockMvc.perform(put("/api/tasks/1/assignees")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userIds\":[2]}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("STATE_CONFLICT"));
    }

    @Test
    @DisplayName("校验失败：400 并指明字段")
    void validationFamily() throws Exception {
        when(taskUserService.candidateTasks(anyLong(), anyInt(), anyInt()))
                .thenThrow(ApiException.validation("size", "每页条数须在 1 到 100 之间"));

        mockMvc.perform(get("/api/tasks/assigned/candidates")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("size", "500"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.size").exists());
    }

    @Test
    @DisplayName("未认证：缺少共享凭据时 401，且不进入服务层")
    void missingActorIsUnauthenticated() throws Exception {
        mockMvc.perform(get("/api/tasks/assigned/home"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        verifyNoInteractions(taskUserService);
    }

    @Test
    @DisplayName("未预期异常：500 且不泄露堆栈")
    void unexpectedIsInternalErrorWithoutLeaks() throws Exception {
        when(taskUserService.personalTop(员工))
                .thenThrow(new IllegalStateException("内部细节-hunter2"));

        mockMvc.perform(get("/api/tasks/assigned/personal-top")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                .andExpect(content().string(not(containsString("hunter2"))));
    }

    // ── 请求接入的校验 ───────────────────────────────────────────

    @Test
    @DisplayName("名单超过十条：400 由请求校验拦下，不进入服务层")
    void moreThanTenEntriesIsRejectedBeforeService() throws Exception {
        StringBuilder body = new StringBuilder("{\"entries\":[");
        for (int index = 0; index < 11; index++) {
            if (index > 0) {
                body.append(',');
            }
            body.append("{\"taskId\":").append(index + 1)
                    .append(",\"displayOrder\":").append(index + 1).append('}');
        }
        body.append("]}");

        mockMvc.perform(put("/api/tasks/assigned/personal-top")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body.toString()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));

        verifyNoInteractions(taskUserService);
    }

    @Test
    @DisplayName("关联人列表缺失：400 并指明字段")
    void missingAssigneeListIsRejected() throws Exception {
        mockMvc.perform(put("/api/tasks/1/assignees")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.userIds").exists());

        verifyNoInteractions(taskUserService);
    }
}
