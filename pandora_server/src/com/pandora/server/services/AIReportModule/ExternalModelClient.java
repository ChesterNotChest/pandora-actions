package com.pandora.server.services.AIReportModule;

import com.pandora.server.services.shared.ai.OpenAiCompatibleModelClient;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Map;

/**
 * 报告生成/修订的外部模型入口。
 *
 * <p>保留原有公开方法、报告 schema、单工具修订策略、错误码与日志字段；
 * 底层 HTTP 技术能力委托给 {@link OpenAiCompatibleModelClient}。
 */
@Component
public class ExternalModelClient {

    private static final Logger log = LoggerFactory.getLogger(ExternalModelClient.class);

    private final OpenAiCompatibleModelClient shared;

    public ExternalModelClient(
            @Value("${pandora.ai.base-url:}") String baseUrl,
            @Value("${pandora.ai.api-key:}") String apiKey,
            @Value("${pandora.ai.model:}") String model,
            @Value("${pandora.ai.max-tokens:8192}") int maxTokens,
            @Value("${pandora.ai.response-format:json_object}") String responseFormat,
            @Value("${pandora.ai.connect-timeout-seconds:15}") long connectTimeoutSeconds,
            @Value("${pandora.ai.read-timeout-seconds:180}") long readTimeoutSeconds) {
        this.shared = new OpenAiCompatibleModelClient(baseUrl, apiKey, model, maxTokens,
                responseFormat, connectTimeoutSeconds, readTimeoutSeconds, log);
    }

    @PostConstruct
    void warnIfIncomplete() {
        shared.warnIfIncomplete();
    }

    public List<String> missingConfiguration() {
        return shared.missingConfiguration();
    }

    public boolean configured() {
        return shared.configured();
    }

    public String complete(String systemPrompt, String userPrompt) {
        return shared.completeJson(systemPrompt, userPrompt, "pandora_ai_report",
                AiSchemas.JSON_SCHEMA, shared.requestTimeout());
    }

    public String revise(String systemPrompt, String userPrompt) {
        return shared.completeSingleTool(systemPrompt, userPrompt,
                AiSchemas.REVISION_TOOL_NAME, AiSchemas.REVISION_TOOL_DESCRIPTION,
                AiSchemas.REVISION_TOOL_SCHEMA, shared.requestTimeout());
    }

    public String extractRevisionArguments(String responseBody) {
        return shared.extractToolArguments(responseBody, AiSchemas.REVISION_TOOL_NAME);
    }

    public Map<String, Object> buildRequestBody(String systemPrompt, String userPrompt,
                                                boolean revision) {
        if (revision) {
            return shared.buildSingleToolRequestBody(systemPrompt, userPrompt,
                    AiSchemas.REVISION_TOOL_NAME, AiSchemas.REVISION_TOOL_DESCRIPTION,
                    AiSchemas.REVISION_TOOL_SCHEMA);
        }
        return shared.buildJsonRequestBody(systemPrompt, userPrompt, "pandora_ai_report",
                AiSchemas.JSON_SCHEMA);
    }
}
