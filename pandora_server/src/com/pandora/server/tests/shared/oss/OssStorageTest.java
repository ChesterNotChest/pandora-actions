package com.pandora.server.tests.shared.oss;

import com.aliyun.credentials.models.CredentialModel;
import com.aliyun.credentials.provider.AlibabaCloudCredentialsProvider;
import com.aliyun.credentials.provider.StaticCredentialsProvider;
import com.aliyun.oss.ClientException;
import com.aliyun.oss.OSS;
import com.aliyun.oss.OSSException;
import com.aliyun.oss.model.PutObjectRequest;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorage.OssStorageException;
import com.pandora.server.services.shared.oss.OssStorage.OssStorageException.Reason;
import com.pandora.server.services.shared.oss.OssStorage.StoredObject;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.SocketTimeoutException;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 公共 OSS 层的真实 SDK 协议测试。
 *
 * <p>测试服务器只模拟 OSS HTTP 协议，不替换 OssStorage；请求由真实
 * OSS Java SDK 发出，因此签名、超时、重试、错误解析和响应流行为都被覆盖。
 */
public class OssStorageTest {

    private LocalOssServer server;
    private OssStorageProperties properties;
    private OssStorage storage;

    @BeforeEach
    void setUp() throws Exception {
        server = new LocalOssServer("test-bucket");
        properties = properties();
        storage = new OssStorage(properties, server.endpoint(),
                credentials("test-ak", "test-secret", "test-token"));
    }

    @AfterEach
    void tearDown() throws Exception {
        if (storage != null) {
            storage.close();
        }
        if (server != null) {
            server.close();
        }
    }

    @Test
    @DisplayName("不同业务内容按各自 Key 与 Content-Type 往返，公共层不绑定头像")
    void roundTripsDifferentValidatedContentTypes() throws Exception {
        byte[] png = new byte[]{(byte) 0x89, 'P', 'N', 'G', 1, 2, 3};
        byte[] text = "ordinary validated text".getBytes(StandardCharsets.UTF_8);
        String pngKey = "dev/avatars/7/0f7a.png";
        String textKey = "dev/reports/7/0f7a.txt";

        storage.put(pngKey, png, png.length, "image/png");
        storage.put(textKey, text, text.length, "text/plain; charset=utf-8");

        try (StoredObject object = storage.get(pngKey)) {
            assertArrayEquals(png, object.content().readAllBytes());
            assertEquals(png.length, object.length());
            assertEquals("image/png", object.contentType());
        }
        try (StoredObject object = storage.get(textKey)) {
            assertArrayEquals(text, object.content().readAllBytes());
            assertEquals(text.length, object.length());
            assertEquals("text/plain; charset=utf-8", object.contentType());
        }

        assertTrue(server.requests().stream()
                        .filter(request -> "PUT".equals(request.method()))
                        .allMatch(request -> "true".equals(request.header(
                                OssStorage.FORBID_OVERWRITE_HEADER))),
                "每次写入都必须要求 OSS 禁止覆盖");
        assertTrue(server.requests().stream()
                .noneMatch(request -> "DELETE".equals(request.method())));
    }

    @Test
    @DisplayName("跨环境、绝对 URL、控制字符、越界段与超长 Key 在发请求前被拒")
    void rejectsKeysOutsideConfiguredNamespace() {
        int before = server.requestCount();
        List<String> invalid = Arrays.asList(
                null,
                "",
                "/dev/avatars/1/a.png",
                "dev",
                "dev/",
                "dev//avatars/1/a.png",
                "dev/../avatars/1/a.png",
                "dev/avatars/../../secret.png",
                "dev/avatars/1/a.png\nx-oss-meta-evil: 1",
                "development/avatars/1/a.png",
                "other/avatars/1/a.png",
                "https://test-bucket.oss-cn-hangzhou.aliyuncs.com/dev/avatars/1/a.png",
                "dev/" + "a".repeat(1020));
        for (String key : invalid) {
            OssStorageException failure = assertThrows(OssStorageException.class,
                    () -> storage.put(key, new byte[]{1}, 1, "text/plain"), String.valueOf(key));
            assertEquals(Reason.INVALID_KEY, failure.reason(), String.valueOf(key));
            assertEquals(before, server.requestCount(), "非法 Key 不得发出请求: " + key);
        }

        String maximum = "dev/" + "a".repeat(OssStorageProperties.MAX_OBJECT_KEY_BYTES - 4);
        storage.put(maximum, new byte[]{1}, 1, "text/plain");
        assertEquals(before + 1, server.requestCount());

        String tooLongUtf8 = "dev/" + "汉".repeat(340);
        assertTrue(tooLongUtf8.getBytes(StandardCharsets.UTF_8).length > 1023);
        OssStorageException failure = assertThrows(OssStorageException.class,
                () -> storage.put(tooLongUtf8, new byte[]{1}, 1, "text/plain"));
        assertEquals(Reason.INVALID_KEY, failure.reason());
        assertEquals(before + 1, server.requestCount());
    }

