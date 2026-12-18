package com.pandora.server.services.NotificationModule;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 推送端口装配：`pandora.push.emas.enabled` 是唯一的启用/回滚开关。
 *
 * <ul>
 *   <li>`false`（缺省，含 prod 首次部署）：装配 {@link NoopNotificationPushAdapter}，
 *       不获取任何凭证、不发请求；</li>
 *   <li>`true`：校验确定性静态配置（AppKey/角色名/Endpoint/地域）后装配 EMAS 适配器，
 *       缺少静态配置直接启动失败；ECS 元数据/角色不可用属于运行时事实，
 *       只在推送时失败并按 best-effort 记录，不阻止启动。</li>
 * </ul>
 */
@Configuration
@EnableConfigurationProperties(EmasPushProperties.class)
public class EmasPushConfiguration {

    @Bean
    @ConditionalOnProperty(prefix = "pandora.push.emas", name = "enabled", havingValue = "true")
    public NotificationPushPort emasNotificationPushPort(EmasPushProperties properties) {
        return EmasNotificationPushAdapter.create(properties);
    }

    @Bean
    @ConditionalOnProperty(prefix = "pandora.push.emas", name = "enabled",
            havingValue = "false", matchIfMissing = true)
    public NotificationPushPort noopNotificationPushPort() {
        return new NoopNotificationPushAdapter();
    }
}
