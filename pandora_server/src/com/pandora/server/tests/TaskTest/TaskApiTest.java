package com.pandora.server.tests.TaskTest;


import com.pandora.server.controller.AdminTaskArchiveController;
import com.pandora.server.controller.TaskController;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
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
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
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
import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.controller.UserRequestJsonStrictness;

/**
 * 任务接口的对外契约：错误族的 code 与 HTTP 语义、统一响应体形状、请求接入。
 *
 * <p>只加载 Web 层（{@code @WebMvcTest}），服务层以替身注入，因此<b>不需要数据库</b>。
 * 判权限、判状态前提属于服务层，由 {@link TaskServiceTest} 与 {@link TaskReviewTest}
 * 覆盖；本测试验的是「服务层给出 code 之后，对外的样子」。
 */
@WebMvcTest(controllers = {TaskController.class, AdminTaskArchiveController.class})
@Import({com.pandora.server.controller.ApiTimeJsonConfig.class,
        com.pandora.server.controller.UserRequestJsonStrictness.class})
public class TaskApiTest {

    private static final long 员工 = 5L;

    private static final String AUTHORIZATION = "Bearer task-test-token";

    private static final TaskDetailResponse SAMPLE = new TaskDetailResponse(
            1L,
            "写周报",
            "本周详情",
            TaskStatus.PENDING_REVIEW,
            员工,
            10,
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


    /** 创建/派发资格直接走真实服务与组织事实替身；真实 SQL 另由 SQLite 专项覆盖。 */
    private final TaskFixture fixture = new TaskFixture();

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
    void createRejectsResponsibleAndLegacyAffiliationFieldsBeforeService() throws Exception {
        for (String field : List.of("responsibleUserId", "responsible_user_id", "department_id", "deptId", "teamId")) {
            String body = """
                    {"name":"拒绝旧字段","detail":"正文","startTime":"2026-10-01T01:00:00Z",
                     "endTime":"2026-10-02T01:00:00Z","assigneeUserIds":[5],"departmentId":10,"%s":7}
                    """.formatted(field);
            mockMvc.perform(post("/api/tasks").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields." + field).exists());
        }
        verifyNoInteractions(taskService);
    }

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
                SAMPLE.id(), SAMPLE.name(), SAMPLE.detail(), SAMPLE.status(),
                SAMPLE.creatorId(), SAMPLE.departmentId(), SAMPLE.responsibleUserId(),
                SAMPLE.startTime(), SAMPLE.endTime(), SAMPLE.completedTime(),
                SAMPLE.createdTime(), SAMPLE.assigneeIds(), List.of(), false, true);
        when(taskService.detail(anyLong(), anyLong())).thenReturn(eligible);

        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.reviewEligible").value(true));
    }

