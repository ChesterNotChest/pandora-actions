package com.pandora.server.services;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ObjectNode;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;

/**
 * 外部大模型服务的客户端。
 *
 * <p>协议是 OpenAI 兼容的 {@code /chat/completions}，本项目的部署目标用的是
 * 阿里云 MaaS 的专属端点。
 *
 * <p>三条实现上的注意，前两条是实测得到的、不是推测：
 * <ol>
 *   <li><b>推理模型会把思维链计入 {@code max_tokens}。</b>给小了会拿到空的
 *       {@code content} 加 {@code finish_reason=length} —— 实测上限 20 时全部被
 *       推理吃掉。故缺省取 8000，且返回空内容时明确报错，而不是把它当成空结果</li>
 *   <li><b>返回体里有两个字段</b>：{@code reasoning_content}（思维链）与
 *       {@code content}（正式回答）。<b>只取后者</b> —— 思维链不是规格要的输出，
 *       把它当结果会让下游拿到一段自我独白</li>
 *   <li>用 {@code response_format=json_object} 约束模型直接给出 JSON</li>
 * </ol>
 *
 * <p><b>本类不做任何降级。</b>未配置、网络失败、非 2xx、内容为空，一律抛
 * {@link ApiException#upstreamFailed} 向上冒泡 —— 规格对这一块的要求是
 * 「宁可失败，也不要一个看起来能用、实际不是模型产出的结果」。
 *
 * <p><b>本类不认识「固定键集合」</b>，那是 {@link AiInsightService} 的事。
 * 这里只负责把消息发出去、把内容取回来。故「带反馈重试」的语义也不在本类 ——
 * 本类只提供「发若干轮消息」这个能力，什么时候该重问由调用方决定。
 * {@code 单次返回}（一次请求得到一个完整 JSON）说的是<b>一轮的形状</b>，
 * 与本类比并不冲突：每一轮都是完整的 JSON，不存在多轮拼装出同一个结果。
 *
 * <p>用 JDK 自带的 {@link HttpClient} 而不是引入 WebClient：只需要发一个 POST
 * 并读两个字段，多引一个响应式栈不成比例。JSON 的编解码用 Boot 4 自带的
 * Jackson 3（{@code tools.jackson}）—— 手工切字符串会在模型输出里出现引号或
 * 转义时出错，而那是常态不是例外。
 */
@Component
public class AiClient {

    private static final Logger log = LoggerFactory.getLogger(AiClient.class);

    private final String baseUrl;
    private final String apiKey;
    private final String model;
    private final int maxTokens;
    private final Duration readTimeout;
    private final HttpClient http;
    private final ObjectMapper objectMapper;

