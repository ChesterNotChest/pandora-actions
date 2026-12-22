package com.pandora.server.services.shared.oss;

import com.aliyun.credentials.exception.CredentialException;
import com.aliyun.credentials.models.CredentialModel;
import com.aliyun.credentials.provider.AlibabaCloudCredentialsProvider;
import com.aliyun.credentials.provider.EcsRamRoleCredentialProvider;
import com.aliyun.credentials.provider.SessionCredentialsProvider;
import com.aliyun.credentials.provider.StaticCredentialsProvider;
import com.aliyun.oss.ClientConfiguration;
import com.aliyun.oss.ClientException;
import com.aliyun.oss.OSS;
import com.aliyun.oss.OSSClientBuilder;
import com.aliyun.oss.OSSException;
import com.aliyun.oss.common.auth.BasicCredentials;
import com.aliyun.oss.common.auth.Credentials;
import com.aliyun.oss.common.auth.CredentialsProvider;
import com.aliyun.oss.common.auth.InvalidCredentialsException;
import com.aliyun.oss.common.comm.SignVersion;
import com.aliyun.oss.model.ListObjectsRequest;
import com.aliyun.oss.model.OSSObject;
import com.aliyun.oss.model.OSSObjectSummary;
import com.aliyun.oss.model.ObjectListing;
import com.aliyun.oss.model.ObjectMetadata;
import com.aliyun.oss.model.PutObjectRequest;
import org.apache.http.ConnectionClosedException;
import org.apache.http.NoHttpResponseException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.InvalidMediaTypeException;
import org.springframework.http.MediaType;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.Closeable;
import java.io.IOException;
import java.io.InputStream;
import java.net.ConnectException;
import java.net.SocketException;
import java.net.SocketTimeoutException;
import java.net.UnknownHostException;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.Callable;
import java.util.concurrent.CancellationException;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.concurrent.atomic.AtomicReference;
import javax.net.ssl.SSLException;

/**
 * 公共 OSS 对象存取实现。
 *
 * <p>这是运行时唯一的对象存储实现：负责客户端与凭证生命周期、V4 签名、
 * 环境前缀命名空间校验、错误分类、有限重试和流释放。头像等业务的真实
 * 文件类型、大小、身份、权限和对象归属校验属于各自 Service，本类不读取
 * 用户表、不维护文件业务实体，也不提供本地磁盘回退。
 */
public class OssStorage implements AutoCloseable {

    /** 禁止覆盖既有对象的 OSS 请求头。 */
    public static final String FORBID_OVERWRITE_HEADER = "x-oss-forbid-overwrite";
    /** OSS 单次列举允许的最大 Key 数。 */
    public static final int MAX_LIST_KEYS = 1000;

    private static final Logger LOG = LoggerFactory.getLogger(OssStorage.class);
    private static final long BACKOFF_BASE_MS = 50;
    private static final long BACKOFF_MAX_MS = 500;

    private final OssStorageProperties properties;
    private final OSS client;
    private final CredentialSource credentialSource;
    private final ExecutorService requestExecutor;
    private final Object closeLock = new Object();
    private volatile boolean closed;

    public OssStorage(OssStorageProperties properties) {
        this(properties, null, null);
    }

    /**
     * 协议/配置测试用的受控装配入口：仍使用生产客户端配置与凭证桥，
     * 只替换 Endpoint 和凭证来源，便于本地 HTTP 服务器验证 SDK 真实请求。
     * 生产调用方只使用 {@link #OssStorage(OssStorageProperties)}。
     */
    public OssStorage(OssStorageProperties properties, String endpointOverride,
                      AlibabaCloudCredentialsProvider credentialsDelegate) {
        properties.validate();
        this.properties = properties;
        CredentialSource source = new CredentialSource(
                credentialsDelegate != null ? credentialsDelegate : createDelegate(properties));
        this.credentialSource = source;
        this.requestExecutor = newRequestExecutor();
        String endpoint = endpointOverride == null ? properties.resolveEndpoint() : endpointOverride;
        try {
            this.client = buildClient(properties, endpoint, source.bridge());
        } catch (RuntimeException ex) {
            requestExecutor.shutdownNow();
            source.close();
            throw ex;
        }
    }

