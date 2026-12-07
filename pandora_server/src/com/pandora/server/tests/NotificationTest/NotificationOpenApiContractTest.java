package com.pandora.server.tests.NotificationTest;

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

/** 两份机器快照必须声明通知列表的真实条件读取：If-None-Match、ETag 与 304。 */
public class NotificationOpenApiContractTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    @Test
    @DisplayName("通知分页快照声明If-None-Match、ETag响应头与304")
    void notificationPageDeclaresConditionalRead() throws Exception {
        for (Path path : List.of(serverContract(), clientContract())) {
            assertTrue(Files.isRegularFile(path), "缺少契约快照：" + path);
            JsonNode operation = JSON.readTree(Files.readString(path))
                    .path("paths").path("/api/notifications").path("get");
            assertFalse(operation.isMissingNode(), path + " 缺少通知分页 operation");

            List<String> parameters = new ArrayList<>();
            operation.path("parameters").forEach(parameter -> parameters.add(parameter.path("name").asString()));
            assertTrue(parameters.contains("If-None-Match"),
                    path + " 必须导出 If-None-Match 请求头");

            JsonNode responses = operation.path("responses");
            assertFalse(responses.path("304").isMissingNode(),
                    path + " 必须声明 304 响应");
            JsonNode notModified = responses.path("304");
            assertTrue(notModified.path("content").isMissingNode()
                            || notModified.path("content").isObject()
                            && notModified.path("content").isEmpty(),
                    path + " 的 304 不得声明响应正文");
            for (String status : List.of("200", "304")) {
                JsonNode etag = responses.path(status).path("headers").path("ETag");
                assertFalse(etag.isMissingNode(), path + " 的 " + status + " 必须声明 ETag 响应头");
                assertEquals("string", etag.path("schema").path("type").asString(),
                        path + " 的 " + status + " ETag 必须是字符串头");
            }
            JsonNode vary = responses.path("200").path("headers").path("Vary");
            assertFalse(vary.isMissingNode(), path + " 的 200 必须声明 Vary 响应头");
            assertEquals("string", vary.path("schema").path("type").asString(),
                    path + " 的 Vary 必须是字符串头");
        }
    }

    private static Path serverContract() {
        Path direct = Path.of("pandora_server", "openapi.json");
        return Files.isRegularFile(direct) ? direct : Path.of("openapi.json");
    }

    private static Path clientContract() {
        Path direct = Path.of("pandora_actions", "openapi", "openapi.json");
        return Files.isRegularFile(direct) ? direct : Path.of("..", "pandora_actions", "openapi", "openapi.json");
    }
}
