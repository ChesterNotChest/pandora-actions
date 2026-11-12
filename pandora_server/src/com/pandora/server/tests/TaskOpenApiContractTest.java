package com.pandora.server.tests;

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

/**
 * 创建任务必须至少一个关联人：该约束必须体现在导出的契约快照中，
 * 而不是只存在于运行时的请求体校验。
 */
class TaskOpenApiContractTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();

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
