package com.pandora.server.services.shared.ai;

import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * OpenAI 兼容模型的最小共享 HTTP 技术层。
 *
 * <p>只负责配置、单次 HTTP 请求、响应 content/单工具参数提取与白名单元数据日志；
 * 报告与合同识别各自维护自己的提示词、schema 与业务解析，不在此处建立通用
 * 工具循环或多轮 agent。
 */
@Component
public class OpenAiCompatibleModelClient {

    private static final JsonMapper MAPPER = JsonMapper.builder().build();

    /** 请求模式：供应商能力在部署前确认好，运行期不改换。 */
    public enum ResponseFormat {
        JSON_OBJECT,
        JSON_SCHEMA,
        NONE;

        static ResponseFormat of(String raw) {
            if (raw == null || raw.isBlank()) {
                return JSON_OBJECT;
            }
            return switch (raw.trim().toLowerCase(Locale.ROOT)) {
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
    private final Logger log;

    @Autowired
    public OpenAiCompatibleModelClient(
            @Value("${pandora.ai.base-url:}") String baseUrl,
            @Value("${pandora.ai.api-key:}") String apiKey,
            @Value("${pandora.ai.model:}") String model,
            @Value("${pandora.ai.max-tokens:8192}") int maxTokens,
            @Value("${pandora.ai.response-format:json_object}") String responseFormat,
            @Value("${pandora.ai.connect-timeout-seconds:15}") long connectTimeoutSeconds,
            @Value("${pandora.ai.read-timeout-seconds:180}") long readTimeoutSeconds) {
        this(baseUrl, apiKey, model, maxTokens, responseFormat, connectTimeoutSeconds,
                readTimeoutSeconds, LoggerFactory.getLogger(OpenAiCompatibleModelClient.class));
    }

    public OpenAiCompatibleModelClient(String baseUrl, String apiKey, String model, int maxTokens,
                                       String responseFormat, long connectTimeoutSeconds,
                                       long readTimeoutSeconds, Logger log) {
        this.baseUrl = baseUrl == null ? "" : baseUrl.trim();
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.model = model == null ? "" : model.trim();
        this.maxTokens = maxTokens;
        this.responseFormat = ResponseFormat.of(responseFormat);
        this.requestTimeout = Duration.ofSeconds(readTimeoutSeconds);
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(connectTimeoutSeconds))
                .build();
        this.log = log;
    }

    public List<String> missingConfiguration() {
        List<String> missing = new ArrayList<>();
        if (baseUrl.isEmpty()) {
            missing.add("AI_BASE_URL");
        }
        if (apiKey.isEmpty()) {
            missing.add("AI_API_KEY");
        }
        if (model.isEmpty()) {
            missing.add("AI_MODEL");
        }
        return List.copyOf(missing);
    }

    public boolean configured() {
        return missingConfiguration().isEmpty();
    }

    public void warnIfIncomplete() {
        List<String> missing = missingConfiguration();
        if (!missing.isEmpty()) {
            log.warn("AI 分析服务配置不完整，报告生成将按 AI_UPSTREAM_FAILED 失败；缺少：{}", missing);
        }
    }

    public Duration requestTimeout() {
        return requestTimeout;
    }

    /**
     * 单次 JSON 输出请求。timeout 为本次剩余预算，实际 HTTP 超时取配置读取超时与
     * 剩余预算的较小值；json_schema 模式使用调用方提供的 schema 名称与 JSON。
     */
    public String completeJson(String systemPrompt, String userPrompt, String schemaName,
                               String schemaJson, Duration timeout) {
        return send(buildJsonRequestBody(systemPrompt, userPrompt, schemaName, schemaJson),
                timeout, "generate", "none", false);
    }

    /** 同一请求中按顺序提交全部图片和文字提示。 */
    public String completeJsonWithImages(String systemPrompt, String userPrompt,
                                         List<String> imageDataUrls, String schemaName,
                                         String schemaJson, Duration timeout) {
        if (imageDataUrls.isEmpty()) {
            throw ApiErrors.upstreamFailed("缺少待识别的图片");
        }
        List<Map<String, Object>> content = new ArrayList<>(imageDataUrls.size() + 1);
        for (String url : imageDataUrls) {
            content.add(Map.of("type", "image_url", "image_url", Map.of("url", url)));
        }
        content.add(Map.of("type", "text", "text", userPrompt));
        return send(jsonRequestBody(systemPrompt, content, schemaName, schemaJson),
                timeout, "generate", "none", false);
    }

    /**
     * 单次工具调用请求：只提供一个工具并强制选择，响应必须恰好包含一个该工具调用。
     */
    public String completeSingleTool(String systemPrompt, String userPrompt,
                                     String toolName, String toolDescription, String toolSchemaJson,
                                     Duration timeout) {
        return send(buildSingleToolRequestBody(systemPrompt, userPrompt, toolName, toolDescription,
                        toolSchemaJson),
                timeout, "revision", toolName, true);
    }

    public Map<String, Object> buildJsonRequestBody(String systemPrompt, String userPrompt,
                                                    String schemaName, String schemaJson) {
        return jsonRequestBody(systemPrompt, userPrompt, schemaName, schemaJson);
    }

    private Map<String, Object> jsonRequestBody(String systemPrompt, Object userContent,
                                                String schemaName, String schemaJson) {
        Map<String, Object> body = baseRequestBody(systemPrompt, userContent);
        switch (responseFormat) {
            case JSON_OBJECT -> body.put("response_format", Map.of("type", "json_object"));
            case JSON_SCHEMA -> body.put("response_format", Map.of(
                    "type", "json_schema",
                    "json_schema", Map.of(
                            "name", schemaName,
                            "strict", true,
                            "schema", MAPPER.readTree(schemaJson))));
            case NONE -> {
                // 不附加强制格式，判据仍由调用方校验。
            }
        }
        return body;
    }

    public Map<String, Object> buildSingleToolRequestBody(String systemPrompt, String userPrompt,
                                                          String toolName, String toolDescription,
                                                          String toolSchemaJson) {
        Map<String, Object> body = baseRequestBody(systemPrompt, userPrompt);
        body.put("tools", List.of(Map.of(
                "type", "function",
                "function", Map.of(
                        "name", toolName,
                        "description", toolDescription,
                        "parameters", MAPPER.readTree(toolSchemaJson)))));
        body.put("tool_choice", Map.of(
                "type", "function",
                "function", Map.of("name", toolName)));
        return body;
    }

    private Map<String, Object> baseRequestBody(String systemPrompt, Object userContent) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model);
        body.put("messages", List.of(
                Map.of("role", "system", "content", systemPrompt),
                Map.of("role", "user", "content", userContent)));
        body.put("max_tokens", maxTokens);
        body.put("stream", false);
        return body;
    }

