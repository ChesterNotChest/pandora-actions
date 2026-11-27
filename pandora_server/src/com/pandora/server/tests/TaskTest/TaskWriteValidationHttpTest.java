package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.controller.TaskController;
import com.pandora.server.controller.TaskUserController;
import com.pandora.server.controller.UserRequestJsonStrictness;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.junit.jupiter.api.Assertions.assertEquals;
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
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 任务写入与查询参数的 HTTP 校验边界：编辑/重提与创建共用同一 UTF-16 上限，
 * 查询时刻缺偏移被拒，持久化失败映射为 500 且不泄露内部信息。
 */
@WebMvcTest(controllers = {TaskController.class, TaskUserController.class})
@Import({ApiTimeJsonConfig.class, UserRequestJsonStrictness.class})
public class TaskWriteValidationHttpTest {

    private static final long 员工 = 5L;
    private static final String AUTHORIZATION = "Bearer task-write-validation-token";

    private final TaskFixture serviceFixture = new TaskFixture();

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TaskService taskService;

    @MockitoBean
    private TaskUserService taskUserService;

    @MockitoBean
    private PermissionService permissions;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenReturn(new UserFact(员工, Role.EMPLOYEE));
        when(taskService.create(anyLong(), any(TaskCreateRequest.class)))
                .thenAnswer(invocation -> serviceFixture.service.create(
                        invocation.getArgument(0), invocation.getArgument(1)));
    }

    @Test
    @DisplayName("编辑入口与创建共用 200/20,000 上限：超限返回 400 并定位字段")
    void editRejectsOverLimitNameAndDetail() throws Exception {
        mockMvc.perform(put("/api/tasks/1")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(editBody("a".repeat(201), "d".repeat(20_001))))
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
                        .content(editBody("a".repeat(201), "d".repeat(20_001))))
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
    @DisplayName("root 必须选择有效部门：真实服务校验 null/不存在，合法部门真实创建")
    void rootMustChooseValidDepartment() throws Exception {
        serviceFixture.orgFacts.department(11, null, false);
        for (long actor : new long[]{1L, 2L}) {
            Role role = actor == 1L ? Role.ADMIN : Role.FOUNDER;
            when(permissions.currentActor(any())).thenReturn(new UserFact(actor, role));

            assertRootRejected(actor, "missing", "");
            assertRootRejected(actor, "null", ",\"departmentId\":null");
            assertRootRejected(actor, "absent", ",\"departmentId\":999");
            assertRootRejected(actor, "archived", ",\"departmentId\":11");

            String name = "root-" + actor + "-legal";
            mockMvc.perform(post("/api/tasks")
                            .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(rootBody(name, ",\"departmentId\":10")))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.task.departmentId").value(10))
                    .andExpect(jsonPath("$.data.task.creatorId").value(actor))
                    .andExpect(jsonPath("$.data.task.responsibleUserId").value(actor))
                    .andExpect(jsonPath("$.data.task.status").value(
                            actor == 1L ? "PENDING_REVIEW" : "IN_PROGRESS"));

            var created = serviceFixture.repository.all().stream()
                    .filter(task -> name.equals(task.getName()))
                    .findFirst().orElseThrow();
            assertEquals(Integer.valueOf(10), created.getDepartmentId());
            assertEquals(actor, created.getCreatorId());
            assertEquals(actor, created.getResponsibleUserId());
        }
    }

    private void assertRootRejected(long actor, String name, String departmentField) throws Exception {
        int before = serviceFixture.repository.all().size();
        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(rootBody("root-" + actor + "-" + name, departmentField)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.departmentId").exists());
        assertEquals(before, serviceFixture.repository.all().size(), "非法 root 请求不得写任务");
    }

    @Test
    @DisplayName("创建逐字段提交旧 owner/creator/responsible：各自整单 400，不触发任务写入")
    void legacyOwnerAndDepartmentFieldsRejected() throws Exception {
        for (String field : new String[]{"creatorId", "responsibleUserId", "ownerId"}) {
            mockMvc.perform(post("/api/tasks")
                            .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(createBodyWith(field, "5")))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields." + field + "").exists());

            verifyNoInteractions(taskService);
        }
    }

    @Test
    @DisplayName("合法 departmentId 创建请求通过严格 JSON 边界并进入服务层")
    void legalDepartmentCreateReachesService() throws Exception {
        mockMvc.perform(post("/api/tasks")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"任务\",\"detail\":\"详情\","
                                + "\"startTime\":\"2026-10-01T09:00:00+08:00\","
                                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                                + "\"assigneeUserIds\":[2],\"departmentId\":10}"))
                .andExpect(status().isOk());

        ArgumentCaptor<TaskCreateRequest> request = ArgumentCaptor.forClass(TaskCreateRequest.class);
        verify(taskService).create(eq(员工), request.capture());
        assertEquals(Integer.valueOf(10), request.getValue().departmentId());
    }

    @Test
    @DisplayName("编辑逐字段提交只读部门/负责人/创建人/eventType/旧数组：各自整单 400")
    void readOnlyDepartmentAndResponsible() throws Exception {
        for (String field : new String[]{"departmentId", "responsibleUserId", "creatorId",
                "eventType", "departments", "teams", "ownerId"}) {
            String value = switch (field) {
                case "departmentId" -> "10";
                case "responsibleUserId", "creatorId", "ownerId" -> "5";
                case "eventType" -> "\"TASK_ASSIGNED\"";
                case "departments" -> "[10]";
                case "teams" -> "[20]";
                default -> throw new IllegalArgumentException(field);
            };
            mockMvc.perform(put("/api/tasks/1")
                            .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(editBodyWith(field, value)))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields." + field + "").exists());

            verifyNoInteractions(taskService);
        }
    }

    @Test
    @DisplayName("重提携带只读部门/负责人/创建人字段：整单 400，不触发任务写入")
    void resubmitRejectsLegacyOwnerAndDepartmentFields() throws Exception {
        mockMvc.perform(post("/api/tasks/1/resubmit")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"任务\",\"detail\":\"详情\","
                                + "\"startTime\":\"2026-10-01T09:00:00+08:00\","
                                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                                + "\"departmentId\":10,\"responsibleUserId\":5,"
                                + "\"ownerId\":5,\"departments\":[10],\"teams\":[20]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.departmentId").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("审核请求携带旧归属/负责人字段：整单 400，不触发审核")
    void reviewRejectsLegacyOwnerAndDepartmentFields() throws Exception {
        mockMvc.perform(post("/api/tasks/1/review")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"ACCEPT\",\"departmentId\":10,"
                                + "\"responsibleUserId\":5,\"creatorId\":5,"
                                + "\"departments\":[10],\"teams\":[20]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.departmentId").exists());

        verifyNoInteractions(taskService);
    }

    @Test
    @DisplayName("关联人替换携带 owner/department 字段：整单 400，不触发关联或任务写入")
    void assigneesRejectLegacyOwnerAndDepartmentFields() throws Exception {
        mockMvc.perform(put("/api/tasks/1/assignees")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userIds\":[5],\"ownerId\":5}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.ownerId").exists());

        verifyNoInteractions(taskService, taskUserService);
    }

    private static String body(String name, String detail) {
        return "{\"name\":\"" + name + "\",\"detail\":\"" + detail
                + "\",\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                + "\"assigneeUserIds\":[2]}";
    }

    private static String createBodyWith(String field, String value) {
        return "{\"name\":\"任务\",\"detail\":\"详情\","
                + "\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                + "\"assigneeUserIds\":[2],\"departmentId\":10,\""
                + field + "\":" + value + "}";
    }

    private static String editBodyWith(String field, String value) {
        return "{\"name\":\"任务\",\"detail\":\"详情\","
                + "\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\",\""
                + field + "\":" + value + "}";
    }

    private static String rootBody(String name, String departmentField) {
        return "{\"name\":\"" + name + "\",\"detail\":\"详情\","
                + "\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\","
                + "\"assigneeUserIds\":[5]" + departmentField + "}";
    }

    private static String editBody(String name, String detail) {
        return "{\"name\":\"" + name + "\",\"detail\":\"" + detail
                + "\",\"startTime\":\"2026-10-01T09:00:00+08:00\","
                + "\"endTime\":\"2026-10-05T09:00:00+08:00\"}";
    }
}