    @Test
    @DisplayName("详情 JSON 包含单部门/当前负责人，不返回旧数组")
    void detailUsesSingleDepartmentAndCurrentOwnerWithoutLegacyArrays() throws Exception {
        when(taskService.detail(anyLong(), anyLong())).thenReturn(SAMPLE);

        mockMvc.perform(get("/api/tasks/1").header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.departmentId").value(10))
                .andExpect(jsonPath("$.data.responsibleUserId").value(5))
                .andExpect(jsonPath("$.data.creatorId").value(5))
                .andExpect(jsonPath("$.data.departments").doesNotExist())
                .andExpect(jsonPath("$.data.teams").doesNotExist())
                .andExpect(jsonPath("$.data.responsibleUsers").doesNotExist())
                .andExpect(jsonPath("$.data.responsibleUserIds").doesNotExist());
    }

    @Test
    @DisplayName("任务列表拒绝旧 eventType 参数并定位字段，不进入服务层")
    void taskEventTypeFilterRejected() throws Exception {
        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("eventType", "TASK_ASSIGNED"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.eventType").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("集合读取：creatorId 与 responsibleUserId 仅作为收窄过滤传给服务层")
    void listPassesCreatorAndResponsibleFilters() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), eq(4L), eq(5L), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("creatorId", "4")
                        .param("responsibleUserId", "5"))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), eq(4L), eq(5L), eq(0), eq(20));
    }

    @Test
    @DisplayName("管理员归档列表：部门节点与既有过滤原样交给服务层")
    void adminArchiveListPassesDepartmentAndFiltersToService() throws Exception {
        long admin = 1L;
        when(permissions.currentActor(AUTHORIZATION)).thenReturn(new UserFact(admin, Role.ADMIN));
        Instant start = Instant.parse("2026-09-30T16:00:00Z");
        Instant end = Instant.parse("2026-10-31T15:59:59Z");
        when(taskService.archived(eq(admin), any(), eq("历史"), eq(start), eq(end),
                eq(11), isNull(), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/admin/tasks/archive")
                        .header(AdminTaskArchiveController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("status", "PENDING_REVIEW")
                        .param("keyword", "历史")
                        .param("rangeStart", "2026-10-01T00:00:00+08:00")
                        .param("rangeEnd", "2026-10-31T23:59:59+08:00")
                        .param("departmentId", "11"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0));

        verify(taskService).archived(eq(admin), eq(List.of(TaskStatus.PENDING_REVIEW)),
                eq("历史"), eq(start), eq(end), eq(11), isNull(), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("管理员归档详情：只经归档只读 service 读取")
    void adminArchiveDetailUsesReadOnlyServiceProjection() throws Exception {
        long admin = 1L;
        when(permissions.currentActor(AUTHORIZATION)).thenReturn(new UserFact(admin, Role.ADMIN));
        when(taskService.archivedDetail(admin, 1L)).thenReturn(SAMPLE);

        mockMvc.perform(get("/api/admin/tasks/archive/1")
                        .header(AdminTaskArchiveController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(1))
                .andExpect(jsonPath("$.data.reviewEligible").value(false));

        verify(taskService).archivedDetail(admin, 1L);
    }

    @Test
    @DisplayName("归档读取不信任 x-role/x-id，缺少凭据仍返回 401")
    void archiveDoesNotTrustSelfReportedIdentityHeaders() throws Exception {
        mockMvc.perform(get("/api/admin/tasks/archive")
                        .header("x-role", "ADMIN")
                        .header("x-id", "1"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("归档读取按认证操作者交给 service，非管理员由 service 返回 403")
    void archiveRejectsNonAdministratorAtServiceBoundary() throws Exception {
        long founder = 2L;
        when(permissions.currentActor(AUTHORIZATION)).thenReturn(new UserFact(founder, Role.FOUNDER));
        when(taskService.archived(eq(founder), any(), any(), any(), any(), any(), any(), any(),
                eq(0), eq(20))).thenThrow(ApiException.forbidden());

        mockMvc.perform(get("/api/admin/tasks/archive")
                        .header(AdminTaskArchiveController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .header("x-role", "ADMIN"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));

        verify(taskService).archived(eq(founder), any(), any(), any(), any(), any(), any(), any(),
                eq(0), eq(20));
    }

    @Test
    @DisplayName("归档 departmentId 非正数由 service 返回 400 并定位字段")
    void archiveRejectsNonPositiveDepartmentId() throws Exception {
        long admin = 1L;
        when(permissions.currentActor(AUTHORIZATION)).thenReturn(new UserFact(admin, Role.ADMIN));
        when(taskService.archived(eq(admin), any(), any(), any(), any(), eq(0), any(), any(),
                eq(0), eq(20)))
                .thenThrow(ApiException.validation("departmentId", "部门标识必须为正整数"));

        mockMvc.perform(get("/api/admin/tasks/archive")
                        .header(AdminTaskArchiveController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("departmentId", "0"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.departmentId").exists());
    }

    @Test
    @DisplayName("归档 creatorId/responsibleUserId 非正数复用普通列表的 400 字段约定")
    void archiveRejectsNonPositiveIdentityFilters() throws Exception {
        long admin = 1L;
        when(permissions.currentActor(AUTHORIZATION)).thenReturn(new UserFact(admin, Role.ADMIN));
        when(taskService.archived(eq(admin), any(), any(), any(), any(), any(), eq(-1L), any(),
                eq(0), eq(20)))
                .thenThrow(ApiException.validation("creatorId", "创建人筛选必须为正整数"));
        when(taskService.archived(eq(admin), any(), any(), any(), any(), any(), any(), eq(-1L),
                eq(0), eq(20)))
                .thenThrow(ApiException.validation("responsibleUserId", "负责人筛选必须为正整数"));

        mockMvc.perform(get("/api/admin/tasks/archive")
                        .header(AdminTaskArchiveController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("creatorId", "-1"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.creatorId").exists());
        mockMvc.perform(get("/api/admin/tasks/archive")
                        .header(AdminTaskArchiveController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("responsibleUserId", "-1"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.responsibleUserId").exists());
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

    @Test
    @DisplayName("创建请求解析可选 customerIds")
    void createParsesOptionalCustomerIds() throws Exception {
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenReturn(new TaskSubmissionResponse(SAMPLE, null));

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isOk());
        ArgumentCaptor<TaskCreateRequest> omitted =
                ArgumentCaptor.forClass(TaskCreateRequest.class);
        verify(taskService).create(eq(员工), omitted.capture());
        assertNull(omitted.getValue().customerIds(),
                "缺省 customerIds 必须保持 null，由服务层视为不建立关系");

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"带客户任务","detail":"详情",
                                 "startTime":"2026-10-01T09:00:00+08:00",
                                 "endTime":"2026-10-05T09:00:00+08:00",
                                 "assigneeUserIds":[2],
                                 "customerIds":[5,5]}
                                """))
                .andExpect(status().isOk());
        ArgumentCaptor<TaskCreateRequest> present =
                ArgumentCaptor.forClass(TaskCreateRequest.class);
        verify(taskService, org.mockito.Mockito.times(2))
                .create(eq(员工), present.capture());
        assertEquals(List.of(5L, 5L), present.getAllValues().get(1).customerIds(),
                "重复标识由服务层按首次出现保序去重，控制器不擅自改写");

        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"负客户任务","detail":"详情",
                                 "startTime":"2026-10-01T09:00:00+08:00",
                                 "endTime":"2026-10-05T09:00:00+08:00",
                                 "assigneeUserIds":[2],
                                 "customerIds":[-1]}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.customerIds").exists());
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
                isNull(), eq(false), eq(false), isNull(), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("keyword", " alpha ")
                        .param("rangeStart", "2026-10-01T00:00:00+08:00")
                        .param("rangeEnd", "2026-10-31T23:59:59+08:00")
                        .param("associatedOnly", "true"))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), eq(" alpha "), eq(start), eq(end), eq(true),
                isNull(), eq(false), eq(false), isNull(), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：mineOnly 原样交给服务层")
    void listPassesMineOnlyToService() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false),
                isNull(), eq(true), eq(false), isNull(), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("mineOnly", "true"))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false),
                isNull(), eq(true), eq(false), isNull(), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：不传 mineOnly 时按默认交给服务层")
    void listDefaultsMineOnly() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), isNull(), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), isNull(), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("集合读取：不传 associatedOnly 时按 false 交给服务层")
    void listDefaultsAssociatedOnlyToFalse() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), isNull(), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk());

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), isNull(), isNull(), eq(0), eq(20));
    }

    @Test
    @DisplayName("旧调用不传目标人员时行为不变：目标参数为 null")
    void existingListQueriesWithoutTargetRemainUnchanged() throws Exception {
        when(taskService.list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), isNull(), isNull(), eq(0), eq(20)))
                .thenReturn(PageResult.of(List.of(), 0, 20, 0));

        mockMvc.perform(get("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("associatedOnly", "false"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0));

        verify(taskService).list(eq(员工), any(), any(), any(), any(), eq(false), isNull(),
                eq(false), eq(false), isNull(), isNull(), eq(0), eq(20));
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
                员工, 10, 员工, SAMPLE.startTime(), SAMPLE.endTime(), null,
                SAMPLE.createdTime(), List.of());
        when(taskService.terminate(员工, 1L)).thenReturn(pending);
        mockMvc.perform(post("/api/tasks/1/terminate")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("TO_BE_CLOSED"))
                .andExpect(jsonPath("$.data.completedTime").isEmpty());
    }

    // ── 创建/派发的部门与目标人员资格 ─────────────────────────────

    @Test
    void createRequiresEffectiveDepartment() {
        fixture.organization.user(TaskFixture.员工);
        var created = fixture.service.create(TaskFixture.员工,
                TaskFixture.createRequest("有效部门创建", TaskFixture.at(1), TaskFixture.at(5),
                        List.of(TaskFixture.员工), 10)).task();
        assertEquals(Integer.valueOf(10), created.departmentId());
        assertEquals(TaskFixture.员工, created.creatorId());
        assertEquals(TaskFixture.员工, created.responsibleUserId());

        int tasks = fixture.repository.all().size();
        int relations = fixture.taskUsers.all().size();
        ApiException forged = assertThrows(ApiException.class, () -> fixture.service.create(
                TaskFixture.员工, TaskFixture.createRequest("伪造部门", TaskFixture.at(1),
                        TaskFixture.at(5), List.of(TaskFixture.员工), 11)));
        assertEquals(ErrorCode.VALIDATION_FAILED, forged.getCode());
        assertTrue(forged.getFields().containsKey("departmentId"));
        assertEquals(tasks, fixture.repository.all().size());
        assertEquals(relations, fixture.taskUsers.all().size());

        fixture.orgFacts.person(901, Role.EMPLOYEE, true, 10, 99);
        fixture.organization.user(901);
        ApiException invalidNode = assertThrows(ApiException.class, () -> fixture.service.create(
                901, TaskFixture.createRequest("错配团队", TaskFixture.at(1), TaskFixture.at(5),
                        List.of(TaskFixture.员工), 10)));
        assertEquals(ErrorCode.FORBIDDEN, invalidNode.getCode(),
                "团队错配或停用成员没有创建资格，不能初始化任务负责人");
        assertEquals(tasks, fixture.repository.all().size());
        assertEquals(relations, fixture.taskUsers.all().size());
    }

    @Test
    void rootCreateAndDispatchRejectMissingOrNullDepartment() {
        fixture.organization.user(TaskFixture.员工);
        for (long root : List.of(TaskFixture.管理员, TaskFixture.创始人)) {
            int tasks = fixture.repository.all().size();
            int relations = fixture.taskUsers.all().size();
            for (TaskCreateRequest request : List.of(
                    TaskFixture.createRequest("根缺省部门", TaskFixture.at(1), TaskFixture.at(5),
                            List.of(TaskFixture.员工)),
                    TaskFixture.createRequest("根显式空部门", TaskFixture.at(1), TaskFixture.at(5),
                            List.of(TaskFixture.员工), (Integer) null))) {
                ApiException failure = assertThrows(ApiException.class,
                        () -> fixture.service.create(root, request));
                assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
                assertTrue(failure.getFields().containsKey("departmentId"));
                assertEquals(tasks, fixture.repository.all().size(), "不写任务");
                assertEquals(relations, fixture.taskUsers.all().size(), "不写关联或通知半套");
            }
        }
    }

    @Test
    void rootDispatchUsesExplicitDepartment() {
        fixture.organization.user(TaskFixture.员工);
        var dispatched = fixture.service.create(TaskFixture.管理员,
                TaskFixture.createRequest("顶层派发", TaskFixture.at(1), TaskFixture.at(5),
                        List.of(TaskFixture.员工), 10)).task();
        assertEquals(Integer.valueOf(10), dispatched.departmentId());
        assertEquals(TaskFixture.管理员, dispatched.creatorId());
        assertEquals(TaskFixture.管理员, dispatched.responsibleUserId());
        assertEquals(List.of(TaskFixture.员工), dispatched.assigneeIds());
        assertEquals(TaskStatus.IN_PROGRESS, dispatched.status(),
                "顶层派发使用显式部门，并由当前管理员创建动作即时通过");
    }

    @Test
    void unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment() {
        long unaffiliated = 900L;
        fixture.orgFacts.person(unaffiliated, Role.EMPLOYEE, true, null, null);
        fixture.organization.user(unaffiliated).user(TaskFixture.员工);
        int tasks = fixture.repository.all().size();
        int relations = fixture.taskUsers.all().size();
        for (List<Long> assignees : List.of(List.<Long>of(), List.of(TaskFixture.员工))) {
            ApiException failure = assertThrows(ApiException.class, () -> fixture.service.create(
                    unaffiliated, TaskFixture.createRequest("无部门绕过", TaskFixture.at(1),
                            TaskFixture.at(5), assignees, 10)));
            assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
            assertTrue(failure.getFields().containsKey("departmentId"));
        }
        assertEquals(tasks, fixture.repository.all().size(), "不写任务");
        assertEquals(relations, fixture.taskUsers.all().size(), "不写关联或通知");
    }

    @Test
    void creatorAndResponsibleFiltersIntersectVisibleScope() {
        long first = fixture.repository.seed(1, TaskFixture.队长, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(5), TaskFixture.atInstant(1),
                null, 10, TaskFixture.员工).getId();
        fixture.repository.seed(2, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(6), TaskFixture.atInstant(1),
                null, 10, TaskFixture.队长);
        long third = fixture.repository.seed(3, TaskFixture.队长, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(7), TaskFixture.atInstant(1),
                null, 10, TaskFixture.队长).getId();

        var byCreator = fixture.service.list(TaskFixture.老总, null, null, null, null,
                false, null, false, false, TaskFixture.队长, null, 0, 20);
        assertEquals(2, byCreator.total());
        assertTrue(ids(byCreator).containsAll(List.of(first, third)));

        var byResponsible = fixture.service.list(TaskFixture.老总, null, null, null, null,
                false, null, false, false, null, TaskFixture.员工, 0, 20);
        assertEquals(1, byResponsible.total());
        assertEquals(List.of(first), ids(byResponsible));

        var combined = fixture.service.list(TaskFixture.老总, null, null, null, null,
                false, null, false, false, TaskFixture.队长, TaskFixture.员工, 0, 1);
        assertEquals(1, combined.total(), "组合筛选与分页 total 使用同一可见集合");
        assertEquals(List.of(first), ids(combined));
    }

    @Test
    void identityFiltersDoNotGrantVisibility() {
        fixture.orgFacts.department(11, 6L, true)
                .team(21, 11, 6L, true)
                .person(6, Role.EMPLOYEE, true, 11, 21);
        long hidden = fixture.repository.seed(11, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(5), TaskFixture.atInstant(1),
                null, 11, 6L).getId();
        long visible = fixture.repository.seed(12, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(6), TaskFixture.atInstant(1),
                null, 10, TaskFixture.员工).getId();

        var byCreator = fixture.service.list(TaskFixture.员工, null, null, null, null,
                false, null, false, false, TaskFixture.员工, null, 0, 20);
        assertEquals(List.of(visible), ids(byCreator),
                "历史创建人筛选只收窄可见集合，不返回跨部门任务");
        var byResponsible = fixture.service.list(TaskFixture.员工, null, null, null, null,
                false, null, false, false, null, TaskFixture.员工, 0, 20);
        assertEquals(List.of(visible), ids(byResponsible));
        var combined = fixture.service.list(TaskFixture.员工, null, null, null, null,
                false, null, false, false, TaskFixture.员工, TaskFixture.员工, 0, 20);
        assertEquals(List.of(visible), ids(combined));
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.detail(TaskFixture.员工, hidden)).getCode(),
                "身份筛选不改变单资源查看锚点");
    }

    @Test
    void targetPersonFilterUsesCurrentAffiliationAndDoesNotGrantVisibility() {
        fixture.orgFacts.department(11, 6L, true)
                .team(21, 11, 6L, true)
                .person(6, Role.EMPLOYEE, true, 11, 21);
        long oldDepartment = fixture.repository.seed(21, 6L, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(5), TaskFixture.atInstant(1),
                null, 10, 6L).getId();
        long newDepartment = fixture.repository.seed(22, 6L, TaskStatus.IN_PROGRESS,
                TaskFixture.atInstant(1), TaskFixture.atInstant(6), TaskFixture.atInstant(1),
                null, 11, 6L).getId();
        fixture.taskUsers.seed(oldDepartment, TaskFixture.员工, 3);
        fixture.taskUsers.seed(newDepartment, TaskFixture.员工, null);

        assertEquals(List.of(oldDepartment), ids(targetList(TaskFixture.创始人, TaskFixture.员工)));

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 11, 21);
        assertEquals(List.of(newDepartment), ids(targetList(TaskFixture.创始人, TaskFixture.员工)),
                "调岗后立即排除旧部门保留关联");

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertEquals(List.of(oldDepartment), ids(targetList(TaskFixture.创始人, TaskFixture.员工)),
                "人员回到原部门后既有普通关联依法恢复");

        fixture.taskUsers.rowOf(oldDepartment, TaskFixture.员工).disable();
        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 11, 21);
        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertTrue(targetList(TaskFixture.创始人, TaskFixture.员工).items().isEmpty(),
                "显式失效的关联不能因资格恢复而复活");
        var removed = fixture.taskUsers.rowOf(oldDepartment, TaskFixture.员工);
        assertTrue(removed.isDisabled());
        assertNull(removed.getDisplayOrder(),
                "显式移除按既有合同清空展示顺序，但关系行仍保留且不能复活");
    }

    private PageResult<TaskSummaryResponse> targetList(long actor, long target) {
        return fixture.service.list(actor, null, null, null, null,
                false, target, false, false, null, null, 0, 20);
    }

    private static List<Long> ids(PageResult<TaskSummaryResponse> page) {
        return page.items().stream().map(TaskSummaryResponse::id).toList();
    }
}