    @Test
    @DisplayName("Key 冲突明确失败，原对象不被覆盖或补偿删除")
    void conflictPreservesExistingObject() throws Exception {
        String key = "dev/avatars/1/same.png";
        byte[] first = "first-content".getBytes(StandardCharsets.UTF_8);
        byte[] second = "second-content".getBytes(StandardCharsets.UTF_8);
        storage.put(key, first, first.length, "image/png");

        OssStorageException failure = assertThrows(OssStorageException.class,
                () -> storage.put(key, second, second.length, "image/png"));

        assertEquals(Reason.CONFLICT, failure.reason());
        assertArrayEquals(first, server.object(key).content());
        assertEquals(2, server.requests().stream()
                .filter(request -> "PUT".equals(request.method())).count());
        assertTrue(server.requests().stream()
                .noneMatch(request -> "DELETE".equals(request.method())));
    }

    @Test
    @DisplayName("分页枚举只返回目标前缀的有限 Key/时间/游标，不读取正文")
    void listsOnlyBoundedMetadataWithinResourcePrefix() {
        server.putObject("dev/avatars/1/a.png", new byte[]{1}, "image/png");
        server.putObject("dev/avatars/1/b.png", new byte[]{2}, "image/png");
        server.putObject("dev/avatars/1/c.png", new byte[]{3}, "image/png");
        server.putObject("dev/avatars/1/d.png", new byte[]{4}, "image/png");
        server.putObject("dev/reports/1/a.txt", new byte[]{5}, "text/plain");
        server.putObject("development/avatars/1/a.png", new byte[]{6}, "image/png");
        server.putObject("other/avatars/1/a.png", new byte[]{7}, "image/png");
        int before = server.requestCount();

        OssStorage.Page first = storage.list("dev/avatars/", null, 2);
        assertEquals(2, first.entries().size());
        assertNotNull(first.nextCursor());
        assertTrue(first.entries().stream().allMatch(entry ->
                entry.key().startsWith("dev/avatars/") && entry.lastModified() != null));

        OssStorage.Page second = storage.list("dev/avatars/", first.nextCursor(), 2);
        assertEquals(2, second.entries().size());
        assertTrue(second.entries().stream()
                .allMatch(entry -> entry.key().startsWith("dev/avatars/")));
        assertTrue(second.nextCursor() == null || second.nextCursor().isEmpty());

        List<String> keys = new java.util.ArrayList<>();
        first.entries().forEach(entry -> keys.add(entry.key()));
        second.entries().forEach(entry -> keys.add(entry.key()));
        assertEquals(4, keys.size());
        assertTrue(keys.stream().noneMatch(key -> key.contains("/reports/")));
        assertTrue(keys.stream().noneMatch(key -> key.startsWith("development/")));
        assertTrue(keys.stream().noneMatch(key -> key.startsWith("other/")));

        List<LocalOssServer.Request> requests = server.requests().subList(before,
                server.requests().size());
        assertTrue(requests.stream().allMatch(request -> "GET".equals(request.method())));
        assertTrue(requests.stream().allMatch(request -> request.key().isEmpty()),
                "枚举不得读取对象正文");
        assertTrue(requests.stream().allMatch(request ->
                request.query().containsKey("prefix")
                        && request.query().get("prefix").equals("dev/avatars/")));
        assertTrue(requests.stream().allMatch(request ->
                Integer.parseInt(request.query().getOrDefault("max-keys", "0")) <= 2));

        int beforeInvalid = server.requestCount();
        assertEquals(Reason.INVALID_KEY, assertThrows(OssStorageException.class,
                () -> storage.list("development/", null, 10)).reason());
        assertEquals(Reason.INVALID_KEY, assertThrows(OssStorageException.class,
                () -> storage.list("dev/../avatars/", null, 10)).reason());
        assertEquals(Reason.INVALID_ARGUMENT, assertThrows(OssStorageException.class,
                () -> storage.list("dev/avatars/", null, OssStorage.MAX_LIST_KEYS + 1)).reason());
        assertEquals(beforeInvalid, server.requestCount());
    }

