package com.pandora.server.tests;

import com.pandora.server.controller.TaskController;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.TaskService;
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
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 任务接口的对外契约：错误族的 code 与 HTTP 语义、统一响应体形状、请求接入。
 *
 * <p>只加载 Web 层（{@code @WebMvcTest}），服务层以替身注入，因此<b>不需要数据库</b>。
 * 判权限、判状态前提属于服务层，由 {@link TaskServiceTest} 与 {@link TaskReviewTest}
 * 覆盖；本测试验的是「服务层给出 code 之后，对外的样子」。
 */
@WebMvcTest(controllers = TaskController.class)
@Import(com.pandora.server.controller.ApiTimeJsonConfig.class)
class TaskApiTest {

    private static final long 员工 = 5L;

    private static final String AUTHORIZATION = "Bearer task-test-token";

    private static final TaskDetailResponse SAMPLE = new TaskDetailResponse(
            1L,
            "写周报",
            "本周详情",
            TaskStatus.PENDING_REVIEW,
            TaskSource.PERSONAL,
            员工,
            Instant.parse("2026-10-01T01:00:00Z"),
            Instant.parse("2026-10-05T01:00:00Z"),
            null,
            Instant.parse("2026-10-01T01:00:00Z"),
            List.of(7L, 8L));

    private static final String VALID_BODY = """
            {"name":"写周报","detail":"本周详情",
             "startTime":"2026-10-01T09:00:00+08:00","endTime":"2026-10-05T09:00:00+08:00",
             "assigneeUserIds":[2]}
            """;

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TaskService taskService;

    @MockitoBean
    private PermissionService permissions;

    @MockitoBean
    private RelationReadGate relationReadGate;

