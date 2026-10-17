package com.pandora.server.services;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 外部大模型的调用封装。全项目<b>唯一</b>一处对外网络集成。
 *
 * <h2>OpenAI 兼容的一次性 JSON 调用</h2>
 *
 * <p>一次请求、一个完整 JSON 返回。不用长链多工具来回拼装 —— 后者要维护
 * 会话状态与中间结果，复杂度与收益不成比例。
 *
 * <h2>只取 content，不取思维链</h2>
 *
 * <p>推理模型的响应里除 {@code content} 外还有一个 {@code reasoning_content}
 * （思维链）。<b>合同要的是 content</b>，思维链不是报告内容的一部分。
 * 只有当 {@code content} 为空时才判失败，即使思维链写得很热闹 ——
 * 拿思维链充当报告，就是把过程当成了结论。
 *
 * <h2>不降级</h2>
 *
 * <p>未配置端点 / 密钥 / 模型，或上游超时、报错、返回为空，一律抛
 * {@code AI_UPSTREAM_FAILED}。<b>没有</b>「关闭 AI」或「使用模拟数据」
 * 一类的开关 —— 那种开关名为配置项，实为把旁路写进了产品。
 */
@Service
public class ExternalModelClient {

    private static final Logger log = LoggerFactory.getLogger(ExternalModelClient.class);

    private static final JsonMapper MAPPER = JsonMapper.builder().build();

    /** 请求模式：供应商能力在部署前确认好，运行期不改换。 */
    public enum ResponseFormat {
        /** 要求返回 JSON 对象。 */
        JSON_OBJECT,
        /** 要求按 JSON Schema 返回。 */
        JSON_SCHEMA,
        /** 不附加强制，仅靠提示词约束。 */
        NONE;

        /** 按配置字面量解析。 */
        static ResponseFormat of(String raw) {
            if (raw == null || raw.isBlank()) {
                return JSON_OBJECT;
            }
            return switch (raw.trim().toLowerCase(java.util.Locale.ROOT)) {
                case "json_object" -> JSON_OBJECT;
                case "json_schema" -> JSON_SCHEMA;
                case "none" -> NONE;
                default -> throw new IllegalStateException(
                        "未知的模型请求模式：" + raw + "（取值为 json_object / json_schema / none）");
            };
        }
    }

    private final String baseUrl;
    private final String apiKey;
    private final String model;
    private final int maxTokens;
    private final ResponseFormat responseFormat;
    private final HttpClient httpClient;
    private final Duration requestTimeout;

    public ExternalModelClient(
            @Value("${pandora.ai.base-url:}") String baseUrl,
            @Value("${pandora.ai.api-key:}") String apiKey,
            @Value("${pandora.ai.model:}") String model,
            @Value("${pandora.ai.max-tokens:8192}") int maxTokens,
            @Value("${pandora.ai.response-format:json_object}") String responseFormat,
            @Value("${pandora.ai.connect-timeout-seconds:15}") long connectTimeoutSeconds,
            @Value("${pandora.ai.read-timeout-seconds:180}") long readTimeoutSeconds) {
        this.baseUrl = baseUrl == null ? "" : baseUrl.trim();
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.model = model == null ? "" : model.trim();
        this.maxTokens = maxTokens;
        this.responseFormat = ResponseFormat.of(responseFormat);
        this.requestTimeout = Duration.ofSeconds(readTimeoutSeconds);
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(connectTimeoutSeconds))
                .build();
    }

    /**
     * 发起一次对话补全。
     *
     * @param systemPrompt 系统提示词，承载角色与输出合同
     * @param userPrompt   用户提示词，承载本次的输入上下文
     * @return 模型返回的内容文本
     * @throws ApiException {@code AI_UPSTREAM_FAILED}，未配置、超时、报错或返回为空
     */
    public String complete(String systemPrompt, String userPrompt) {
        if (baseUrl.isEmpty() || apiKey.isEmpty() || model.isEmpty()) {
            throw ApiException.aiUpstreamFailed("分析服务未配置，无法生成报告");
        }

        String body = MAPPER.writeValueAsString(buildRequestBody(systemPrompt, userPrompt));
        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(endpoint()))
                .timeout(requestTimeout)
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + apiKey)
                .POST(HttpRequest.BodyPublishers.ofString(body, java.nio.charset.StandardCharsets.UTF_8))
                .build();

        HttpResponse<String> response;
        try {
            response = httpClient.send(request, HttpResponse.BodyHandlers.ofString(
                    java.nio.charset.StandardCharsets.UTF_8));
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw ApiException.aiUpstreamFailed("分析服务调用被中断");
        } catch (Exception ex) {
            // 超时、连不上、DNS 失败都归到这里。文案不带内部细节，原因进日志。
            log.warn("外部模型调用失败：{}", ex.toString());
            throw ApiException.aiUpstreamFailed("分析服务暂时不可用");
        }

        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            log.warn("外部模型返回状态 {}，响应体前 200 字：{}", response.statusCode(), head(response.body()));
            throw ApiException.aiUpstreamFailed("分析服务返回异常");
        }
        return extractContent(response.body());
    }

    /**
     * 取 content。
     *
     * <p>{@code finish_reason} 为 {@code length} 时直接判失败：输出被截断，
     * JSON 一定不完整（推理模型把思维链也算进 {@code max_tokens}，这一条
     * 尤其常见），此时拼出来的半截 JSON 不该进校验。
     */
    private String extractContent(String responseBody) {
        JsonNode root;
        try {
            root = MAPPER.readTree(responseBody);
        } catch (RuntimeException ex) {
            throw ApiException.aiUpstreamFailed("分析服务返回无法解析");
        }
        JsonNode choice = root.path("choices").path(0);
        String finishReason = choice.path("finish_reason").asString("");
        if ("length".equals(finishReason)) {
            throw ApiException.aiUpstreamFailed("分析服务输出被截断");
        }
        String content = choice.path("message").path("content").asString("");
        if (content == null || content.isBlank()) {
            throw ApiException.aiUpstreamFailed("分析服务返回内容为空");
        }
        return content;
    }

    private Map<String, Object> buildRequestBody(String systemPrompt, String userPrompt) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model);
        body.put("messages", List.of(
                Map.of("role", "system", "content", systemPrompt),
                Map.of("role", "user", "content", userPrompt)));
        body.put("max_tokens", maxTokens);
        body.put("stream", false);
        switch (responseFormat) {
            case JSON_OBJECT -> body.put("response_format", Map.of("type", "json_object"));
            case JSON_SCHEMA -> body.put("response_format", Map.of(
                    "type", "json_schema",
                    "json_schema", Map.of(
                            "name", "pandora_ai_report",
                            "strict", true,
                            "schema", MAPPER.readTree(AiSchemas.JSON_SCHEMA))));
            case NONE -> {
                // 不附加强制：判据仍由服务端校验。
            }
        }
        return body;
    }

    private String endpoint() {
        String trimmed = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        return trimmed.endsWith("/chat/completions") ? trimmed : trimmed + "/chat/completions";
    }

    private static String head(String text) {
        if (text == null) {
            return "";
        }
        return text.length() <= 200 ? text : text.substring(0, 200);
    }
}
