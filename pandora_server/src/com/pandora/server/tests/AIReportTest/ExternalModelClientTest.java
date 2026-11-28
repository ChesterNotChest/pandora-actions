package com.pandora.server.tests.AIReportTest;
import com.pandora.server.services.AIReportModule.AiSchemas;
import com.pandora.server.services.AIReportModule.ExternalModelClient;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.*;



import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 首次完整 JSON 与单次修订工具的请求/响应边界。
 *
 * <p>不发真实网络请求：只验证请求体只提供一个工具、首次生成不提供工具，
 * 以及响应中工具调用的接受与拒绝规则。真正的 HTTP 发送由现有调用路径覆盖。
 */
public class ExternalModelClientTest {

    private static final JsonMapper MAPPER = JsonMapper.builder().build();

    private final ExternalModelClient client = new ExternalModelClient(
            "https://example.test/v1", "test-key", "test-model", 1024, "json_object", 1, 1);

    private static String revisionResponse(String argumentsJson) {
        return """
                {"choices":[{"message":{"tool_calls":[
                  {"type":"function","function":{"name":"revise_report","arguments":%s}}
                ]}}]}
                """.formatted(MAPPER.writeValueAsString(argumentsJson));
    }

    private static String twoToolCallsResponse() {
        return """
                {"choices":[{"message":{"tool_calls":[
                  {"type":"function","function":{"name":"revise_report","arguments":"{}"}},
                  {"type":"function","function":{"name":"revise_report","arguments":"{}"}}
                ]}}]}
                """;
    }

    @Test
    @DisplayName("首次生成请求不提供工具，保留 JSON 输出模式")
    void firstGenerationHasNoTools() {
        Map<String, Object> body = client.buildRequestBody("system", "user", false);

        assertFalse(body.containsKey("tools"));
        assertEquals(Map.of("type", "json_object"), body.get("response_format"));
    }

    @Test
    @DisplayName("修订请求只提供一个 revise_report 工具并强制选择")
    @SuppressWarnings("unchecked")
    void revisionBodyHasSingleForcedTool() {
        Map<String, Object> body = client.buildRequestBody("system", "user", true);

        assertFalse(body.containsKey("response_format"));
        List<Map<String, Object>> tools = (List<Map<String, Object>>) body.get("tools");
        assertEquals(1, tools.size());
        Map<String, Object> function = (Map<String, Object>) tools.get(0).get("function");
        assertEquals(AiSchemas.REVISION_TOOL_NAME, function.get("name"));
        assertEquals(AiSchemas.REVISION_TOOL_DESCRIPTION, function.get("description"));
        assertTrue(function.get("parameters").toString().contains("\"additionalProperties\":false"));
        assertTrue(function.get("parameters").toString().contains("\"minProperties\":0"));

        Map<String, Object> choice = (Map<String, Object>) body.get("tool_choice");
        assertEquals("function", choice.get("type"));
        assertEquals(AiSchemas.REVISION_TOOL_NAME,
                ((Map<String, Object>) choice.get("function")).get("name"));
    }

    @Test
    @DisplayName("接受恰好一个 revise_report 调用的参数")
    void acceptsSingleRevisionToolCall() {
        String arguments = "{\"recentAdvice\":\"- 新建议\"}";

        assertEquals(arguments, client.extractRevisionArguments(revisionResponse(arguments)));
    }

    @Test
    @DisplayName("接受空对象修订参数：表示无需修改")
    void acceptsEmptyRevisionArguments() {
        assertEquals("{}", client.extractRevisionArguments(revisionResponse("{}")));
    }

    @Test
    @DisplayName("接受以对象而非字符串返回的工具参数")
    void acceptsObjectArguments() {
        String response = """
                {"choices":[{"message":{"tool_calls":[
                  {"type":"function","function":{"name":"revise_report","arguments":{"portrait":"- 新"}}}
                ]}}]}
                """;

        assertTrue(client.extractRevisionArguments(response).contains("\"portrait\""));
    }

    @Test
    @DisplayName("没有工具调用、多个工具调用、其它工具与空白参数都拒绝")
    void rejectsInvalidToolCalls() {
        String noCall = """
                {"choices":[{"message":{"content":"{\\"portrait\\":\\"- a\\"}"}}]}
                """;
        String otherTool = """
                {"choices":[{"message":{"tool_calls":[
                  {"type":"function","function":{"name":"other_tool","arguments":"{}"}}
                ]}}]}
                """;
        String blankArguments = revisionResponse("   ");

        for (String response : List.of(noCall, twoToolCallsResponse(), otherTool, blankArguments)) {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> client.extractRevisionArguments(response));
            assertEquals("AI_UPSTREAM_FAILED", ex.code());
        }
    }

    @Test
    @DisplayName("缺配置时启动自检列出缺项，不泄露配置值")
    void missingConfigurationListsOnlyNames() {
        ExternalModelClient empty = new ExternalModelClient("", "", "", 1024, "json_object", 1, 1);

        assertEquals(List.of("AI_BASE_URL", "AI_API_KEY", "AI_MODEL"), empty.missingConfiguration());
        assertFalse(empty.configured());
    }
}
