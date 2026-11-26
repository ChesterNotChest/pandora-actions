package com.pandora.server.tests.AIReportTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.AIReportModule.AiConfigurationHealthIndicator;
import com.pandora.server.services.AIReportModule.ExternalModelClient;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.health.contributor.Health;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * AI 配置健康检查只暴露缺项名称，不暴露配置值。
 */
class AiConfigurationHealthIndicatorTest {

    @Test
    @DisplayName("缺配置：DEGRADED，列出缺项，不输出配置值")
    void missingConfigurationIsDegraded() {
        ExternalModelClient client = new ExternalModelClient("", "", "", 1024, "json_object", 1, 1);

        Health health = new AiConfigurationHealthIndicator(client).health();

        assertEquals("DEGRADED", health.getStatus().getCode());
        assertEquals(false, health.getDetails().get("configured"));
        assertEquals(List.of("AI_BASE_URL", "AI_API_KEY", "AI_MODEL"),
                health.getDetails().get("missing"));
    }

    @Test
    @DisplayName("配置完整：UP")
    void completeConfigurationIsUp() {
        ExternalModelClient client = new ExternalModelClient(
                "https://example.test/v1", "test-key", "test-model", 1024, "json_object", 1, 1);

        Health health = new AiConfigurationHealthIndicator(client).health();

        assertEquals("UP", health.getStatus().getCode());
        assertEquals(true, health.getDetails().get("configured"));
        assertEquals(List.of(), health.getDetails().get("missing"));
    }
}