    @Test
    @DisplayName("只有 NoSuchKey 是缺失；拒绝、凭证、限流、服务错误和超时保留不同原因")
    void distinguishesNoSuchKeyFromStorageFailures() throws Exception {
        server.setError("dev/errors/no-such-key", 404, "NoSuchKey");
        server.setError("dev/errors/no-such-bucket", 404, "NoSuchBucket");
        server.setError("dev/errors/access-denied", 403, "AccessDenied");
        server.setError("dev/errors/bad-credentials", 403, "InvalidAccessKeyId");
        server.setError("dev/errors/internal", 500, "InternalError");
        server.setError("dev/errors/throttled", 429, "TooManyRequests");
        server.setError("dev/errors/request-timeout", 408, "RequestTimeout");

        assertReason("dev/errors/no-such-key", Reason.NOT_FOUND, "NoSuchKey");
        assertReason("dev/errors/no-such-bucket", Reason.UNAVAILABLE, "NoSuchBucket");
        assertReason("dev/errors/access-denied", Reason.ACCESS_DENIED, "AccessDenied");
        assertReason("dev/errors/bad-credentials", Reason.CREDENTIALS, "InvalidAccessKeyId");
        assertReason("dev/errors/internal", Reason.UNAVAILABLE, "InternalError");
        assertReason("dev/errors/throttled", Reason.UNAVAILABLE, "TooManyRequests");
        assertReason("dev/errors/request-timeout", Reason.TIMEOUT_UNKNOWN, "RequestTimeout");

        OssStorageProperties timeoutProperties = properties();
        timeoutProperties.setRequestTimeoutMs(100);
        timeoutProperties.setConnectTimeoutMs(100);
        timeoutProperties.setTotalTimeoutMs(500);
        timeoutProperties.setMaxAttempts(1);
        server.setGetDelayMs("dev/errors/slow", 400);
        try (OssStorage timeoutStorage = new OssStorage(timeoutProperties, server.endpoint(),
                credentials("test-ak", "test-secret", "test-token"))) {
            OssStorageException timeout = assertThrows(OssStorageException.class,
                    () -> timeoutStorage.get("dev/errors/slow"));
            assertEquals(Reason.TIMEOUT_UNKNOWN, timeout.reason());
            assertFalse(timeout.getMessage().contains("test-secret"));
            assertFalse(timeout.getMessage().contains("127.0.0.1"));
        }
    }

    @Test
    @DisplayName("删除缺失对象幂等成功；服务端已接收 PUT 但响应丢失报告结果不明")
    void deleteMissingIsIdempotentAndLostPutResponseIsUnknown() throws Exception {
        storage.delete("dev/avatars/1/already-gone.png");
        assertTrue(server.requests().stream()
                .anyMatch(request -> "DELETE".equals(request.method())));

        String key = "dev/avatars/1/lost-response.png";
        byte[] content = "written before response was lost".getBytes(StandardCharsets.UTF_8);
        server.loseNextPutResponse();

        OssStorageException failure = assertThrows(OssStorageException.class,
                () -> storage.put(key, content, content.length, "image/png"));

        assertEquals(Reason.TIMEOUT_UNKNOWN, failure.reason());
        assertNotNull(server.object(key), "服务端已写入的对象必须保留给业务补偿/清理");
        assertArrayEquals(content, server.object(key).content());
        assertTrue(server.requests().stream()
                .noneMatch(request -> "DELETE".equals(request.method())
                        && key.equals(request.key())));
    }