    public AiClient(@Value("${pandora.ai.base-url:}") String baseUrl,
                    @Value("${pandora.ai.api-key:}") String apiKey,
                    @Value("${pandora.ai.model:}") String model,
                    @Value("${pandora.ai.max-tokens:8000}") int maxTokens,
                    @Value("${pandora.ai.connect-timeout-seconds:15}") long connectTimeoutSeconds,
                    @Value("${pandora.ai.read-timeout-seconds:180}") long readTimeoutSeconds,
                    ObjectMapper objectMapper) {
        this.baseUrl = baseUrl;
        this.apiKey = apiKey;
        this.model = model;
        this.maxTokens = maxTokens;
        this.readTimeout = Duration.ofSeconds(readTimeoutSeconds);
        this.objectMapper = objectMapper;
        this.http = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(connectTimeoutSeconds))
                .build();
    }

    /** 服务是否已配置。未配置时调用方直接失败，不绕过去。 */
    public boolean configured() {
        return baseUrl != null && !baseUrl.isBlank()
                && apiKey != null && !apiKey.isBlank()
                && model != null && !model.isBlank();
    }

    /** 一轮消息。{@code role} 取 {@code system} / {@code user} / {@code assistant}。 */
    public record Turn(String role, String content) {

        public static Turn user(String content) {
            return new Turn("user", content);
        }

        public static Turn assistant(String content) {
            return new Turn("assistant", content);
        }
    }

    /**
     * 发一次请求，拿到一个完整的 JSON 对象。只有一轮用户消息。
     *
     * @param systemPrompt 系统提示词，其中逐字给出本次允许的键集合
     * @param userPrompt   用户提示词，携带全部上下文
     * @return 模型返回的 JSON，已解析
     */
    public JsonNode completeJson(String systemPrompt, String userPrompt) {
        return completeJson(systemPrompt, List.of(Turn.user(userPrompt)));
    }

    /**
     * 发一次请求，拿到一个完整的 JSON 对象。用户消息可以是多轮。
     *
     * <p><b>仍然是一次请求、一个完整 JSON。</b>多轮指的是消息数组里有几条，
     * 不是「多次请求拼装同一个结果」—— 后者是规格明确禁止的那种形态。
     * 本项目只在一种情况下给出多条用户消息：上一轮返回未通过校验，把失败
     * 原因作为追加消息再问一次（见 {@code AiInsightService#completeValidated}）。
     *
     * @param systemPrompt 系统提示词，其中逐字给出本次允许的键集合
     * @param turns        按时间顺序排列的消息，最后一条应当是 {@code user}
     * @return 模型返回的 JSON，已解析
     */
    public JsonNode completeJson(String systemPrompt, List<Turn> turns) {
        if (!configured()) {
            throw ApiException.upstreamFailed(
                    "外部大模型服务未配置（AI_BASE_URL / AI_API_KEY / AI_MODEL），无法开展分析");
        }
        String raw = post(buildRequestBody(systemPrompt, turns));
        try {
            return objectMapper.readTree(raw);
        } catch (RuntimeException e) {
            log.error("模型返回的内容不是合法 JSON: {}", abbreviate(raw));
            throw ApiException.upstreamFailed("模型返回的内容不是合法 JSON");
        }
    }

    private String buildRequestBody(String systemPrompt, List<Turn> turns) {
        ObjectNode root = objectMapper.createObjectNode();
        root.put("model", model);
        root.put("max_tokens", maxTokens);
        root.putObject("response_format").put("type", "json_object");

        var messages = root.putArray("messages");
        messages.addObject().put("role", "system").put("content", systemPrompt);
        for (Turn turn : turns) {
            messages.addObject().put("role", turn.role()).put("content", turn.content());
        }
        return objectMapper.writeValueAsString(root);
    }

    private String post(String body) {
        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(trimTrailingSlash(baseUrl) + "/chat/completions"))
                .timeout(readTimeout)
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + apiKey)
                .POST(HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8))
                .build();

        HttpResponse<String> response;
        try {
            response = http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        } catch (IOException e) {
            throw ApiException.upstreamFailed("外部大模型服务不可达: " + e.getMessage());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw ApiException.upstreamFailed("调用外部大模型服务被中断");
        }

        if (response.statusCode() / 100 != 2) {
            log.error("模型服务返回 {}: {}", response.statusCode(), abbreviate(response.body()));
            throw ApiException.upstreamFailed(
                    "外部大模型服务返回 " + response.statusCode() + "，分析未完成");
        }
        return extractContent(response.body());
    }

    /**
     * 取 {@code choices[0].message.content}。
     *
     * <p><b>刻意不取 {@code reasoning_content}</b> —— 那是思维链，不是正式回答。
     * 实测该字段总是存在且远长于正式回答，取错会让下游拿到一段自我独白。
     */
    private String extractContent(String responseBody) {
        JsonNode root;
        try {
            root = objectMapper.readTree(responseBody);
        } catch (RuntimeException e) {
            throw ApiException.upstreamFailed("无法解析模型服务的响应体");
        }

        JsonNode contentNode = root.path("choices").path(0).path("message").path("content");
        String content = contentNode.isMissingNode() || contentNode.isNull()
                ? "" : contentNode.asString().trim();

        if (content.isEmpty()) {
            String finishReason = root.path("choices").path(0).path("finish_reason").asString("");
            throw ApiException.upstreamFailed(
                    "模型返回了空内容（finish_reason=" + finishReason + "）。"
                            + "推理模型会把思维链计入 max_tokens，当前上限为 " + maxTokens
                            + "，可能被推理耗尽。");
        }
        return content;
    }

    private static String trimTrailingSlash(String url) {
        return url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
    }

    private static String abbreviate(String text) {
        if (text == null) {
            return "";
        }
        return text.length() <= 500 ? text : text.substring(0, 500) + "...";
    }
}