    /**
     * 生命周期测试用的客户端注入入口；不用于生产装配。
     */
    public OssStorage(OssStorageProperties properties, OSS client) {
        properties.validate();
        this.properties = properties;
        this.client = client;
        this.credentialSource = null;
        this.requestExecutor = newRequestExecutor();
    }

    private static ExecutorService newRequestExecutor() {
        return Executors.newCachedThreadPool(runnable -> {
            Thread thread = new Thread(runnable, "pandora-oss-request");
            thread.setDaemon(true);
            return thread;
        });
    }

    /**
     * 写入新对象并要求 OSS 在该 Key 已存在时拒绝覆盖。
     *
     * @param key         当前环境前缀内的完整对象 Key
     * @param content     可重放的完整内容
     * @param length      内容字节数，必须与 content 一致
     * @param contentType 非空且可用的 HTTP Content-Type
     */
    public void put(String key, byte[] content, long length, String contentType) {
        properties.requireManagedKey(key);
        if (content == null) {
            throw invalidArgument("content is required");
        }
        if (length < 0 || length != content.length) {
            throw invalidArgument("length must match the supplied content");
        }
        String type = requireContentType(contentType);
        execute("put", key, () -> {
            ObjectMetadata metadata = new ObjectMetadata();
            metadata.setContentLength(length);
            metadata.setContentType(type);
            PutObjectRequest request = new PutObjectRequest(
                    properties.getBucket(), key, new ByteArrayInputStream(content), metadata);
            request.addHeader(FORBID_OVERWRITE_HEADER, "true");
            client.putObject(request);
            return null;
        });
    }

    /**
     * 读取对象；只有明确的 NoSuchKey 映射为 NOT_FOUND。
     */
    public StoredObject get(String key) {
        properties.requireManagedKey(key);
        return execute("get", key, () -> {
            OSSObject object = client.getObject(properties.getBucket(), key);
            boolean returned = false;
            try {
                ObjectMetadata metadata = object.getObjectMetadata();
                InputStream content = object.getObjectContent();
                if (content == null) {
                    throw new IllegalStateException("OSS returned an empty object stream");
                }
                StoredObject result = new StoredObject(
                        content,
                        metadata == null ? -1 : metadata.getContentLength(),
                        metadata == null ? null : metadata.getContentType(),
                        metadata == null ? null : metadata.getETag(),
                        object);
                returned = true;
                return result;
            } finally {
                if (!returned) {
                    closeQuietly(object);
                }
            }
        });
    }