    /**
     * Web 切片不启动真实认证；身份解析由共享 {@link PermissionService} 负责，
     * 这里只验证控制器确实从它取操作者、并且不再读取自报标识头。
     */
    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenAnswer(invocation -> {
            String token = invocation.getArgument(0);
            if (token == null || token.isBlank()) {
                throw ApiException.unauthenticated();
            }
            return new UserFact(员工, Role.EMPLOYEE);
        });
        when(permissions.currentActor("Bearer invalid")).thenThrow(ApiException.unauthenticated());
    }

    // ── 成功响应 ─────────────────────────────────────────────────

    @Test
    @DisplayName("创建成功：统一响应体的 success 为 true，数据位于 data")
    void successUsesUnifiedEnvelope() throws Exception {
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenReturn(new TaskSubmissionResponse(SAMPLE, null));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.error").isEmpty())
                .andExpect(jsonPath("$.data.task.id").value(1))
                .andExpect(jsonPath("$.data.task.status").value("PENDING_REVIEW"))
                .andExpect(jsonPath("$.data.task.startTime").value("2026-10-01T01:00:00.000Z"))
                .andExpect(jsonPath("$.data.notice").isEmpty());
    }

    @Test
    @DisplayName("详情 JSON 包含当前查看者的审核资格投影")
    void detailSerializesReviewEligibility() throws Exception {
        TaskDetailResponse eligible = new TaskDetailResponse(
                SAMPLE.id(), SAMPLE.name(), SAMPLE.detail(), SAMPLE.status(), SAMPLE.source(),
                SAMPLE.creatorId(), SAMPLE.startTime(), SAMPLE.endTime(), SAMPLE.completedTime(),
                SAMPLE.createdTime(), SAMPLE.assigneeIds(), List.of(), false, true);
        when(taskService.detail(anyLong(), anyLong())).thenReturn(eligible);

        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.reviewEligible").value(true));
    }

    @Test
    @DisplayName("控制器只做接入：操作者原样交给服务层，自身不判权限")
    void controllerHandsTheActorToTheService() throws Exception {
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenReturn(new TaskSubmissionResponse(SAMPLE, null));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isOk());

        ArgumentCaptor<Long> actor = ArgumentCaptor.forClass(Long.class);
        verify(taskService).create(actor.capture(), any(TaskCreateRequest.class));
        assertEquals(员工, actor.getValue(), "操作者来自共享认证边界，由服务层判定其权限");
    }

    @Test
    @DisplayName("创建请求的初始标签按原顺序交给服务层")
    void createPassesInitialTagsToService() throws Exception {
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenReturn(new TaskSubmissionResponse(SAMPLE, null));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"写周报","detail":"本周详情",
                                 "startTime":"2026-10-01T09:00:00+08:00",
                                 "endTime":"2026-10-05T09:00:00+08:00",
                                 "assigneeUserIds":[2],
                                 "initialTagIds":[9,7,9]}
                                """))
                .andExpect(status().isOk());

        ArgumentCaptor<TaskCreateRequest> request = ArgumentCaptor.forClass(TaskCreateRequest.class);
        verify(taskService).create(eq(员工), request.capture());
        assertEquals(List.of(9L, 7L, 9L), request.getValue().initialTagIds(),
                "控制器只做接入，去重与校验由服务层负责");
    }

    // ── 错误族 ───────────────────────────────────────────────────

    @Test
    @DisplayName("不存在：404 且 code 为 NOT_FOUND")
    void notFoundFamily() throws Exception {
        when(taskService.detail(anyLong(), anyLong())).thenThrow(ApiException.taskNotFound());

        mockMvc.perform(get("/api/tasks/999").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("无权限：403 且 code 为 FORBIDDEN，与不存在可区分")
    void forbiddenFamily() throws Exception {
        when(taskService.detail(anyLong(), anyLong())).thenThrow(ApiException.forbidden());

        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("状态冲突：409 且 code 为 STATE_CONFLICT")
    void stateConflictFamily() throws Exception {
        when(taskService.terminate(anyLong(), anyLong()))
                .thenThrow(ApiException.stateConflict("只有进行中的任务可以申请关闭"));

        mockMvc.perform(post("/api/tasks/1/terminate")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("STATE_CONFLICT"))
                .andExpect(jsonPath("$.error.message").value("只有进行中的任务可以申请关闭"));
    }

    @Test
    @DisplayName("校验失败：400 且 code 为 VALIDATION_FAILED，并指明字段")
    void validationFamily() throws Exception {
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenThrow(ApiException.validation("endTime", "结束时间不能早于开始时间"));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.endTime")
                        .value("结束时间不能早于开始时间"));
    }

    @Test
    @DisplayName("未认证：缺少共享凭据时 401，且不进入服务层")
    void missingActorIsUnauthenticated() throws Exception {
        mockMvc.perform(get("/api/tasks/1"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("共享凭据无效：同样归入未认证")
    void malformedActorIsUnauthenticated() throws Exception {
        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, "Bearer invalid"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }

    @Test
    @DisplayName("公司完成率仍需认证：缺少凭据 401 且不进入服务层")
    void completionRateRequiresAuthentication() throws Exception {
        mockMvc.perform(get("/api/tasks/completion-rate"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("未预期异常：500 且不泄露堆栈或异常类名")
    void unexpectedIsInternalErrorWithoutLeaks() throws Exception {
        when(taskService.detail(anyLong(), anyLong()))
                .thenThrow(new IllegalStateException("内部细节-数据库口令是 hunter2"));

        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                .andExpect(content().string(not(containsString("hunter2"))))
                .andExpect(content().string(not(containsString("IllegalStateException"))));
    }

    // ── 请求接入的校验 ───────────────────────────────────────────

    @Test
    @DisplayName("请求体字段缺失：400 并指明字段名")
    void blankNameIsRejected() throws Exception {
        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"  \",\"startTime\":\"2026-10-01T09:00:00+08:00\","
                                + "\"endTime\":\"2026-10-05T09:00:00+08:00\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.name").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("创建任务必须至少一个关联人：缺省与空数组都 400，且不进入服务层")
    void missingAssigneesIsRejected() throws Exception {
        String base = "{\"name\":\"写周报\","
                + "\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\"";

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(base + "}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.assigneeUserIds")
                        .value("请至少选择一个关联人"));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(base + ",\"assigneeUserIds\":[]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.assigneeUserIds")
                        .value("请至少选择一个关联人"));

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("枚举取值不存在：400 而非 500 —— 拼错一个取值不该看起来像服务端崩了")
    void unknownEnumValueIsValidationFailure() throws Exception {
        mockMvc.perform(post("/api/tasks/1/review")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"MAYBE\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
    }

    @Test
    @DisplayName("查询参数类型不符：400 并指明参数名")
    void wrongQueryParameterTypeIsValidationFailure() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("status", "NOT_A_STATUS"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.status").exists());
    }

    @Test
    @DisplayName("集合读取：keyword、range 与 associatedOnly 原样交给服务层")
    void listPassesKeywordAndRangeToService() throws Exception {
        Instant start = Instant.parse("2026-09-30T16:00:00Z");
        Instant end = Instant.parse("2026-10-31T15:59:59Z");
        when(taskService.list(eq(员工), any(), eq(" alpha "), eq(start), eq(end), eq(true),
                isNull(), eq(false), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("keyword", " alpha ")
                        .param("rangeStart", "2026-10-01T00:00:00+08:00")
                        .param("rangeEnd", "2026-10-31T23:59:59+08:00")
                        .param("associatedOnly", "true"))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), eq(" alpha "), eq(start), eq(end), eq(true),
                isNull(), eq(false), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：mineOnly 与事件类型原样交给服务层")
    void listPassesMineOnlyAndEventTypeToService() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false),
                isNull(), eq(true), eq(TaskSource.PERSONAL), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("mineOnly", "true")
                        .param("eventType", "PERSONAL"))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false),
                isNull(), eq(true), eq(TaskSource.PERSONAL), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：未知事件类型返回 400 并指明参数")
    void unknownEventTypeIsValidationFailure() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("eventType", "TEAM"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.eventType").exists());
    }

    @Test
    @DisplayName("集合读取：不传 mineOnly 与事件类型时按默认交给服务层")
    void listDefaultsMineOnlyAndEventType() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：不传 associatedOnly 时按 false 交给服务层")
    void listDefaultsAssociatedOnlyToFalse() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("旧调用不传目标人员时行为不变：目标参数为 null")
    void existingListQueriesWithoutTargetRemainUnchanged() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("associatedOnly", "false"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0));

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：日期格式非法返回 400 并指明参数")
    void malformedRangeStartIsValidationFailure() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("rangeStart", "2026/10/01"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.rangeStart").exists());
    }

    @Test
    @DisplayName("完成率月份格式不符：400 并指明字段")
    void malformedMonthIsValidationFailure() throws Exception {
        mockMvc.perform(get("/api/tasks/completion-rate").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION).param("month", "2026/10"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.month").exists());
    }

    @Test
    @DisplayName("失败响应与成功响应同构：data 为 null，error.fields 非 null")
    void failureEnvelopeIsIsomorphic() throws Exception {
        when(taskService.detail(anyLong(), anyLong())).thenThrow(ApiException.forbidden());

        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error.fields").exists());
    }

    @Test
    @DisplayName("中文以 UTF-8 正确编码")
    void chineseIsEncodedAsUtf8() throws Exception {
        when(taskService.terminate(anyLong(), anyLong()))
                .thenThrow(ApiException.stateConflict("任务状态已变化"));

        mockMvc.perform(post("/api/tasks/1/terminate")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(jsonPath("$.error.message").value("任务状态已变化"));
    }

    @Test
    @DisplayName("请求体时刻必须带偏移，无偏移被拒")
    void offsetlessBodyTimeIsRejected() throws Exception {
        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"任务\",\"startTime\":\"2026-10-01T09:00:00\","
                                + "\"endTime\":\"2026-10-05T09:00:00\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
    }

    @Test
    @DisplayName("请求体时刻小数位超过 3 位（含 .123000）被拒")
    void bodyNanosTextIsRejected() throws Exception {
        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"任务\",\"startTime\":\"2026-10-01T09:00:00.123000+08:00\","
                                + "\"endTime\":\"2026-10-05T09:00:00+08:00\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
    }

    @Test
    @DisplayName("查询时刻小数位超过 3 位被拒并定位字段")
    void queryNanosTextIsRejected() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("rangeStart", "2026-10-01T00:00:00.123000+08:00")
                        .param("rangeEnd", "2026-10-31T23:59:59+08:00"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.rangeStart").exists());
    }

    @Test
    @DisplayName("查询时刻偏移超出 -12:00..+14:00 被拒")
    void queryOffsetOutOfRangeIsRejected() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("rangeStart", "2026-10-01T00:00:00+14:01")
                        .param("rangeEnd", "2026-10-31T23:59:59+14:01"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.rangeStart").exists());
    }
    @Test
    void closureRequestSerializesPendingStateWithoutCompletionTime() throws Exception {
        var pending = new TaskDetailResponse(1L, "申请关闭", "详情", TaskStatus.TO_BE_CLOSED,
                TaskSource.PERSONAL, 员工, SAMPLE.startTime(), SAMPLE.endTime(), null,
                SAMPLE.createdTime(), List.of());
        when(taskService.terminate(员工, 1L)).thenReturn(pending);
        mockMvc.perform(post("/api/tasks/1/terminate")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("TO_BE_CLOSED"))
                .andExpect(jsonPath("$.data.completedTime").isEmpty());
    }
}
