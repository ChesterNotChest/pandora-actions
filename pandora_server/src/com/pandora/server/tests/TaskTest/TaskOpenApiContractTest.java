package com.pandora.server.tests.TaskTest;


import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.TaskAssigneesRequest;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSummaryResponse;

/**
 * 创建任务必须至少一个关联人：该约束必须体现在导出的契约快照中，
 * 而不是只存在于运行时的请求体校验。
 */
public class TaskOpenApiContractTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    @Test
    @DisplayName("任务列表导出条件请求头和无正文 304")
    void taskListExposesConditionalReadContract() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode get = JSON.readTree(Files.readString(path))
                    .path("paths").path("/api/tasks").path("get");
            assertTrue(parameterNames(get.path("parameters")).contains("If-None-Match"));
            JsonNode notModified = get.path("responses").path("304");
            assertFalse(notModified.isMissingNode());
            assertTrue(notModified.path("content").isMissingNode());
            assertFalse(notModified.path("headers").path("ETag").isMissingNode());
        }
    }

    @Test
    @DisplayName("两份契约快照都把关联人声明为必填且至少一项")
    void snapshotsRequireAssigneeUserIds() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            assertTrue(Files.isRegularFile(path), "缺少契约快照：" + path);
            JsonNode schema = JSON.readTree(Files.readString(path))
                    .path("components").path("schemas").path("TaskCreateRequest");

            assertFalse(schema.isMissingNode(), path + " 缺少 TaskCreateRequest");
            assertTrue(requiredNames(schema).contains("assigneeUserIds"),
                    path + " 的 required 必须包含 assigneeUserIds");
            assertEquals(1,
                    schema.path("properties").path("assigneeUserIds").path("minItems").asInt(),
                    path + " 的 assigneeUserIds 必须有 minItems=1");
        }
    }

    @Test
    @DisplayName("任务删除接口不出现在两份契约快照")
    void taskDeleteOperationIsAbsent() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode paths = JSON.readTree(Files.readString(path)).path("paths");
            assertTrue(paths.path("/api/tasks/{taskId}").path("delete").isMissingNode(),
                    path + " 不应导出任务 DELETE operation");
        }
    }

    @Test
    @DisplayName("任务列表不暴露 eventType 参数")
    void taskListDoesNotExposeEventType() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            List<String> names = parameterNames(JSON.readTree(Files.readString(path))
                    .path("paths").path("/api/tasks").path("get").path("parameters"));
            assertFalse(names.contains("eventType"), path + " 不应导出 eventType 参数");
        }
    }

    @Test
    @DisplayName("任务列表导出 creatorId/responsibleUserId 过滤参数")
    void taskListExposesIdentityFilters() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            List<String> names = parameterNames(JSON.readTree(Files.readString(path))
                    .path("paths").path("/api/tasks").path("get").path("parameters"));
            assertTrue(names.containsAll(List.of("creatorId", "responsibleUserId")),
                    path + " 缺少 creatorId/responsibleUserId 过滤参数");
        }
    }

    @Test
    @DisplayName("任务创建/编辑/审核/关联人输入不暴露不可变与旧归属字段")
    void taskInputsDoNotExposeImmutableAndLegacyFields() throws Exception {
        List<String> immutable = List.of("creatorId", "responsibleUserId", "ownerId", "owner",
                "departments", "teams", "eventType");
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode schemas = JSON.readTree(Files.readString(path))
                    .path("components").path("schemas");
            for (String schema : List.of("TaskCreateRequest", "TaskEditRequest",
                    "TaskReviewRequest", "TaskAssigneesRequest")) {
                assertFalse(schemas.path(schema).isMissingNode(),
                        path + " 缺少 " + schema);
                JsonNode properties = schemas.path(schema).path("properties");
                for (String field : immutable) {
                    assertFalse(properties.has(field), path + " " + schema + " 暴露 " + field);
                }
                if (!"TaskCreateRequest".equals(schema)) {
                    assertFalse(properties.has("departmentId"),
                            path + " " + schema + " 暴露 departmentId");
                }
            }
        }
    }

    @Test
    @DisplayName("任务创建输入导出合法 departmentId")
    void taskCreateExposesDepartmentId() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode create = JSON.readTree(Files.readString(path))
                    .path("components").path("schemas").path("TaskCreateRequest").path("properties");
            assertTrue(create.has("departmentId"), path + " TaskCreateRequest 缺少 departmentId");
        }
    }

    @Test
    @DisplayName("任务详情/摘要暴露单部门与当前负责人")
    void taskResponsesExposeSingleOwnership() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode schemas = JSON.readTree(Files.readString(path))
                    .path("components").path("schemas");
            for (String schema : List.of("TaskDetailResponse", "TaskSummaryResponse")) {
                assertFalse(schemas.path(schema).isMissingNode(),
                        path + " 缺少 " + schema);
                JsonNode properties = schemas.path(schema).path("properties");
                assertTrue(properties.has("departmentId"),
                        path + " " + schema + " 缺少 departmentId");
                assertTrue(properties.has("responsibleUserId"),
                        path + " " + schema + " 缺少 responsibleUserId");
            }
        }
    }

    @Test
    @DisplayName("任务详情/摘要不暴露旧归属数组")
    void taskResponsesOmitLegacyArrays() throws Exception {
        List<String> legacy = List.of("departments", "teams", "owners", "responsibleUsers",
                "responsibleUserIds");
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode schemas = JSON.readTree(Files.readString(path))
                    .path("components").path("schemas");
            for (String schema : List.of("TaskDetailResponse", "TaskSummaryResponse")) {
                JsonNode properties = schemas.path(schema).path("properties");
                for (String field : legacy) {
                    assertFalse(properties.has(field), path + " " + schema + " 暴露 " + field);
                }
            }
        }
    }

    @Test
    @DisplayName("标签目标 add/remove 没有请求体契约")
    void tagTargetMutationsHaveNoRequestBody() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode paths = JSON.readTree(Files.readString(path)).path("paths");
            JsonNode tag = paths.path("/api/targets/{targetType}/{targetId}/tags/{tagId}");
            assertTrue(tag.path("put").path("requestBody").isMissingNode(),
                    path + " tag add 不应导出 requestBody");
            assertTrue(tag.path("delete").path("requestBody").isMissingNode(),
                    path + " tag remove 不应导出 requestBody");
        }
    }

    private static List<String> parameterNames(JsonNode parameters) {
        List<String> names = new ArrayList<>();
        if (parameters.isArray()) {
            parameters.forEach(parameter -> names.add(parameter.path("name").asString()));
        }
        return names;
    }

    private static List<String> requiredNames(JsonNode schema) {
        List<String> names = new ArrayList<>();
        schema.path("required").forEach(node -> names.add(node.asString()));
        return names;
    }

    private static Path serverContract() {
        Path direct = Path.of("pandora_server", "openapi.json");
        return Files.isRegularFile(direct) ? direct : Path.of("openapi.json");
    }

    private static Path clientContract() {
        Path direct = Path.of("pandora_actions", "openapi", "openapi.json");
        return Files.isRegularFile(direct) ? direct
                : Path.of("..", "pandora_actions", "openapi", "openapi.json");
    }
}