    private String send(Map<String, Object> body,
                        Duration timeout, String mode, String tool, boolean toolResponse) {
        long started = System.nanoTime();
        if (!configured()) {
            trace(mode, tool, started, -1, "FAILED", "NOT_CONFIGURED", null);
            throw ApiErrors.upstreamFailed("分析服务未配置，无法生成报告");
        }
        if (timeout == null || timeout.isZero() || timeout.isNegative()) {
            trace(mode, tool, started, -1, "FAILED", "BUDGET_EXHAUSTED", null);
            return failBudget();
        }

        // 多页图片序列化也占用请求预算，直接输出 UTF-8 字节。
        byte[] encoded = MAPPER.writeValueAsBytes(body);
        Duration effective = effectiveTimeout(timeout.minusNanos(System.nanoTime() - started));
        if (effective == null) {
            trace(mode, tool, started, -1, "FAILED", "BUDGET_EXHAUSTED", null);
            return failBudget();
        }
        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(endpoint()))
                .timeout(effective)
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + apiKey)
                .POST(HttpRequest.BodyPublishers.ofByteArray(encoded))
                .build();

        HttpResponse<String> response;
        try {
            response = httpClient.send(request, HttpResponse.BodyHandlers.ofString(
                    StandardCharsets.UTF_8));
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            trace(mode, tool, started, -1, "FAILED", "INTERRUPTED", null);
            throw ApiErrors.upstreamFailed("分析服务调用被中断");
        } catch (Exception ex) {
            trace(mode, tool, started, -1, "FAILED", "IO_ERROR", null);
            throw ApiErrors.upstreamFailed("分析服务暂时不可用");
        }

        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            trace(mode, tool, started, response.statusCode(), "FAILED", "HTTP_ERROR", null);
            throw ApiErrors.upstreamFailed("分析服务返回异常");
        }
        try {
            String result = toolResponse
                    ? extractToolArguments(response.body(), tool)
                    : extractContent(response.body());
            trace(mode, tool, started, response.statusCode(), "SUCCEEDED", "ACCEPTED",
                    response.body());
            return result;
        } catch (BusinessException ex) {
            trace(mode, tool, started, response.statusCode(), "FAILED", "INVALID_RESPONSE",
                    response.body());
            throw ex;
        }
    }

    private static String failBudget() {
        throw ApiErrors.upstreamFailed("分析服务调用超时");
    }

    private Duration effectiveTimeout(Duration requested) {
        if (requested == null || requested.isZero() || requested.isNegative()) {
            return null;
        }
        if (requestTimeout.isZero() || requestTimeout.isNegative()) {
            return requested;
        }
        return requested.compareTo(requestTimeout) < 0 ? requested : requestTimeout;
    }

    /** 白名单元数据日志；不将上游返回、字段名或异常字符串写入日志。 */
    private void trace(String mode, String tool, long started, int status, String outcome,
                       String reason, String body) {
        long promptTokens = -1, completionTokens = -1;
        int toolCalls = 0;
        if (body != null) {
            try {
                JsonNode root = MAPPER.readTree(body);
                JsonNode usage = root.path("usage");
                promptTokens = safeCount(usage.path("prompt_tokens"));
                completionTokens = safeCount(usage.path("completion_tokens"));
                JsonNode tools = root.path("choices").path(0).path("message").path("tool_calls");
                if (tools.isArray()) toolCalls = tools.size();
            } catch (RuntimeException ignored) {
                // 无效响应没有可用的元信息
            }
        }
        log.info("ai_model_result attempt={} mode={} model={} stage=model outcome={} reason={} durationMs={} httpStatus={} tool={} toolCalls={} promptTokens={} completionTokens={}",
                MDC.get("reportAttempt"), mode, model, outcome, reason,
                (System.nanoTime() - started) / 1_000_000, status, tool, toolCalls,
                promptTokens, completionTokens);
    }

    private static long safeCount(JsonNode node) {
        return node.isIntegralNumber() && node.asLong(-1) >= 0 ? node.asLong(-1) : -1;
    }

    public String extractContent(String responseBody) {
        JsonNode root;
        try {
            root = MAPPER.readTree(responseBody);
        } catch (RuntimeException ex) {
            throw ApiErrors.upstreamFailed("分析服务返回无法解析");
        }
        JsonNode choice = root.path("choices").path(0);
        String finishReason = choice.path("finish_reason").asString("");
        if ("length".equals(finishReason)) {
            throw ApiErrors.upstreamFailed("分析服务输出被截断");
        }
        String content = choice.path("message").path("content").asString("");
        if (content == null || content.isBlank()) {
            throw ApiErrors.upstreamFailed("分析服务返回内容为空");
        }
        return content;
    }

    public String extractToolArguments(String responseBody, String toolName) {
        JsonNode root;
        try {
            root = MAPPER.readTree(responseBody);
        } catch (RuntimeException ex) {
            throw ApiErrors.upstreamFailed("分析服务返回无法解析");
        }
        JsonNode choice = root.path("choices").path(0);
        String finishReason = choice.path("finish_reason").asString("");
        if ("length".equals(finishReason)) {
            throw ApiErrors.upstreamFailed("分析服务输出被截断");
        }
        JsonNode toolCalls = choice.path("message").path("tool_calls");
        if (!toolCalls.isArray() || toolCalls.size() != 1) {
            throw ApiErrors.upstreamFailed("修订必须恰好返回一个工具调用");
        }
        JsonNode call = toolCalls.path(0);
        if (!"function".equals(call.path("type").asString(""))) {
            throw ApiErrors.upstreamFailed("修订返回的工具调用类型不正确");
        }
        JsonNode function = call.path("function");
        if (!toolName.equals(function.path("name").asString(""))) {
            throw ApiErrors.upstreamFailed("修订返回了未开放的工具");
        }
        JsonNode arguments = function.path("arguments");
        if (arguments.isString()) {
            String raw = arguments.asString();
            if (raw == null || raw.isBlank()) {
                throw ApiErrors.upstreamFailed("修订工具的参数为空");
            }
            return raw;
        }
        if (arguments.isObject()) {
            return MAPPER.writeValueAsString(arguments);
        }
        throw ApiErrors.upstreamFailed("修订工具的参数不是 JSON 对象");
    }

    private String endpoint() {
        String trimmed = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        return trimmed.endsWith("/chat/completions") ? trimmed : trimmed + "/chat/completions";
    }
}