    @Test
    @DisplayName("上传先超时后遇到同 Key 冲突仍判结果不明，且不补偿删除对象")
    void lostPutThenConflictRemainsUnknownAndNeverDeletes() {
        OSS mockClient = mock(OSS.class);
        when(mockClient.putObject(any(PutObjectRequest.class)))
                .thenThrow(new ClientException("response lost",
                        new SocketTimeoutException("socket timeout")))
                .thenThrow(new OSSException("already exists", "FileAlreadyExists",
                        "req-collision", "host", null, null, "PUT"));

        try (OssStorage mocked = new OssStorage(properties, mockClient)) {
            OssStorageException failure = assertThrows(OssStorageException.class,
                    () -> mocked.put("dev/avatars/1/lost-then-conflict.png",
                            new byte[]{1}, 1, "image/png"));
            assertEquals(Reason.TIMEOUT_UNKNOWN, failure.reason());
        }
        verify(mockClient, never()).deleteObject(anyString(), anyString());
    }

    @Test
    @DisplayName("成功、读取中断和上传失败后释放响应；客户端复用直至关闭一次")
    void closesResponsesAndReusesClientUntilShutdown() throws Exception {
        byte[] content = "reusable connection payload".getBytes(StandardCharsets.UTF_8);
        String key = "dev/reuse/a.bin";
        server.putObject(key, content, "application/octet-stream");

        for (int i = 0; i < 3; i++) {
            try (StoredObject object = storage.get(key)) {
                assertArrayEquals(content, object.content().readAllBytes());
            }
        }
        Set<Integer> ports = server.requests().stream()
                .filter(request -> "GET".equals(request.method()))
                .map(LocalOssServer.Request::remotePort)
                .collect(Collectors.toSet());
        assertTrue(ports.size() <= 2, "连续读取应复用连接，实际端口数=" + ports.size());

        byte[] truncated = new byte[256];
        Arrays.fill(truncated, (byte) 7);
        String truncatedKey = "dev/reuse/truncated.bin";
        server.putObject(truncatedKey, truncated, "application/octet-stream");
        server.truncateGet(truncatedKey, 16);
        assertThrows(IOException.class, () -> {
            try (StoredObject object = storage.get(truncatedKey)) {
                object.content().readAllBytes();
            }
        });

        byte[] afterReadFailure = "still usable".getBytes(StandardCharsets.UTF_8);
        String afterFailureKey = "dev/reuse/after-failure.bin";
        server.putObject(afterFailureKey, afterReadFailure, "application/octet-stream");
        try (StoredObject object = storage.get(afterFailureKey)) {
            assertArrayEquals(afterReadFailure, object.content().readAllBytes());
        }

        server.setError("dev/reuse/put-fails.bin", 500, "InternalError");
        OssStorageException putFailure = assertThrows(OssStorageException.class,
                () -> storage.put("dev/reuse/put-fails.bin", new byte[]{1}, 1, "text/plain"));
        assertEquals(Reason.UNAVAILABLE, putFailure.reason());

        try (StoredObject object = storage.get(key)) {
            assertArrayEquals(content, object.content().readAllBytes());
        }

        int requestsBeforeClose = server.requestCount();
        storage.close();
        storage.close();
        assertEquals(requestsBeforeClose, server.requestCount());
        OssStorageException closed = assertThrows(OssStorageException.class, () -> storage.get(key));
        assertEquals(Reason.UNAVAILABLE, closed.reason());

        OSS mockClient = mock(OSS.class);
        OssStorage mocked = new OssStorage(properties, mockClient);
        mocked.close();
        mocked.close();
        verify(mockClient, times(1)).shutdown();
    }

