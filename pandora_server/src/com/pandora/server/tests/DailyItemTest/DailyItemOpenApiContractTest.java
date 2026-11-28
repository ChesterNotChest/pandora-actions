package com.pandora.server.tests.DailyItemTest;


import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;

/** 已提交的两份 OpenAPI 快照都含每日事项端点、显式 operationId 与 snake_case 字段。 */
public class DailyItemOpenApiContractTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    @Test
    @DisplayName("两份契约快照的路径、operationId 与字段一致")
    void snapshotsContainDailyItemEndpoints() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            assertTrue(Files.isRegularFile(path), "缺少契约快照：" + path);
            JsonNode root = JSON.readTree(Files.readString(path));
            JsonNode paths = root.path("paths");

            assertOperation(paths, "/api/daily-items", "get", "dailyItemList");
            assertOperation(paths, "/api/daily-items", "post", "dailyItemCreate");
            assertOperation(paths, "/api/daily-items/{id}", "patch", "dailyItemUpdate");
            assertOperation(paths, "/api/daily-items/{id}", "delete", "dailyItemDelete");

            JsonNode queryParameters = paths.path("/api/daily-items").path("get").path("parameters");
            assertTrue(parameterNames(queryParameters).containsAll(
                    List.of("start_time_from", "start_time_to")), path + " 缺少范围查询参数");
            assertFalse(parameterNames(queryParameters).contains("page"));
            assertFalse(parameterNames(queryParameters).contains("size"));
            assertFalse(parameterNames(queryParameters).stream()
                    .anyMatch(name -> name.equals("owner_id") || name.equals("ownerId")),
                    path + " 不应暴露 owner 查询参数");

            JsonNode schemas = root.path("components").path("schemas");
            for (String schema : List.of(
                    "DailyItemCreateRequest", "DailyItemEditRequest", "DailyItemView")) {
                JsonNode properties = schemas.path(schema).path("properties");
                assertTrue(properties.has("start_time"), path + " / " + schema + " 缺少 start_time");
                assertFalse(properties.has("owner_id"), path + " / " + schema + " 暴露 owner_id");
                assertFalse(properties.has("ownerId"), path + " / " + schema + " 暴露 ownerId");
                assertTrue(properties.has("end_time"), path + " / " + schema + " 缺少 end_time");
            }

            JsonNode view = schemas.path("DailyItemView").path("properties");
            assertEquals(Set.of("id", "content", "start_time", "end_time"), Set.copyOf(fieldNames(view)),
                    path + " 的 DailyItemView 应只暴露最小字段");
        }
    }

    @Test
    @DisplayName("两份契约快照都把每日事项范围边界标为必填 String")
    void rangeBoundsAreRequiredStrings() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            JsonNode queryParameters = JSON.readTree(Files.readString(path))
                    .path("paths").path("/api/daily-items").path("get").path("parameters");
            for (String name : List.of("start_time_from", "start_time_to")) {
                JsonNode parameter = parameter(queryParameters, path, name);
                assertTrue(parameter.path("required").asBoolean(), path + " 的 " + name + " 应为必填");
                assertEquals("query", parameter.path("in").asString(), path + " 的 " + name + " 应为查询参数");
                assertEquals("string", parameter.path("schema").path("type").asString(),
                        path + " 的 " + name + " 应为 String");
                assertFalse(parameter.path("schema").has("format"),
                        path + " 的 " + name + " 不应声明 format，避免生成客户端改为 DateTime");
            }
        }
    }

    @Test
    @DisplayName("生成客户端每日事项范围参数保持必填字符串")
    void generatedDailyItemRangeUsesRequiredStrings() throws Exception {
        Path source = Path.of("..", "pandora_actions", "lib", "core", "api", "generated", "openapi.swagger.dart");
        String dart = Files.readString(source);
        int start = dart.indexOf("apiDailyItemsGet({");
        int end = dart.indexOf("})", start);
        assertTrue(start >= 0 && end > start, "缺少生成客户端的范围读取方法");
        String signature = dart.substring(start, end);
        assertTrue(signature.contains("required String? startTimeFrom"));
        assertTrue(signature.contains("required String? startTimeTo"));
    }

    private static JsonNode parameter(JsonNode parameters, Path path, String name) {
        if (parameters.isArray()) {
            for (JsonNode parameter : parameters) {
                if (name.equals(parameter.path("name").asString())) {
                    return parameter;
                }
            }
        }
        throw new AssertionError(path + " 缺少范围参数 " + name);
    }

    private static void assertOperation(JsonNode paths, String resource, String method, String operationId) {
        JsonNode operation = paths.path(resource).path(method);
        assertFalse(operation.isMissingNode(), "缺少 " + method + " " + resource);
        assertEquals(operationId, operation.path("operationId").asString(),
                method + " " + resource + " 的 operationId");
    }

    private static List<String> parameterNames(JsonNode parameters) {
        List<String> names = new java.util.ArrayList<>();
        if (parameters.isArray()) {
            parameters.forEach(parameter -> names.add(parameter.path("name").asString()));
        }
        return names;
    }

    private static List<String> fieldNames(JsonNode properties) {
        List<String> names = new java.util.ArrayList<>();
        properties.propertyNames().forEach(names::add);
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
