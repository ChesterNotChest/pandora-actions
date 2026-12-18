package com.pandora.server.tests.shared.oss;

import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.aliyun.credentials.exception.CredentialException;
import com.aliyun.credentials.models.CredentialModel;
import com.aliyun.credentials.provider.AlibabaCloudCredentialsProvider;
import com.aliyun.oss.ClientException;
import com.aliyun.oss.OSS;
import com.aliyun.oss.model.OSSObject;
import com.aliyun.oss.model.ObjectMetadata;
import com.aliyun.oss.model.PutObjectRequest;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorage.OssStorageException;
import com.pandora.server.services.shared.oss.OssStorage.OssStorageException.Reason;
import com.pandora.server.services.shared.oss.OssStorage.StoredObject;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.context.ConfigurationPropertiesAutoConfiguration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.boot.test.context.TestConfiguration;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.net.SocketTimeoutException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.stream.Collectors;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 公共 OSS 配置、凭证刷新和部署预检测试。
 *
 * <p>配置通过真实 Spring Boot binder 装配；凭证与协议通过真实 OSS SDK
 * 请求本地 HTTP 服务验证。真实云端角色往返只在环境显式开启的
 */
public class OssStorageConfigurationTest {

    private final ApplicationContextRunner contextRunner = new ApplicationContextRunner()
            .withConfiguration(AutoConfigurations.of(ConfigurationPropertiesAutoConfiguration.class))
            .withUserConfiguration(PropertiesConfiguration.class);

