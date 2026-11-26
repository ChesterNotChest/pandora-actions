package com.pandora.server.services.AIReportModule;

import com.pandora.server.services.*;

import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;

import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 外部大模型的调用封装。全项目<b>唯一</b>一处对外网络集成。
 *
 * <h2>首次完整 JSON 与单次修订工具</h2>
 *
 * <p>尚无报告内容时，一次请求、一个完整三字段 JSON 返回；已有报告内容时，
 * 只提供 {@code revise_report} 一个工具，模型只提交需要修改的字段。两种
 * 模式都只发一次请求：不做长链多工具来回拼装，也不做自主工具循环。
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
@Component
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
     * 启动自检：配置不完整只告警，不阻止服务启动。
     *
     * <p>报告生成会在调用点按 {@code AI_UPSTREAM_FAILED} 失败；这里提前把缺项
     * 说清楚，避免新环境把「没配」误判成上游故障。凭据与端点值不进入日志。
     */
    @PostConstruct
    void warnIfIncomplete() {
        List<String> missing = missingConfiguration();
        if (!missing.isEmpty()) {
            log.warn("AI 分析服务配置不完整，报告生成将按 AI_UPSTREAM_FAILED 失败；缺少：{}", missing);
        }
    }

    /**
     * 当前缺失的配置项名称；只返回名称，不返回值。
     *
     * @return 缺项列表，按端点、凭据、模型名顺序
     */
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

    /** 三项配置是否齐全。 */
    public boolean configured() {
        return missingConfiguration().isEmpty();
    }

    /**
     * 发起一次首次生成的对话补全：要求完整三字段 JSON，不提供工具。
     *
     * @param systemPrompt 系统提示词，承载角色与输出合同
     * @param userPrompt   用户提示词，承载本次的输入上下文
     * @return 模型返回的内容文本
     * @throws BusinessException {@code AI_UPSTREAM_FAILED}，未配置、超时、报错或返回为空
     */
    public String complete(String systemPrompt, String userPrompt) {
        return send(systemPrompt, userPrompt, false);
    }

    /**
     * 发起一次已有报告的修订：只提供 {@code revise_report} 一个工具。
     *
     * <p>只做一次 HTTP 请求；响应必须恰好包含一个对该工具的调用，服务端
     * 不执行工具循环，也不接受多工具编排。
     *
     * @param systemPrompt 系统提示词，承载修订合同
     * @param userPrompt   用户提示词，承载既有报告与最新原文
     * @return 修订工具的参数 JSON
     * @throws BusinessException {@code AI_UPSTREAM_FAILED}，未配置、超时、报错或工具调用不合格
     */
    public String revise(String systemPrompt, String userPrompt) {
        return send(systemPrompt, userPrompt, true);
    }

    private String send(String systemPrompt, String userPrompt, boolean revision) {
        long started = System.nanoTime();
        if (!configured()) {
            trace(revision, started, -1, "FAILED", "NOT_CONFIGURED", null);
            throw ApiErrors.upstreamFailed("分析服务未配置，无法生成报告");
        }

        String body = MAPPER.writeValueAsString(buildRequestBody(systemPrompt, userPrompt, revision));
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
            trace(revision, started, -1, "FAILED", "INTERRUPTED", null);
            throw ApiErrors.upstreamFailed("分析服务调用被中断");
        } catch (Exception ex) {
            // 超时、连不上、DNS 失败都归到这里。文案不带内部细节，原因进日志。
            trace(revision, started, -1, "FAILED", "IO_ERROR", null);
            throw ApiErrors.upstreamFailed("分析服务暂时不可用");
        }

        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            trace(revision, started, response.statusCode(), "FAILED", "HTTP_ERROR", null);
            throw ApiErrors.upstreamFailed("分析服务返回异常");
        }
        try {
            String result = revision ? extractRevisionArguments(response.body()) : extractContent(response.body());
            trace(revision, started, response.statusCode(), "SUCCEEDED", "ACCEPTED", response.body());
            return result;
        } catch (BusinessException ex) {
            trace(revision, started, response.statusCode(), "FAILED", "INVALID_RESPONSE", response.body());
            throw ex;
        }
    }

    /** 元信息白名单；不将上游返回、字段名或异常字符串写入日志。 */
    private void trace(boolean revision, long started, int status, String outcome, String reason, String body) {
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
            } catch (RuntimeException ignored) { /* 无效响应没有可用的元信息 */ }
        }
        log.info("ai_model_result attempt={} mode={} model={} stage=model outcome={} reason={} durationMs={} httpStatus={} tool={} toolCalls={} promptTokens={} completionTokens={}",
                MDC.get("reportAttempt"), revision ? "revision" : "generate", model, outcome, reason,
                (System.nanoTime() - started) / 1_000_000, status,
                revision ? AiSchemas.REVISION_TOOL_NAME : "none", toolCalls, promptTokens, completionTokens);
    }

    private static long safeCount(JsonNode node) {
        return node.isIntegralNumber() && node.asLong(-1) >= 0 ? node.asLong(-1) : -1;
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

    /**
     * 取唯一修订工具的参数。
     *
     * <p>只接受恰好一个 {@code revise_report} 调用；多个调用、其它工具、
     * 空参数都按上游失败处理。本方法不执行工具、不发起第二轮。
     */
    public String extractRevisionArguments(String responseBody) {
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
        if (!AiSchemas.REVISION_TOOL_NAME.equals(function.path("name").asString(""))) {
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
            // 少数 OpenAI 兼容实现直接返回对象；统一转成 JSON 文本再交给合并校验。
            return MAPPER.writeValueAsString(arguments);
        }
        throw ApiErrors.upstreamFailed("修订工具的参数不是 JSON 对象");
    }

    public Map<String, Object> buildRequestBody(String systemPrompt, String userPrompt, boolean revision) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model);
        body.put("messages", List.of(
                Map.of("role", "system", "content", systemPrompt),
                Map.of("role", "user", "content", userPrompt)));
        body.put("max_tokens", maxTokens);
        body.put("stream", false);
        if (revision) {
            // 只开放一个工具，并要求模型必须调用它；工具循环与多工具编排由服务端拒绝。
            body.put("tools", List.of(Map.of(
                    "type", "function",
                    "function", Map.of(
                            "name", AiSchemas.REVISION_TOOL_NAME,
                            "description", AiSchemas.REVISION_TOOL_DESCRIPTION,
                            "parameters", MAPPER.readTree(AiSchemas.REVISION_TOOL_SCHEMA)))));
            body.put("tool_choice", Map.of(
                    "type", "function",
                    "function", Map.of("name", AiSchemas.REVISION_TOOL_NAME)));
            return body;
        }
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

}
