package com.pandora.server.tests.NotificationTest;

import com.pandora.server.services.NotificationModule.EmasPushConfiguration;
import com.pandora.server.services.NotificationModule.EmasPushProperties;
import com.pandora.server.services.NotificationModule.NotificationPushMessage;
import com.pandora.server.services.NotificationModule.NotificationPushPort;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.io.FileSystemResource;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * `pandora.push.emas.enabled` 的装配合同：
 * false 装配 Noop 且不推送；缺少确定性静态配置时启动失败；
 * ECS 角色不可用属运行时事实，不阻止启动；生产与公共配置共用同一开关。
 */
public class EmasPushConfigurationTest {

    private AnnotationConfigApplicationContext context(Map<String, Object> properties) {
        AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext();
        context.getEnvironment().getPropertySources()
                .addFirst(new MapPropertySource("test", properties));
        context.register(EmasPushConfiguration.class);
        context.refresh();
        return context;
    }

    @Test
    @DisplayName("enabledFalseAssemblesNoopAndDoesNotPush")
    void enabledFalseAssemblesNoopAndDoesNotPush() {
        try (AnnotationConfigApplicationContext context =
                     context(Map.of("pandora.push.emas.enabled", "false"))) {
            NotificationPushPort port = context.getBean(NotificationPushPort.class);
            assertEquals("com.pandora.server.services.NotificationModule.NoopNotificationPushAdapter",
                    port.getClass().getName());
            // Noop 端口接受调用但不发起任何请求、不获取凭证。
            port.push(NotificationPushMessage.of(101L, 7L, "标题", "正文"));
        }
    }

    @Test
    @DisplayName("prodDisabledAssemblesNoop")
    void prodDisabledAssemblesNoop() {
        // 缺省（不配置该键）等价于 false：首次部署保持 Noop。
        try (AnnotationConfigApplicationContext context = context(Map.of())) {
            NotificationPushPort port = context.getBean(NotificationPushPort.class);
            assertEquals("com.pandora.server.services.NotificationModule.NoopNotificationPushAdapter",
                    port.getClass().getName());
        }
    }

    @Test
    @DisplayName("enabledTrueStaticConfigMissingFailsStartup")
    void enabledTrueStaticConfigMissingFailsStartup() {
        Exception failure = assertThrows(Exception.class, () -> context(Map.of(
                "pandora.push.emas.enabled", "true",
                "pandora.push.emas.app-key", "",
                "pandora.push.emas.role-name", "",
                "pandora.push.emas.endpoint", "",
                "pandora.push.emas.region-id", "")));

        Throwable cause = failure;
        StringBuilder message = new StringBuilder();
        while (cause != null) {
            message.append(cause.getMessage()).append('\n');
            cause = cause.getCause();
        }
        assertTrue(message.toString().contains("pandora.push.emas.app-key"),
                "缺少确定性静态配置必须启动失败: " + message);
    }

    @Test
    @DisplayName("enabledTrueRoleUnavailableDoesNotFailStartupAndPushBestEffort")
    void enabledTrueRoleUnavailableDoesNotFailStartupAndPushBestEffort() {
        // 角色/元数据不可用是运行时事实：客户端装配不访问网络，因此启动成功。
        try (AnnotationConfigApplicationContext context = context(Map.of(
                "pandora.push.emas.enabled", "true",
                "pandora.push.emas.app-key", "123456",
                "pandora.push.emas.endpoint", "cloudpush.aliyuncs.com",
                "pandora.push.emas.region-id", "cn-hangzhou"))) {
            NotificationPushPort port = context.getBean(NotificationPushPort.class);
            assertEquals("com.pandora.server.services.NotificationModule.EmasNotificationPushAdapter",
                    port.getClass().getName());
            // 未显式配置 role-name 时使用 design 的 PandoraEcs 默认值。
            // 不在这里真实调用 provider：那会访问 ECS 元数据/公网。
            // 运行时失败路径由 NotificationPushTest 的端口异常与重试用例覆盖。
        }
    }

    @Test
    @DisplayName("prodUsesSameEmasPushEnabledPlaceholder")
    void prodUsesSameEmasPushEnabledPlaceholder() throws Exception {
        String prod = Files.readString(Path.of("src/resources/application-prod.yml"));
        assertEquals("${EMAS_PUSH_ENABLED:false}",
                yamlProperty("src/resources/application-prod.yml", "pandora.push.emas.enabled"));

        String shared = Files.readString(Path.of("src/resources/application.yml"));
        assertEquals("${EMAS_PUSH_ENABLED:false}",
                yamlProperty("src/resources/application.yml", "pandora.push.emas.enabled"));
        assertTrue(shared.contains("role-name: ${EMAS_PUSH_ROLE_NAME:PandoraEcs}"));
        assertTrue(shared.contains("endpoint: ${EMAS_PUSH_ENDPOINT:cloudpush.aliyuncs.com}"));
        assertTrue(shared.contains("region-id: ${EMAS_PUSH_REGION_ID:cn-hangzhou}"));
        assertTrue(shared.contains("request-timeout-ms: ${EMAS_PUSH_REQUEST_TIMEOUT_MS:5000}"));
        assertTrue(prod.contains("role-name: ${EMAS_PUSH_ROLE_NAME:PandoraEcs}"));
        assertTrue(prod.contains("request-timeout-ms: ${EMAS_PUSH_REQUEST_TIMEOUT_MS:5000}"));

        EmasPushProperties defaults = new EmasPushProperties();
        assertEquals("PandoraEcs", defaults.getRoleName());
        assertEquals("cloudpush.aliyuncs.com", defaults.getEndpoint());
        assertEquals("cn-hangzhou", defaults.getRegionId());
        assertEquals(5000, defaults.getRequestTimeoutMs());

        assertEquals(Boolean.FALSE,
                yamlProperty("src/resources/application-test.yml", "pandora.push.emas.enabled"),
                "测试配置不得启用 EMAS");
    }

    private Object yamlProperty(String path, String key) throws Exception {
        return new YamlPropertySourceLoader()
                .load("contract", new FileSystemResource(Path.of(path)))
                .get(0).getProperty(key);
    }

    @Test
    @DisplayName("静态配置只接受ECS角色模式")
    void 静态配置只接受ECS角色模式() {
        EmasPushProperties properties = new EmasPushProperties();
        properties.setAppKey("123456");
        properties.setRoleName("PandoraEcs");
        properties.setEndpoint("cloudpush.aliyuncs.com");
        properties.setRegionId("cn-hangzhou");
        properties.setCredentialMode("access_key");
        assertThrows(IllegalStateException.class, properties::requireStatic);

        properties.setCredentialMode("ecs_ram_role");
        assertEquals(123456L, properties.appKeyValue());
    }
}
