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
import org.springframework.core.env.PropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.io.FileSystemResource;

import java.lang.reflect.Field;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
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
        assertEquals("${EMAS_PUSH_TEST_MESSAGE:false}",
                yamlProperty("src/resources/application.yml", "pandora.push.emas.test-message"));
        assertEquals("${EMAS_PUSH_TEST_MESSAGE:true}",
                yamlProperty("src/resources/application-dev.yml", "pandora.push.emas.test-message"));
        assertEquals("${EMAS_PUSH_APPROVAL_TEMPLATE_ID:}",
                yamlProperty("src/resources/application.yml", "pandora.push.emas.approval-template-id"));
        assertEquals("${EMAS_PUSH_NOTICE_TEMPLATE_ID:}",
                yamlProperty("src/resources/application.yml", "pandora.push.emas.notice-template-id"));
        assertEquals("${EMAS_PUSH_APPROVAL_TEMPLATE_ID:t1-358rjt-acc}",
                yamlProperty("src/resources/application-dev.yml", "pandora.push.emas.approval-template-id"));
        assertEquals("${EMAS_PUSH_NOTICE_TEMPLATE_ID:t1-358rjt-acd}",
                yamlProperty("src/resources/application-dev.yml", "pandora.push.emas.notice-template-id"));
        assertTrue(shared.contains("role-name: ${EMAS_PUSH_ROLE_NAME:PandoraEcs}"));
        assertTrue(shared.contains("endpoint: ${EMAS_PUSH_ENDPOINT:cloudpush.aliyuncs.com}"));
        assertTrue(shared.contains("region-id: ${EMAS_PUSH_REGION_ID:cn-hangzhou}"));
        assertTrue(shared.contains("request-timeout-ms: ${EMAS_PUSH_REQUEST_TIMEOUT_MS:5000}"));
        assertTrue(prod.contains("role-name: ${EMAS_PUSH_ROLE_NAME:PandoraEcs}"));
        assertTrue(prod.contains("request-timeout-ms: ${EMAS_PUSH_REQUEST_TIMEOUT_MS:5000}"));
        assertEquals(Boolean.FALSE,
                yamlProperty("src/resources/application-prod.yml", "pandora.push.emas.test-message"),
                "生产配置必须以字面量强制关闭测试消息");

        EmasPushProperties defaults = new EmasPushProperties();
        assertFalse(defaults.isTestMessage());
        assertEquals("", defaults.getApprovalTemplateId());
        assertEquals("", defaults.getNoticeTemplateId());
        assertEquals("PandoraEcs", defaults.getRoleName());
        assertEquals("cloudpush.aliyuncs.com", defaults.getEndpoint());
        assertEquals("cn-hangzhou", defaults.getRegionId());
        assertEquals(5000, defaults.getRequestTimeoutMs());

        assertEquals(Boolean.FALSE,
                yamlProperty("src/resources/application-test.yml", "pandora.push.emas.enabled"),
                "测试配置不得启用 EMAS");
    }

    @Test
    @DisplayName("有效配置解析：prod 覆盖环境变量，dev 默认 true 且允许 env 切 false")
    void effectiveConfigResolutionRespectsProfileAndEnvironment() throws Exception {
        assertTrue(effectiveTestMessage("dev", Map.of()),
                "dev 默认应为测试消息");
        assertFalse(effectiveTestMessage("dev", Map.of("EMAS_PUSH_TEST_MESSAGE", "false")),
                "dev 环境变量应可切为 false");
        assertFalse(effectiveTestMessage("prod", Map.of("EMAS_PUSH_TEST_MESSAGE", "true")),
                "prod 字面量 false 必须覆盖 EMAS_PUSH_TEST_MESSAGE=true");
        assertFalse(effectiveTestMessage("prod", Map.of()),
                "prod 默认必须为 false");
        assertFalse(effectiveTestMessage("test", Map.of()),
                "非 dev 配置默认必须为 false");
    }

    @Test
    @DisplayName("有效配置解析：dev 默认实训模板 ID，基础/生产默认空且可覆盖")
    void effectiveTemplateConfigResolutionRespectsProfileAndEnvironment() throws Exception {
        assertEquals("t1-358rjt-acc",
                effectiveProperty("dev", Map.of(), "pandora.push.emas.approval-template-id"));
        assertEquals("t1-358rjt-acd",
                effectiveProperty("dev", Map.of(), "pandora.push.emas.notice-template-id"));
        assertEquals("custom-acc",
                effectiveProperty("dev", Map.of("EMAS_PUSH_APPROVAL_TEMPLATE_ID", "custom-acc"),
                        "pandora.push.emas.approval-template-id"));
        assertEquals("custom-acd",
                effectiveProperty("dev", Map.of("EMAS_PUSH_NOTICE_TEMPLATE_ID", "custom-acd"),
                        "pandora.push.emas.notice-template-id"));
        assertEquals("", effectiveProperty("prod", Map.of(), "pandora.push.emas.approval-template-id"));
        assertEquals("", effectiveProperty("prod", Map.of(), "pandora.push.emas.notice-template-id"));
    }

    @Test
    @DisplayName("Spring 配置绑定装配 test-message=true/false")
    void springBindingAssemblesTrueAndFalseTestMessage() throws Exception {
        Map<String, Object> base = Map.of(
                "pandora.push.emas.enabled", "true",
                "pandora.push.emas.app-key", "123456",
                "pandora.push.emas.endpoint", "cloudpush.aliyuncs.com",
                "pandora.push.emas.region-id", "cn-hangzhou",
                "pandora.push.emas.approval-template-id", "t1-358rjt-acc",
                "pandora.push.emas.notice-template-id", "t1-358rjt-acd");
        for (boolean expected : new boolean[] {true, false}) {
            Map<String, Object> properties = new HashMap<>(base);
            properties.put("pandora.push.emas.test-message", Boolean.toString(expected));
            try (AnnotationConfigApplicationContext context = context(properties)) {
                EmasPushProperties bound = context.getBean(EmasPushProperties.class);
                assertEquals(expected, bound.isTestMessage());
                assertEquals("t1-358rjt-acc", bound.getApprovalTemplateId());
                assertEquals("t1-358rjt-acd", bound.getNoticeTemplateId());

                NotificationPushPort port = context.getBean(NotificationPushPort.class);
                assertEquals("com.pandora.server.services.NotificationModule.EmasNotificationPushAdapter",
                        port.getClass().getName());
                assertEquals(expected, field(port, "testMessage"));
                assertEquals("t1-358rjt-acc", field(port, "approvalTemplateId"));
                assertEquals("t1-358rjt-acd", field(port, "noticeTemplateId"));
            }
        }
    }

    private Object field(Object target, String name) throws Exception {
        Field field = target.getClass().getDeclaredField(name);
        field.setAccessible(true);
        return field.get(target);
    }

    private boolean effectiveTestMessage(String profile, Map<String, Object> environmentValues) throws Exception {
        return Boolean.TRUE.equals(effectiveEnvironment(profile, environmentValues)
                .getProperty("pandora.push.emas.test-message", Boolean.class));
    }

    private String effectiveProperty(String profile, Map<String, Object> environmentValues, String key)
            throws Exception {
        return effectiveEnvironment(profile, environmentValues).getProperty(key);
    }

    private StandardEnvironment effectiveEnvironment(String profile, Map<String, Object> environmentValues)
            throws Exception {
        StandardEnvironment environment = new StandardEnvironment();
        environment.getPropertySources().remove(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME);
        environment.getPropertySources().remove(StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME);
        environment.setActiveProfiles(profile);

        YamlPropertySourceLoader loader = new YamlPropertySourceLoader();
        addLast(environment, loader.load("common",
                new FileSystemResource(Path.of("src/resources/application.yml"))));
        addFirst(environment, loader.load("profile",
                new FileSystemResource(Path.of("src/resources/application-" + profile + ".yml"))));
        if (!environmentValues.isEmpty()) {
            environment.getPropertySources().addFirst(new MapPropertySource("test-env", environmentValues));
        }
        return environment;
    }

    private static void addLast(StandardEnvironment environment, List<PropertySource<?>> sources) {
        sources.forEach(environment.getPropertySources()::addLast);
    }

    private static void addFirst(StandardEnvironment environment, List<PropertySource<?>> sources) {
        sources.forEach(environment.getPropertySources()::addFirst);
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