    @Test
    @DisplayName("dev/prod 都装配共享 OSS 客户端；必填外置配置缺失时启动失败")
    void productionConfigurationRegistersClientAndFailsWithoutRequiredSettings() {
        for (String profile : new String[]{"dev", "prod"}) {
            ApplicationContextRunner runner = new ApplicationContextRunner()
                    .withConfiguration(AutoConfigurations.of(
                            ConfigurationPropertiesAutoConfiguration.class))
                    .withUserConfiguration(
                            com.pandora.server.services.shared.oss.OssStorageConfiguration.class)
                    .withPropertyValues("spring.profiles.active=" + profile);
            runner.withPropertyValues(valid("alpha", "dev", "cn-hangzhou",
                            "https://oss-cn-hangzhou.aliyuncs.com", true))
                    .run(context -> {
                        assertThat(context).hasNotFailed();
                        assertThat(context).hasSingleBean(OssStorage.class);
                        assertThat(context).hasSingleBean(OssStorageProperties.class);
                    });
            runner.run(context -> assertThat(context).hasFailed());
        }

        new ApplicationContextRunner()
                .withConfiguration(AutoConfigurations.of(
                        ConfigurationPropertiesAutoConfiguration.class))
                .withUserConfiguration(
                        com.pandora.server.services.shared.oss.OssStorageConfiguration.class)
                .withPropertyValues("spring.profiles.active=test")
                .withPropertyValues(valid("alpha", "dev", "cn-hangzhou",
                        "https://oss-cn-hangzhou.aliyuncs.com", true))
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    assertThat(context).doesNotHaveBean(OssStorage.class);
                });
    }

    @Test
    @DisplayName("两组外部目标分别绑定；缺失/非法 Endpoint、模式和时间预算初始化失败")
    void bindsExternalTargetsAndRejectsInvalidConfiguration() {
        contextRunner.withPropertyValues(valid("alpha", "dev", "cn-hangzhou",
                        "https://oss-cn-hangzhou.aliyuncs.com", true))
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    OssStorageProperties properties = context.getBean(OssStorageProperties.class);
                    assertEquals("alpha", properties.getBucket());
                    assertEquals("dev", properties.getKeyPrefix());
                    assertEquals("cn-hangzhou", properties.getRegion());
                    assertEquals("https://oss-cn-hangzhou.aliyuncs.com",
                            properties.resolveEndpoint());
                    assertTrue(properties.isUseInternalEndpoint());
                    assertTrue(properties.isEcsRamRole());
                });

        contextRunner.withPropertyValues(valid("beta", "master/team", "ap-southeast-1",
                        "https://oss-ap-southeast-1.aliyuncs.com:443", false))
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    OssStorageProperties properties = context.getBean(OssStorageProperties.class);
                    assertEquals("beta", properties.getBucket());
                    assertEquals("master/team", properties.getKeyPrefix());
                    assertEquals("https://oss-ap-southeast-1.aliyuncs.com:443",
                            properties.resolveEndpoint());
                });

        contextRunner.withPropertyValues(merge(valid("alpha", "dev", "cn-hangzhou",
                        "https://oss-cn-hangzhou.aliyuncs.com", true),
                        "pandora.oss.endpoint="))
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    assertEquals("https://oss-cn-hangzhou-internal.aliyuncs.com",
                            context.getBean(OssStorageProperties.class).resolveEndpoint());
                });
        contextRunner.withPropertyValues(merge(valid("alpha", "dev", "cn-hangzhou",
                        "https://oss-cn-hangzhou.aliyuncs.com", false),
                        "pandora.oss.endpoint="))
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    assertEquals("https://oss-cn-hangzhou.aliyuncs.com",
                            context.getBean(OssStorageProperties.class).resolveEndpoint());
                });

        assertInvalid("pandora.oss.bucket=");
        assertInvalid("pandora.oss.region=");
        assertInvalid("pandora.oss.key-prefix=");
        assertInvalid("pandora.oss.key-prefix=dev/../team");
        assertInvalid("pandora.oss.key-prefix=dev/团队");
        assertInvalid("pandora.oss.key-prefix=" + "a".repeat(129));
        assertInvalid("pandora.oss.endpoint=http://oss-cn-hangzhou.aliyuncs.com");
        assertInvalid("pandora.oss.endpoint=https://user:pass@oss-cn-hangzhou.aliyuncs.com");
        assertInvalid("pandora.oss.endpoint=https://oss-cn-hangzhou.aliyuncs.com/?x=1");
        assertInvalid("pandora.oss.endpoint=https://oss-cn-hangzhou.aliyuncs.com/#frag");
        assertInvalid("pandora.oss.endpoint=https://oss-cn-hangzhou.aliyuncs.com/bucket");
        assertInvalid("pandora.oss.credentials-mode=auto");
        assertInvalid("pandora.oss.credentials-mode=sts");
        assertInvalid("pandora.oss.credentials-mode=sts",
                "pandora.oss.access-key-id=test-ak",
                "pandora.oss.access-key-secret=test-secret");
        assertInvalid("pandora.oss.access-key-id=test-ak",
                "pandora.oss.access-key-secret=test-secret",
                "pandora.oss.security-token=test-token");
        assertInvalid("pandora.oss.request-timeout-ms=40000");
        assertInvalid("pandora.oss.max-attempts=0");
    }

    @Test
    @DisplayName("角色凭证轮换生效；来源失败终止且日志不含凭证或签名")
    void refreshesCredentialsWithoutFallbackOrSecretLogs() throws Exception {
        try (LocalOssServer server = new LocalOssServer("test-bucket")) {
            OssStorageProperties properties = properties();
            RotatingCredentialsProvider provider = new RotatingCredentialsProvider();
            provider.next = credential("ak-A", "secret-A", "token-A");
            Logger logger = (Logger) LoggerFactory.getLogger(OssStorage.class);
            ListAppender<ILoggingEvent> appender = new ListAppender<>();
            appender.start();
            logger.addAppender(appender);
            try (OssStorage storage = new OssStorage(properties, server.endpoint(), provider)) {
                storage.put("dev/credentials/a.bin", new byte[]{1}, 1, "text/plain");
                provider.next = credential("ak-B", "secret-B", "token-B");
                storage.put("dev/credentials/b.bin", new byte[]{2}, 1, "text/plain");

                LocalOssServer.Request first = request(server, "dev/credentials/a.bin");
                LocalOssServer.Request second = request(server, "dev/credentials/b.bin");
                assertEquals("token-A", first.header("x-oss-security-token"));
                assertEquals("token-B", second.header("x-oss-security-token"));
                assertTrue(first.header("authorization").startsWith("OSS4-HMAC-SHA256"),
                        "必须使用 V4 签名");
                assertTrue(second.header("authorization").startsWith("OSS4-HMAC-SHA256"));

                provider.next = credential("ak-C", "secret-C", null);
                int beforeMissingToken = server.requestCount();
                OssStorageException missingToken = assertThrows(OssStorageException.class,
                        () -> storage.put("dev/credentials/missing-token.bin",
                                new byte[]{3}, 1, "text/plain"));
                assertEquals(Reason.CREDENTIALS, missingToken.reason());
                assertEquals(beforeMissingToken, server.requestCount(),
                        "临时凭证缺 token 不得退化为长期 Key 并发出请求");

                provider.failure = new CredentialException(
                        "metadata unavailable; token-A secret-A");
                int before = server.requestCount();
                OssStorageException failure = assertThrows(OssStorageException.class,
                        () -> storage.put("dev/credentials/failure.bin",
                                new byte[]{4}, 1, "text/plain"));
                assertEquals(Reason.CREDENTIALS, failure.reason());
                assertEquals(before, server.requestCount(),
                        "凭证失败不得回退到其他身份或继续发请求");
                assertEquals("ecs_ram_role", properties.getCredentialsMode());
            } finally {
                logger.detachAppender(appender);
            }

            String logged = appender.list.stream()
                    .map(ILoggingEvent::getFormattedMessage)
                    .reduce("", (left, right) -> left + "\n" + right);
            assertTrue(!logged.contains("secret-A"), logged);
            assertTrue(!logged.contains("secret-B"), logged);
            assertTrue(!logged.contains("token-A"), logged);
            assertTrue(!logged.contains("token-B"), logged);
            assertTrue(!logged.contains("ak-A"), logged);
            assertTrue(!logged.contains("ak-B"), logged);
            assertTrue(!logged.contains("Authorization"), logged);
        }
    }

    @Test
    @DisplayName("凭证获取与请求共享同一总预算，慢提供器在预算内失败且不发请求")
    void credentialAcquisitionSharesTotalDeadline() throws Exception {
        try (LocalOssServer server = new LocalOssServer("test-bucket")) {
            OssStorageProperties properties = properties();
            properties.setConnectTimeoutMs(25);
            properties.setRequestTimeoutMs(50);
            properties.setTotalTimeoutMs(100);
            properties.setMaxAttempts(1);
            SlowCredentialsProvider provider = new SlowCredentialsProvider(400);
            try (OssStorage storage = new OssStorage(properties, server.endpoint(), provider)) {
                long started = System.nanoTime();
                OssStorageException failure = assertThrows(OssStorageException.class,
                        () -> storage.put("dev/budget/slow-credentials.bin",
                                new byte[]{1}, 1, "text/plain"));
                long elapsedMs = (System.nanoTime() - started) / 1_000_000;
                assertEquals(Reason.CREDENTIALS, failure.reason());
                assertTrue(elapsedMs < 250,
                        "凭证获取必须在同一总预算附近结束，实际=" + elapsedMs + "ms");
                assertEquals(0, server.requestCount(),
                        "凭证未取得时不得发出 OSS 请求");
            }
        }
    }

    @Test
    @DisplayName("total=request 的快速请求仍成功；晚到 GET 流关闭，未知 PUT 为结果不明")
    void equalRequestAndTotalBudgetStillAllowsFastRequests() throws Exception {
        try (LocalOssServer server = new LocalOssServer("test-bucket")) {
            OssStorageProperties warmProperties = properties();
            warmProperties.setConnectTimeoutMs(200);
            warmProperties.setRequestTimeoutMs(1000);
            warmProperties.setTotalTimeoutMs(1000);
            warmProperties.setMaxAttempts(1);
            try (OssStorage warm = new OssStorage(warmProperties, server.endpoint(),
                    staticCredentials())) {
                warm.put("dev/budget/warmup.bin", new byte[]{0}, 1, "text/plain");
            }
            server.resetRequests();

            OssStorageProperties properties = properties();
            properties.setConnectTimeoutMs(25);
            properties.setRequestTimeoutMs(100);
            properties.setTotalTimeoutMs(100);
            properties.setMaxAttempts(1);
            byte[] content = "equal-budget-fast".getBytes(StandardCharsets.UTF_8);
            try (OssStorage storage = new OssStorage(properties, server.endpoint(),
                    staticCredentials())) {
                storage.put("dev/budget/equal.bin", content, content.length, "text/plain");
                try (StoredObject object = storage.get("dev/budget/equal.bin")) {
                    assertArrayEquals(content, object.content().readAllBytes());
                }
                assertEquals(2, server.requestCount());
            }
        }

        OSS client = mock(OSS.class);
        TrackingInputStream lateStream = new TrackingInputStream(
                "late-stream".getBytes(StandardCharsets.UTF_8));
        OSSObject lateObject = new OSSObject();
        ObjectMetadata metadata = new ObjectMetadata();
        metadata.setContentLength(lateStream.available());
        metadata.setContentType("text/plain");
        lateObject.setObjectMetadata(metadata);
        lateObject.setObjectContent(lateStream);
        when(client.getObject(anyString(), anyString())).thenAnswer(invocation -> {
            try {
                Thread.sleep(300);
            } catch (InterruptedException ignored) {
                // 模拟已到达但晚于调用方 deadline 的响应。
            }
            return lateObject;
        });
        when(client.putObject(any(PutObjectRequest.class))).thenAnswer(invocation -> {
            throw new ClientException("write response lost",
                    new SocketTimeoutException("socket timeout"));
        });

        OssStorageProperties tight = properties();
        tight.setConnectTimeoutMs(25);
        tight.setRequestTimeoutMs(100);
        tight.setTotalTimeoutMs(100);
        tight.setMaxAttempts(1);
        try (OssStorage storage = new OssStorage(tight, client)) {
            long getStarted = System.nanoTime();
            OssStorageException getFailure = assertThrows(OssStorageException.class,
                    () -> storage.get("dev/budget/late-get.bin"));
            long getElapsedMs = (System.nanoTime() - getStarted) / 1_000_000;
            assertEquals(Reason.TIMEOUT_UNKNOWN, getFailure.reason());
            assertTrue(getElapsedMs < 250,
                    "GET 调用必须在总预算附近返回，实际=" + getElapsedMs + "ms");
            long streamDeadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(2);
            while (!lateStream.closed.get() && System.nanoTime() < streamDeadline) {
                Thread.sleep(20);
            }
            assertTrue(lateStream.closed.get(), "晚到的 GET 响应流必须被关闭");

            OssStorageException putFailure = assertThrows(OssStorageException.class,
                    () -> storage.put("dev/budget/unknown-put.bin",
                            new byte[]{1}, 1, "text/plain"));
            assertEquals(Reason.TIMEOUT_UNKNOWN, putFailure.reason());
        }
        verify(client, never()).deleteObject(anyString(), anyString());

        try (LocalOssServer combinedServer = new LocalOssServer("test-bucket")) {
            combinedServer.setPutDelayMs(150);
            OssStorageProperties combined = properties();
            combined.setConnectTimeoutMs(25);
            combined.setRequestTimeoutMs(200);
            combined.setTotalTimeoutMs(200);
            combined.setMaxAttempts(1);
            try (OssStorage storage = new OssStorage(combined, combinedServer.endpoint(),
                    new SlowCredentialsProvider(90))) {
                long started = System.nanoTime();
                OssStorageException failure = assertThrows(OssStorageException.class,
                        () -> storage.put("dev/budget/combined.bin",
                                new byte[]{1}, 1, "text/plain"));
                long elapsedMs = (System.nanoTime() - started) / 1_000_000;
                assertEquals(Reason.TIMEOUT_UNKNOWN, failure.reason(),
                        "凭证90ms+PUT150ms超过200ms总预算，不能返回成功");
                assertTrue(elapsedMs < 250,
                        "组合调用必须按总预算有界结束，实际=" + elapsedMs + "ms");
            }
        }
    }

    @Test
    @DisplayName("并发凭证准备按调用隔离，一方失败不清空另一方已准备凭据")
    void concurrentCredentialPreparationDoesNotInvalidateOtherRequests() throws Exception {
        try (LocalOssServer server = new LocalOssServer("test-bucket")) {
            OssStorageProperties properties = properties();
            properties.setConnectTimeoutMs(200);
            properties.setRequestTimeoutMs(1000);
            properties.setTotalTimeoutMs(2000);
            properties.setMaxAttempts(1);
            ConcurrentCredentialsProvider provider = new ConcurrentCredentialsProvider();
            try (OssStorage storage = new OssStorage(properties, server.endpoint(), provider)) {
                ExecutorService pool = Executors.newFixedThreadPool(2);
                try {
                    CountDownLatch start = new CountDownLatch(1);
                    Future<?> first = pool.submit(() -> {
                        start.await();
                        storage.put("dev/concurrent/a.bin", new byte[]{1}, 1, "text/plain");
                        return null;
                    });
                    Future<?> second = pool.submit(() -> {
                        start.await();
                        storage.put("dev/concurrent/b.bin", new byte[]{2}, 1, "text/plain");
                        return null;
                    });
                    start.countDown();
                    first.get(5, TimeUnit.SECONDS);
                    second.get(5, TimeUnit.SECONDS);
                } finally {
                    pool.shutdownNow();
                }

                List<LocalOssServer.Request> puts = server.requests().stream()
                        .filter(request -> "PUT".equals(request.method()))
                        .toList();
                assertEquals(2, puts.size());
                Set<String> tokens = puts.stream()
                        .map(request -> request.header("x-oss-security-token"))
                        .collect(Collectors.toSet());
                assertEquals(2, tokens.size(), "并发请求必须各自保留已准备凭据");
                assertTrue(tokens.stream().allMatch(token -> token != null));
            }
        }

        try (LocalOssServer server = new LocalOssServer("test-bucket")) {
            OssStorageProperties properties = properties();
            properties.setConnectTimeoutMs(200);
            properties.setRequestTimeoutMs(1000);
            properties.setTotalTimeoutMs(2000);
            properties.setMaxAttempts(1);
            FailingConcurrentCredentialsProvider provider =
                    new FailingConcurrentCredentialsProvider();
            try (OssStorage storage = new OssStorage(properties, server.endpoint(), provider)) {
                ExecutorService pool = Executors.newFixedThreadPool(2);
                try {
                    CountDownLatch start = new CountDownLatch(1);
                    Future<OssStorageException> first = pool.submit(() -> {
                        start.await();
                        try {
                            storage.put("dev/concurrent/ok.bin", new byte[]{1}, 1, "text/plain");
                            return null;
                        } catch (OssStorageException ex) {
                            return ex;
                        }
                    });
                    Future<OssStorageException> second = pool.submit(() -> {
                        start.await();
                        try {
                            storage.put("dev/concurrent/fail.bin", new byte[]{2}, 1, "text/plain");
                            return null;
                        } catch (OssStorageException ex) {
                            return ex;
                        }
                    });
                    start.countDown();
                    List<OssStorageException> failures = new ArrayList<>();
                    OssStorageException firstFailure = first.get(5, TimeUnit.SECONDS);
                    OssStorageException secondFailure = second.get(5, TimeUnit.SECONDS);
                    if (firstFailure != null) {
                        failures.add(firstFailure);
                    }
                    if (secondFailure != null) {
                        failures.add(secondFailure);
                    }
                    assertEquals(1, failures.size(), "并发中应只有一方凭证失败");
                    assertEquals(Reason.CREDENTIALS, failures.get(0).reason());

                    List<LocalOssServer.Request> puts = server.requests().stream()
                            .filter(request -> "PUT".equals(request.method()))
                            .toList();
                    assertEquals(1, puts.size(), "失败方不得清空成功方已准备凭据");
                    assertEquals("ok-token", puts.get(0).header("x-oss-security-token"));
                    assertNotNull(puts.get(0).header("authorization"));
                } finally {
                    pool.shutdownNow();
                }
            }
        }
    }

    @Test
    @DisplayName("sts 模式只使用显式三项临时凭证，并使用 V4 签名")
    void stsModeUsesTemporaryToken() throws Exception {
        try (LocalOssServer server = new LocalOssServer("test-bucket")) {
            OssStorageProperties properties = properties();
            // 本用例校验临时凭证与签名，首次 SDK 初始化沿用正常请求预算。
            properties.setConnectTimeoutMs(1000);
            properties.setRequestTimeoutMs(5000);
            properties.setTotalTimeoutMs(10000);
            properties.setCredentialsMode("sts");
            properties.setAccessKeyId("sts-ak");
            properties.setAccessKeySecret("sts-secret");
            properties.setSecurityToken("sts-token");
            try (OssStorage storage = new OssStorage(properties, server.endpoint(), null)) {
                storage.put("dev/sts/a.bin", new byte[]{1}, 1, "text/plain");
            }
            LocalOssServer.Request request = request(server, "dev/sts/a.bin");
            assertEquals("sts-token", request.header("x-oss-security-token"));
            assertTrue(request.header("authorization").startsWith("OSS4-HMAC-SHA256"));
        }
    }

    private void assertInvalid(String... overrides) {
        contextRunner.withPropertyValues(merge(valid("alpha", "dev", "cn-hangzhou",
                "https://oss-cn-hangzhou.aliyuncs.com", true), overrides))
                .run(context -> assertThat(context).hasFailed());
    }

    private static LocalOssServer.Request request(LocalOssServer server, String key) {
        return server.requests().stream()
                .filter(request -> "PUT".equals(request.method()))
                .filter(request -> key.equals(request.key()))
                .findFirst()
                .orElseThrow(() -> new AssertionError("missing PUT request for " + key));
    }

    private static String[] valid(String bucket, String prefix, String region,
                                  String endpoint, boolean internal) {
        return new String[]{
                "pandora.oss.bucket=" + bucket,
                "pandora.oss.region=" + region,
                "pandora.oss.key-prefix=" + prefix,
                "pandora.oss.endpoint=" + endpoint,
                "pandora.oss.use-internal-endpoint=" + internal,
                "pandora.oss.credentials-mode=ecs_ram_role",
                "pandora.oss.connect-timeout-ms=100",
                "pandora.oss.request-timeout-ms=200",
                "pandora.oss.total-timeout-ms=1000",
                "pandora.oss.max-attempts=2"
        };
    }

    private static String[] merge(String[] base, String... overrides) {
        List<String> values = new ArrayList<>(Arrays.asList(base));
        for (String override : overrides) {
            String name = override.substring(0, override.indexOf('=') + 1);
            values.removeIf(value -> value.startsWith(name));
            values.add(override);
        }
        return values.toArray(String[]::new);
    }

    private static OssStorageProperties properties() {
        OssStorageProperties properties = new OssStorageProperties();
        properties.setBucket("test-bucket");
        properties.setRegion("cn-hangzhou");
        properties.setKeyPrefix("dev");
        properties.setEndpoint("https://oss-cn-hangzhou.aliyuncs.com");
        properties.setUseInternalEndpoint(true);
        properties.setCredentialsMode("ecs_ram_role");
        properties.setConnectTimeoutMs(100);
        properties.setRequestTimeoutMs(200);
        properties.setTotalTimeoutMs(1000);
        properties.setMaxAttempts(1);
        return properties;
    }

    private static OssStorageProperties target(String bucket, String prefix) {
        OssStorageProperties properties = properties();
        properties.setBucket(bucket);
        properties.setKeyPrefix(prefix);
        return properties;
    }

    private static AlibabaCloudCredentialsProvider staticCredentials() {
        return com.aliyun.credentials.provider.StaticCredentialsProvider.builder()
                .credential(credential("test-ak", "test-secret", "test-token"))
                .build();
    }

    private static CredentialModel credential(String accessKeyId, String secret, String token) {
        return CredentialModel.builder()
                .accessKeyId(accessKeyId)
                .accessKeySecret(secret)
                .securityToken(token)
                .build();
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class PropertiesConfiguration {
        @org.springframework.context.annotation.Bean
        @ConfigurationProperties(prefix = "pandora.oss")
        OssStorageProperties ossStorageProperties() {
            return new OssStorageProperties();
        }
    }

    private static final class TrackingInputStream extends ByteArrayInputStream {
        private final AtomicBoolean closed = new AtomicBoolean();

        private TrackingInputStream(byte[] buffer) {
            super(buffer);
        }

        @Override
        public void close() throws IOException {
            closed.set(true);
            super.close();
        }
    }

    private static final class ConcurrentCredentialsProvider
            implements AlibabaCloudCredentialsProvider {
        private final CountDownLatch bothFetched = new CountDownLatch(2);
        private final AtomicInteger calls = new AtomicInteger();

        @Override
        public CredentialModel getCredentials() {
            int call = calls.incrementAndGet();
            bothFetched.countDown();
            try {
                if (!bothFetched.await(5, TimeUnit.SECONDS)) {
                    throw new CredentialException("concurrent credential barrier timed out");
                }
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new CredentialException("concurrent credential preparation interrupted");
            }
            return credential("ak-" + call, "secret-" + call, "token-" + call);
        }

        @Override
        public String getProviderName() {
            return "test-concurrent-role";
        }

        @Override
        public void close() {
            // 测试替身没有需要释放的资源。
        }
    }

    private static final class FailingConcurrentCredentialsProvider
            implements AlibabaCloudCredentialsProvider {
        private final CountDownLatch bothFetched = new CountDownLatch(2);
        private final AtomicInteger calls = new AtomicInteger();

        @Override
        public CredentialModel getCredentials() {
            int call = calls.incrementAndGet();
            bothFetched.countDown();
            try {
                if (!bothFetched.await(5, TimeUnit.SECONDS)) {
                    throw new CredentialException("concurrent credential barrier timed out");
                }
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new CredentialException("concurrent credential preparation interrupted");
            }
            if (call == 1) {
                return credential("ok-ak", "ok-secret", "ok-token");
            }
            throw new CredentialException("simulated metadata failure");
        }

        @Override
        public String getProviderName() {
            return "test-failing-concurrent-role";
        }

        @Override
        public void close() {
            // 测试替身没有需要释放的资源。
        }
    }

    private static final class SlowCredentialsProvider
            implements AlibabaCloudCredentialsProvider {
        private final long delayMs;

        private SlowCredentialsProvider(long delayMs) {
            this.delayMs = delayMs;
        }

        @Override
        public CredentialModel getCredentials() {
            try {
                Thread.sleep(delayMs);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new CredentialException("slow credential provider interrupted");
            }
            return credential("slow-ak", "slow-secret", "slow-token");
        }

        @Override
        public String getProviderName() {
            return "test-slow-role";
        }

        @Override
        public void close() {
            // 测试替身没有需要释放的资源。
        }
    }

    private static final class RotatingCredentialsProvider
            implements AlibabaCloudCredentialsProvider {
        private volatile CredentialModel next;
        private volatile RuntimeException failure;

        @Override
        public CredentialModel getCredentials() {
            if (failure != null) {
                throw failure;
            }
            return next;
        }

        @Override
        public String getProviderName() {
            return "test-rotating-role";
        }

        @Override
        public void close() {
            // 测试替身没有需要释放的资源。
        }
    }
}