    /**
     * 在绝对 deadline 前完整读取对象正文并关闭流/响应。
     *
     * <p>复用既有有界任务与错误分类；预算取现有总超时与剩余 deadline 较小值。
     * 不改变 {@link #get(String)} 的惰性流语义。
     */
    public byte[] read(String key, Instant deadline) {
        properties.requireManagedKey(key);
        if (deadline == null) {
            throw invalidArgument("deadline is required");
        }
        long remainingNanos;
        try {
            remainingNanos = java.time.Duration.between(Instant.now(), deadline).toNanos();
        } catch (ArithmeticException ex) {
            remainingNanos = Long.MAX_VALUE;
        }
        if (remainingNanos <= 0) {
            throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                    "read", null, "request budget exhausted before the attempt started");
        }
        long configuredNanos = TimeUnit.MILLISECONDS.toNanos(properties.getTotalTimeoutMs());
        long budgetNanos = Math.min(configuredNanos, remainingNanos);
        long readDeadlineNanos = System.nanoTime() + budgetNanos;
        AtomicReference<Closeable> active = new AtomicReference<>();
        Callable<byte[]> action = () -> {
            OSSObject object = client.getObject(properties.getBucket(), key);
            active.set(object);
            try (OSSObject ignored = object) {
                InputStream content = object.getObjectContent();
                if (content == null) {
                    throw new IllegalStateException("OSS returned an empty object stream");
                }
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buffer = new byte[8192];
                while (true) {
                    if (Thread.currentThread().isInterrupted()
                            || System.nanoTime() >= readDeadlineNanos) {
                        throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                                "read", null, "request budget exhausted while reading body");
                    }
                    int read = content.read(buffer);
                    if (read < 0) {
                        break;
                    }
                    if (read > 0) {
                        out.write(buffer, 0, read);
                    }
                }
                return out.toByteArray();
            } catch (Exception ex) {
                try {
                    object.forcedClose();
                } catch (IOException ignored) {
                    // 已中止的连接不再覆盖主错误
                }
                throw ex;
            } finally {
                active.compareAndSet(object, null);
            }
        };
        return executeWithBudget("read", key, budgetNanos, action, active);
    }

    /**
     * 删除对象；对象已不存在也按幂等成功处理。
     */
    public void delete(String key) {
        properties.requireManagedKey(key);
        execute("delete", key, () -> {
            try {
                client.deleteObject(properties.getBucket(), key);
            } catch (OSSException ex) {
                if ("NoSuchKey".equals(ex.getErrorCode())) {
                    return null;
                }
                throw ex;
            }
            return null;
        });
    }

    /**
     * 只返回目标前缀内的有限 Key/LastModified 元信息，不读取对象正文。
     */
    public Page list(String prefix, String cursor, int limit) {
        properties.requireManagedPrefix(prefix);
        if (limit < 1 || limit > MAX_LIST_KEYS) {
            throw invalidArgument("limit must be between 1 and " + MAX_LIST_KEYS);
        }
        if (cursor != null && !cursor.isEmpty()) {
            properties.requireManagedKey(cursor);
            if (!cursor.startsWith(prefix)) {
                throw invalidArgument("cursor must stay within the requested prefix");
            }
        }
        return execute("list", prefix, () -> {
            ListObjectsRequest request = new ListObjectsRequest(properties.getBucket());
            request.setPrefix(prefix);
            if (cursor != null && !cursor.isEmpty()) {
                request.setMarker(cursor);
            }
            request.setMaxKeys(limit);
            ObjectListing listing = client.listObjects(request);
            List<Entry> entries = new ArrayList<>();
            if (listing.getObjectSummaries() != null) {
                for (OSSObjectSummary summary : listing.getObjectSummaries()) {
                    entries.add(new Entry(summary.getKey(),
                            summary.getLastModified() == null
                                    ? null
                                    : summary.getLastModified().toInstant()));
                }
            }
            String nextCursor = null;
            if (listing.isTruncated()) {
                nextCursor = listing.getNextMarker();
                if ((nextCursor == null || nextCursor.isEmpty()) && !entries.isEmpty()) {
                    nextCursor = entries.get(entries.size() - 1).key();
                }
            }
            return new Page(entries, nextCursor);
        });
    }

    /**
     * 部署预检：Bucket 必须从未启用、也未暂停版本控制，且状态必须可读。
     *
     * <p>应用已经使用不可变随机 Key 管理头像版本；该预检只读，不修改 Bucket
     * 版本设置，也不会改用其他 Bucket。
     */
    /**
     * 关闭共享客户端和凭证提供器；重复调用无副作用。
     */
    @Override
    public void close() {
        synchronized (closeLock) {
            if (closed) {
                return;
            }
            closed = true;
            requestExecutor.shutdownNow();
            try {
                client.shutdown();
            } catch (RuntimeException ex) {
                LOG.warn("OSS client shutdown failed: {}", ex.getClass().getSimpleName());
            }
            try {
                if (credentialSource != null) {
                    credentialSource.close();
                }
            } catch (Exception ex) {
                LOG.warn("OSS credential shutdown failed: {}", ex.getClass().getSimpleName());
            }
        }
    }

    private <T> T execute(String operation, String key, Callable<T> action) {
        long budgetNanos = TimeUnit.MILLISECONDS.toNanos(properties.getTotalTimeoutMs());
        return executeWithBudget(operation, key, budgetNanos, action, null);
    }

    private <T> T executeWithBudget(String operation, String key, long budgetNanos,
                                    Callable<T> action, AtomicReference<Closeable> active) {
        ensureOpen();
        long deadline = System.nanoTime() + Math.max(0L, budgetNanos);
        OssStorageException last = null;
        boolean putResultUnknown = false;
        int maxAttempts = properties.getMaxAttempts();

        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            ensureOpen();
            if (deadline - System.nanoTime() <= 0) {
                break;
            }
            try {
                return executeAttempt(operation, deadline, action, active);
            } catch (Exception ex) {
                OssStorageException failure = map(operation, ex);
                if ("put".equals(operation)
                        && failure.reason() == OssStorageException.Reason.TIMEOUT_UNKNOWN) {
                    putResultUnknown = true;
                }
                if ("put".equals(operation) && putResultUnknown
                        && failure.reason() == OssStorageException.Reason.CONFLICT) {
                    throw new OssStorageException(
                            OssStorageException.Reason.TIMEOUT_UNKNOWN, operation,
                            failure.requestId(),
                            "put result is unknown after an earlier lost response");
                }
                if (!isRetryable(failure) || attempt >= maxAttempts) {
                    throw failure;
                }
                last = failure;
                long backoffMs = Math.min(BACKOFF_MAX_MS,
                        BACKOFF_BASE_MS << Math.min(attempt - 1, 4));
                long remaining = deadline - System.nanoTime();
                if (remaining <= TimeUnit.MILLISECONDS.toNanos(backoffMs)) {
                    throw failure;
                }
                LOG.warn("OSS {} attempt {} failed ({}); retrying", operation, attempt,
                        failure.reason());
                sleep(backoffMs, operation);
            }
        }
        if (last != null) {
            throw last;
        }
        throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN, operation,
                null, "request budget exhausted before an attempt could complete");
    }

    /**
     * 同一调用执行上下文完成凭证准备与 SDK 同步签名/请求，调用侧按剩余
     * deadline 有界等待；超时取消后在任务完成时关闭晚到的读取结果。
     */
    private <T> T executeAttempt(String operation, long deadlineNanos, Callable<T> action,
                                 AtomicReference<Closeable> active)
            throws Exception {
        long remaining = deadlineNanos - System.nanoTime();
        if (remaining <= 0) {
            throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                    operation, null, "request budget exhausted before the attempt started");
        }
        Attempt<T> attempt = new Attempt<>(action,
                credentialSource == null ? null : credentialSource.bridge());
        Future<T> future = requestExecutor.submit(attempt);
        try {
            return future.get(remaining, TimeUnit.NANOSECONDS);
        } catch (TimeoutException ex) {
            attempt.timeout();
            future.cancel(true);
            closeActiveAsync(active);
            throw new OssStorageException(attempt.timeoutReason(operation), operation, null,
                    "request budget exhausted while " + attempt.phaseName());
        } catch (InterruptedException ex) {
            attempt.timeout();
            future.cancel(true);
            closeActiveAsync(active);
            Thread.currentThread().interrupt();
            throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                    operation, null, "request interrupted before completion");
        } catch (ExecutionException ex) {
            Throwable cause = ex.getCause();
            if (cause instanceof Exception exception) {
                throw exception;
            }
            throw new RuntimeException(cause);
        } catch (CancellationException ex) {
            throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                    operation, null, "request was cancelled before completion");
        }
    }

    private void closeActiveAsync(AtomicReference<Closeable> active) {
        if (active == null) {
            return;
        }
        Closeable resource = active.getAndSet(null);
        if (resource == null) {
            return;
        }
        Runnable close = () -> {
            try {
                if (resource instanceof OSSObject object) {
                    object.forcedClose();
                }
                resource.close();
            } catch (Exception ignored) {
                // 超时取消时关闭底层流；清理失败不覆盖既有超时错误
            }
        };
        try {
            requestExecutor.execute(close);
        } catch (RuntimeException rejected) {
            close.run();
        }
    }

    private void ensureOpen() {
        if (closed) {
            throw new OssStorageException(OssStorageException.Reason.UNAVAILABLE, "storage",
                    null, "OSS client is closed");
        }
    }

    private static void sleep(long millis, String operation) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                    operation, null, "request interrupted before completion");
        }
    }

    private static boolean isRetryable(OssStorageException failure) {
        return failure.reason() == OssStorageException.Reason.UNAVAILABLE
                || failure.reason() == OssStorageException.Reason.TIMEOUT_UNKNOWN;
    }

    private static OssStorageException map(String operation, Throwable ex) {
        if (ex instanceof OssStorageException storageException) {
            return storageException;
        }
        if (ex instanceof InvalidCredentialsException || ex instanceof CredentialException) {
            return new OssStorageException(OssStorageException.Reason.CREDENTIALS,
                    operation, null, "temporary credentials are unavailable");
        }
        if (ex instanceof OSSException ossException) {
            String code = ossException.getErrorCode();
            OssStorageException.Reason reason = reasonForOssCode(operation, code);
            return new OssStorageException(reason, operation, ossException.getRequestId(),
                    failureMessage(operation, reason));
        }
        if (ex instanceof ClientException clientException) {
            OssStorageException.Reason reason = reasonForClientException(clientException);
            return new OssStorageException(reason, operation,
                    clientException.getRequestId(), failureMessage(operation, reason));
        }
        return new OssStorageException(OssStorageException.Reason.UNAVAILABLE, operation,
                null, failureMessage(operation, OssStorageException.Reason.UNAVAILABLE));
    }

    private static OssStorageException.Reason reasonForOssCode(String operation, String code) {
        if (code == null) {
            return OssStorageException.Reason.UNAVAILABLE;
        }
        return switch (code) {
            case "NoSuchKey" -> "get".equals(operation)
                    ? OssStorageException.Reason.NOT_FOUND
                    : OssStorageException.Reason.UNAVAILABLE;
            case "NoSuchBucket" -> OssStorageException.Reason.UNAVAILABLE;
            case "AccessDenied", "Forbidden" -> OssStorageException.Reason.ACCESS_DENIED;
            case "InvalidAccessKeyId", "InvalidAccessKeySecret", "SignatureDoesNotMatch",
                    "SecurityTokenExpired", "InvalidSecurityToken", "RequestTimeTooSkewed" ->
                    OssStorageException.Reason.CREDENTIALS;
            case "FileAlreadyExists", "ObjectAlreadyExists", "AlreadyExists" ->
                    OssStorageException.Reason.CONFLICT;
            case "RequestTimeout", "OperationTimeout" ->
                    OssStorageException.Reason.TIMEOUT_UNKNOWN;
            case "TooManyRequests", "Throttling", "RequestLimitExceeded",
                    "ServiceUnavailable", "InternalError", "BadGateway", "GatewayTimeout" ->
                    OssStorageException.Reason.UNAVAILABLE;
            default -> OssStorageException.Reason.UNAVAILABLE;
        };
    }

    private static OssStorageException.Reason reasonForClientException(ClientException ex) {
        if (hasCause(ex, InvalidCredentialsException.class)
                || hasCause(ex, CredentialException.class)) {
            return OssStorageException.Reason.CREDENTIALS;
        }
        if (hasCause(ex, SocketTimeoutException.class)
                || hasCause(ex, NoHttpResponseException.class)
                || hasCause(ex, ConnectionClosedException.class)) {
            return OssStorageException.Reason.TIMEOUT_UNKNOWN;
        }
        if (hasCause(ex, ConnectException.class)
                || hasCause(ex, UnknownHostException.class)
                || hasCause(ex, SSLException.class)) {
            return OssStorageException.Reason.UNAVAILABLE;
        }
        if (hasCause(ex, SocketException.class)) {
            return OssStorageException.Reason.TIMEOUT_UNKNOWN;
        }
        String code = ex.getErrorCode();
        if (code != null && code.toLowerCase(Locale.ROOT).contains("timeout")) {
            return OssStorageException.Reason.TIMEOUT_UNKNOWN;
        }
        return OssStorageException.Reason.UNAVAILABLE;
    }

    private static boolean hasCause(Throwable throwable, Class<? extends Throwable> type) {
        Throwable current = throwable;
        for (int depth = 0; current != null && depth < 10; depth++) {
            if (type.isInstance(current)) {
                return true;
            }
            current = current.getCause();
        }
        return false;
    }

    private static String failureMessage(String operation, OssStorageException.Reason reason) {
        return operation + " failed: " + reason.name().toLowerCase(Locale.ROOT);
    }

    private static OssStorageException invalidArgument(String message) {
        return new OssStorageException(OssStorageException.Reason.INVALID_ARGUMENT,
                "request", null, message);
    }

    private static String requireContentType(String contentType) {
        if (contentType == null || contentType.isBlank() || contentType.length() > 255) {
            throw invalidArgument("content type must be a non-empty header value");
        }
        for (int i = 0; i < contentType.length(); i++) {
            char ch = contentType.charAt(i);
            if (Character.isISOControl(ch) || ch == '\u007f') {
                throw invalidArgument("content type must not contain control characters");
            }
        }
        try {
            MediaType.parseMediaType(contentType);
        } catch (InvalidMediaTypeException ex) {
            throw invalidArgument("content type must be a valid header value");
        }
        return contentType;
    }

    private static AlibabaCloudCredentialsProvider createDelegate(OssStorageProperties properties) {
        if (properties.isEcsRamRole()) {
            EcsRamRoleCredentialProvider.Builder builder = EcsRamRoleCredentialProvider.builder()
                    .connectionTimeout((int) properties.getConnectTimeoutMs())
                    .readTimeout((int) properties.getRequestTimeoutMs());
            if (properties.getRoleName() != null && !properties.getRoleName().isBlank()) {
                builder.roleName(properties.getRoleName());
            }
            return builder.build();
        }
        CredentialModel credential = CredentialModel.builder()
                .accessKeyId(properties.getAccessKeyId())
                .accessKeySecret(properties.getAccessKeySecret())
                .securityToken(properties.getSecurityToken())
                .build();
        return StaticCredentialsProvider.builder().credential(credential).build();
    }

    private static OSS buildClient(OssStorageProperties properties, String endpoint,
                                   CredentialsProvider credentialsProvider) {
        ClientConfiguration configuration = new ClientConfiguration();
        configuration.setSignatureVersion(SignVersion.V4);
        configuration.setMaxErrorRetry(0);
        configuration.setConnectionTimeout((int) properties.getConnectTimeoutMs());
        configuration.setSocketTimeout((int) properties.getRequestTimeoutMs());
        configuration.setRequestTimeoutEnabled(true);
        configuration.setRequestTimeout((int) properties.getRequestTimeoutMs());
        configuration.setSLDEnabled(OssStorageProperties.isIpOrLocalhost(endpoint));
        return OSSClientBuilder.create()
                .endpoint(endpoint)
                .region(properties.getRegion())
                .credentialsProvider(credentialsProvider)
                .clientConfiguration(configuration)
                .build();
    }

    private static void closeQuietly(OSSObject object) {
        try {
            object.close();
        } catch (IOException ignored) {
            // 已失败的响应不再覆盖主错误。
        }
    }

    private static void closeAttemptResult(Object result) {
        if (result instanceof AutoCloseable closeable) {
            try {
                closeable.close();
            } catch (Exception ignored) {
                // 晚到的读取结果必须释放，但不能覆盖已经返回的超时/取消错误。
            }
        }
    }

    /**
     * 可关闭的读取结果；关闭时释放底层 OSS 响应与连接。
     */
    public static final class StoredObject implements Closeable {
        private final InputStream content;
        private final long length;
        private final String contentType;
        private final String etag;
        private final Closeable source;

        public StoredObject(InputStream content, long length, String contentType, String etag,
                            Closeable source) {
            this.content = content;
            this.length = length;
            this.contentType = contentType;
            this.etag = etag;
            this.source = source;
        }

        public InputStream content() {
            return content;
        }

        public long length() {
            return length;
        }

        public String contentType() {
            return contentType;
        }

        public String etag() {
            return etag;
        }

        @Override
        public void close() throws IOException {
            source.close();
        }
    }

    /** 分页枚举中的受限元信息。 */
    public record Entry(String key, Instant lastModified) {
    }

    /** 一页枚举结果与继续游标；nextCursor 为空表示已到末尾。 */
    public record Page(List<Entry> entries, String nextCursor) {
        public Page {
            entries = List.copyOf(entries);
        }
    }

    /** 可判别且已脱敏的存储异常。 */
    public static final class OssStorageException extends RuntimeException {
        public enum Reason {
            INVALID_KEY,
            INVALID_ARGUMENT,
            NOT_FOUND,
            CONFLICT,
            ACCESS_DENIED,
            CREDENTIALS,
            TIMEOUT_UNKNOWN,
            UNAVAILABLE
        }

        private final Reason reason;
        private final String operation;
        private final String requestId;

        public OssStorageException(Reason reason, String operation, String requestId,
                                   String message) {
            super(message);
            this.reason = reason;
            this.operation = operation;
            this.requestId = requestId;
        }

        public Reason reason() {
            return reason;
        }

        public String operation() {
            return operation;
        }

        public String requestId() {
            return requestId;
        }
    }

    private static final class Attempt<T> implements Callable<T> {
        private enum Phase {
            CREDENTIALS,
            REQUEST
        }

        private final Callable<T> action;
        private final CredentialsBridge bridge;
        private final Object lock = new Object();
        private boolean timedOut;
        private boolean finished;
        private boolean resultClosed;
        private T result;
        private volatile Phase phase = Phase.CREDENTIALS;

        private Attempt(Callable<T> action, CredentialsBridge bridge) {
            this.action = action;
            this.bridge = bridge;
        }

        @Override
        public T call() throws Exception {
            try {
                if (bridge != null) {
                    Credentials credentials = bridge.fetch();
                    synchronized (lock) {
                        if (timedOut) {
                            return null;
                        }
                    }
                    bridge.prepare(credentials);
                    phase = Phase.REQUEST;
                } else {
                    phase = Phase.REQUEST;
                }
                T value = action.call();
                synchronized (lock) {
                    result = value;
                    finished = true;
                    if (timedOut) {
                        closeResultIfNeeded();
                    }
                }
                return value;
            } finally {
                if (bridge != null) {
                    bridge.clearPrepared();
                }
            }
        }

        private void timeout() {
            synchronized (lock) {
                timedOut = true;
                closeResultIfNeeded();
            }
        }

        private void closeResultIfNeeded() {
            if (finished && !resultClosed) {
                resultClosed = true;
                closeAttemptResult(result);
            }
        }

        private OssStorageException.Reason timeoutReason(String operation) {
            return phase == Phase.CREDENTIALS
                    ? OssStorageException.Reason.CREDENTIALS
                    : OssStorageException.Reason.TIMEOUT_UNKNOWN;
        }

        private String phaseName() {
            return phase == Phase.CREDENTIALS ? "credentials" : "request";
        }
    }

    private static final class CredentialsBridge implements CredentialsProvider {
        private final AlibabaCloudCredentialsProvider delegate;
        private final ThreadLocal<Credentials> prepared = new ThreadLocal<>();

        private CredentialsBridge(AlibabaCloudCredentialsProvider delegate) {
            this.delegate = delegate;
        }

        private Credentials fetch() {
            try {
                CredentialModel credential = delegate.getCredentials();
                if (credential == null
                        || isBlank(credential.getAccessKeyId())
                        || isBlank(credential.getAccessKeySecret())
                        || isBlank(credential.getSecurityToken())) {
                    throw new InvalidCredentialsException(
                            "credential source returned incomplete temporary credentials");
                }
                return new BasicCredentials(credential.getAccessKeyId(),
                        credential.getAccessKeySecret(), credential.getSecurityToken());
            } catch (InvalidCredentialsException ex) {
                throw ex;
            } catch (RuntimeException ex) {
                throw new InvalidCredentialsException(
                        "unable to obtain temporary credentials", ex);
            }
        }

        private void prepare(Credentials credentials) {
            prepared.set(credentials);
        }

        private void clearPrepared() {
            prepared.remove();
        }

        @Override
        public void setCredentials(Credentials credentials) {
            throw new UnsupportedOperationException(
                    "pandora.oss manages credentials through its configured source");
        }

        @Override
        public Credentials getCredentials() {
            Credentials credentials = prepared.get();
            if (credentials == null) {
                throw new InvalidCredentialsException(
                        "temporary credentials were not prepared for this request");
            }
            return credentials;
        }
    }

    private static final class CredentialSource implements AutoCloseable {
        private final AlibabaCloudCredentialsProvider delegate;
        private final CredentialsBridge bridge;

        private CredentialSource(AlibabaCloudCredentialsProvider delegate) {
            this.delegate = delegate;
            this.bridge = new CredentialsBridge(delegate);
        }

        private CredentialsBridge bridge() {
            return bridge;
        }

        @Override
        public void close() {
            if (delegate instanceof StaticCredentialsProvider staticProvider) {
                staticProvider.close();
            } else if (delegate instanceof SessionCredentialsProvider sessionProvider) {
                sessionProvider.close();
            }
        }
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }
}
