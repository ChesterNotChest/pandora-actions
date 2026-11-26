package com.pandora.server.services.AIReportModule;

import com.pandora.server.services.*;

import org.springframework.boot.health.contributor.Health;
import org.springframework.boot.health.contributor.HealthIndicator;
import org.springframework.stereotype.Component;

import java.util.List;

/**
 * 把外部模型配置是否完整暴露到健康检查。
 *
 * <p>缺配置不是进程不健康：服务仍可启动并提供非 AI 能力，报告生成会按
 * {@code AI_UPSTREAM_FAILED} 如实失败。这里只报告缺项名称，不输出端点、
 * 凭据或模型值，避免把部署配置写进健康响应。
 */
@Component
public class AiConfigurationHealthIndicator implements HealthIndicator {

    private final ExternalModelClient modelClient;

    public AiConfigurationHealthIndicator(ExternalModelClient modelClient) {
        this.modelClient = modelClient;
    }

    @Override
    public Health health() {
        List<String> missing = modelClient.missingConfiguration();
        Health.Builder builder = missing.isEmpty()
                ? Health.up()
                : Health.status("DEGRADED");
        return builder
                .withDetail("configured", missing.isEmpty())
                .withDetail("missing", missing)
                .build();
    }
}