    @Test
    @DisplayName("持续可重试错误在总预算与尝试次数内终止，且重试复用同一 Key/内容")
    void retriesWithinConfiguredTotalDeadline() throws Exception {
        OssStorageProperties retryProperties = properties();
        retryProperties.setConnectTimeoutMs(100);
        retryProperties.setRequestTimeoutMs(200);
        retryProperties.setTotalTimeoutMs(900);
        retryProperties.setMaxAttempts(3);
        server.setError("dev/retry/key.bin", 500, "InternalError");
        byte[] content = new byte[]{1, 2, 3, 4};
        try (OssStorage retryStorage = new OssStorage(retryProperties, server.endpoint(),
                credentials("test-ak", "test-secret", "test-token"))) {
            long started = System.nanoTime();
            OssStorageException failure = assertThrows(OssStorageException.class,
                    () -> retryStorage.put("dev/retry/key.bin", content, content.length,
                            "application/octet-stream"));
            long elapsedMs = (System.nanoTime() - started) / 1_000_000;
            assertEquals(Reason.UNAVAILABLE, failure.reason());
            assertTrue(elapsedMs <= 1500, "调用必须在有界预算附近结束，实际=" + elapsedMs + "ms");
            List<LocalOssServer.Request> puts = server.requests().stream()
                    .filter(request -> "PUT".equals(request.method()))
                    .filter(request -> "dev/retry/key.bin".equals(request.key()))
                    .toList();
            assertTrue(puts.size() >= 1 && puts.size() <= 3,
                    "尝试次数必须受 max-attempts 限制，实际=" + puts.size());
            assertTrue(puts.stream().allMatch(request -> "true".equals(request.header(
                    OssStorage.FORBID_OVERWRITE_HEADER))));
            assertTrue(puts.stream().allMatch(request ->
                    Arrays.equals(content, request.body())),
                    "重试必须复用相同内容");
        }
    }

    @Test
    @DisplayName("完整正文读取受 deadline 约束并在超时时关闭慢流")
    void readDeadlineCoversFullBodyAndClosesSlowStream() throws Exception {
        String key = "dev/read/full.bin";
        byte[] content = new byte[8192];
        Arrays.fill(content, (byte) 3);
        storage.put(key, content, content.length, "application/octet-stream");
        assertArrayEquals(content, storage.read(key, Instant.now().plusSeconds(2)));

        String slowKey = "dev/read/slow.bin";
        byte[] slow = new byte[64 * 1024];
        Arrays.fill(slow, (byte) 7);
        storage.put(slowKey, slow, slow.length, "application/octet-stream");
        server.setSlowBody(slowKey, 512, 150);
        long started = System.nanoTime();
        OssStorageException timeout = assertThrows(OssStorageException.class,
                () -> storage.read(slowKey, Instant.now().plusMillis(120)));
        long elapsedMs = (System.nanoTime() - started) / 1_000_000;
        assertEquals(Reason.TIMEOUT_UNKNOWN, timeout.reason());
        assertTrue(elapsedMs < 1200, "slow body must abort within deadline, actual=" + elapsedMs);
        long deadline = System.currentTimeMillis() + 1500;
        while (!server.slowBodyClosed() && System.currentTimeMillis() < deadline) {
            Thread.sleep(20);
        }
        assertTrue(server.slowBodyClosed(), "timed-out body stream must be closed");

        OssStorageException exhausted = assertThrows(OssStorageException.class,
                () -> storage.read(key, Instant.now().minusSeconds(1)));
        assertEquals(Reason.TIMEOUT_UNKNOWN, exhausted.reason());

        // 原 get 仍保持惰性流语义，可正常完整读取。
        try (StoredObject object = storage.get(key)) {
            assertArrayEquals(content, object.content().readAllBytes());
        }
    }

    private void assertReason(String key, Reason expected, String code) {
        OssStorageException failure = assertThrows(OssStorageException.class,
                () -> storage.get(key), code);
        assertEquals(expected, failure.reason(), code);
        assertNotNull(failure.requestId(), code);
        assertFalse(failure.getMessage().contains("local-oss"), code);
        assertFalse(failure.getMessage().contains("127.0.0.1"), code);
    }

    private static OssStorageProperties properties() {
        OssStorageProperties properties = new OssStorageProperties();
        properties.setBucket("test-bucket");
        properties.setRegion("cn-hangzhou");
        properties.setKeyPrefix("dev");
        properties.setEndpoint("https://oss-cn-hangzhou.aliyuncs.com");
        properties.setUseInternalEndpoint(true);
        properties.setCredentialsMode("ecs_ram_role");
        properties.setConnectTimeoutMs(500);
        properties.setRequestTimeoutMs(1000);
        properties.setTotalTimeoutMs(3000);
        properties.setMaxAttempts(2);
        return properties;
    }

    private static AlibabaCloudCredentialsProvider credentials(String accessKeyId,
                                                               String secret,
                                                               String token) {
        return StaticCredentialsProvider.builder()
                .credential(CredentialModel.builder()
                        .accessKeyId(accessKeyId)
                        .accessKeySecret(secret)
                        .securityToken(token)
                        .build())
                .build();
    }
}
