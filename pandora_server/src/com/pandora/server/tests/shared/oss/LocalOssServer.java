package com.pandora.server.tests.shared.oss;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

import java.io.IOException;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * 协议测试用的本地 HTTP OSS 服务。
 *
 * <p>它只实现公共层用到的 PUT/GET/DELETE/List 子集，
 * 让真实 OSS Java SDK 发出真实签名、超时、重试和流请求。生产配置仍只接受
 * HTTPS；测试通过构造参数把 SDK 指向本机 HTTP，不改变生产校验。
 */
final class LocalOssServer implements AutoCloseable {

    private static final DateTimeFormatter HTTP_DATE =
            DateTimeFormatter.RFC_1123_DATE_TIME.withZone(ZoneOffset.UTC);
    private static final DateTimeFormatter OSS_DATE =
            DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'").withZone(ZoneOffset.UTC);

    private final String bucket;
    private final HttpServer server;
    private final ExecutorService executor;
    private final Map<String, Stored> objects = new ConcurrentHashMap<>();
    private final Map<String, ErrorRule> errors = new ConcurrentHashMap<>();
    private final Map<String, Long> getDelaysMs = new ConcurrentHashMap<>();
    private final List<Request> requests = Collections.synchronizedList(new ArrayList<>());
    private final AtomicInteger requestIds = new AtomicInteger();

    private volatile boolean loseNextPutResponse;
    private volatile long putDelayMs;
    private volatile String truncatedGetKey;
    private volatile int truncatedGetBytes;
    private volatile String slowBodyKey;
    private volatile long slowBodyChunkDelayMs;
    private volatile int slowBodyChunkBytes;
    private volatile boolean slowBodyClosed;

    LocalOssServer(String bucket) throws IOException {
        this.bucket = bucket;
        this.server = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
        this.executor = Executors.newCachedThreadPool(runnable -> {
            Thread thread = new Thread(runnable, "local-oss-server");
            thread.setDaemon(true);
            return thread;
        });
        server.setExecutor(executor);
        server.createContext("/", this::handle);
        server.start();
        warmUpProtocolHandler();
        requests.clear();
    }

    private void warmUpProtocolHandler() {
        try (java.net.Socket socket = new java.net.Socket()) {
            socket.connect(new InetSocketAddress(InetAddress.getLoopbackAddress(),
                    server.getAddress().getPort()), 1000);
            socket.setSoTimeout(1000);
            String request = "GET /__oss_warmup__ HTTP/1.0\r\nHost: 127.0.0.1\r\n"
                    + "Connection: close\r\n\r\n";
            socket.getOutputStream().write(request.getBytes(StandardCharsets.UTF_8));
            socket.getOutputStream().flush();
            socket.getInputStream().readAllBytes();
        } catch (IOException ignored) {
            // 协议服务预热只用于测试稳定性。
        }
    }

    String endpoint() {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    String bucket() {
        return bucket;
    }

    void setError(String key, int status, String code) {
        errors.put(key, new ErrorRule(status, code));
    }

    void clearErrors() {
        errors.clear();
    }

    void loseNextPutResponse() {
        this.loseNextPutResponse = true;
    }

    void setPutDelayMs(long delayMs) {
        this.putDelayMs = delayMs;
    }

    void setGetDelayMs(String key, long delayMs) {
        getDelaysMs.put(key, delayMs);
    }

    void truncateGet(String key, int bytes) {
        this.truncatedGetKey = key;
        this.truncatedGetBytes = bytes;
    }

    void setSlowBody(String key, int chunkBytes, long chunkDelayMs) {
        this.slowBodyKey = key;
        this.slowBodyChunkBytes = Math.max(1, chunkBytes);
        this.slowBodyChunkDelayMs = Math.max(1, chunkDelayMs);
        this.slowBodyClosed = false;
    }

    boolean slowBodyClosed() {
        return slowBodyClosed;
    }

    void putObject(String key, byte[] content, String contentType) {
        objects.put(key, new Stored(content.clone(), contentType, Instant.now()));
    }

    Stored object(String key) {
        return objects.get(key);
    }

    List<Request> requests() {
        synchronized (requests) {
            return List.copyOf(requests);
        }
    }

    int requestCount() {
        return requests.size();
    }

    void resetRequests() {
        requests.clear();
    }

    @Override
    public void close() {
        server.stop(0);
        executor.shutdownNow();
    }

    private void handle(HttpExchange exchange) throws IOException {
        try {
            URI uri = exchange.getRequestURI();
            Map<String, String> query = parseQuery(uri.getRawQuery());
            String key = keyFromPath(uri.getRawPath());
            Map<String, String> headers = new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
            exchange.getRequestHeaders().forEach((name, values) -> {
                if (values != null && !values.isEmpty()) {
                    headers.put(name.toLowerCase(Locale.ROOT), values.get(0));
                }
            });
            byte[] body = "PUT".equals(exchange.getRequestMethod())
                    ? exchange.getRequestBody().readAllBytes()
                    : new byte[0];
            requests.add(new Request(exchange.getRequestMethod(), key, Map.copyOf(query),
                    Map.copyOf(headers), exchange.getRemoteAddress().getPort(),
                    body.clone()));

            if (key.isEmpty() && query.containsKey("prefix")) {
                handleList(exchange, query);
                return;
            }
            ErrorRule error = errors.get(key);
            if (error != null) {
                sendError(exchange, error.status(), error.code());
                return;
            }
            switch (exchange.getRequestMethod()) {
                case "PUT" -> handlePut(exchange, key, headers, body);
                case "GET" -> handleGet(exchange, key);
                case "DELETE" -> handleDelete(exchange, key);
                default -> sendError(exchange, 405, "MethodNotAllowed");
            }
        } catch (Exception ex) {
            try {
                sendError(exchange, 500, "InternalError");
            } catch (IOException ignored) {
                // 客户端可能已断开。
            }
        } finally {
            exchange.close();
        }
    }

    private void handlePut(HttpExchange exchange, String key, Map<String, String> headers,
                           byte[] body) throws IOException, InterruptedException {
        long delay = putDelayMs;
        if (delay > 0) {
            Thread.sleep(delay);
        }
        String contentType = headers.getOrDefault("content-type", "application/octet-stream");
        if (loseNextPutResponse) {
            loseNextPutResponse = false;
            objects.put(key, new Stored(body, contentType, Instant.now()));
            exchange.close();
            return;
        }
        if ("true".equalsIgnoreCase(headers.get(FORBID_OVERWRITE))) {
            if (objects.containsKey(key)) {
                sendError(exchange, 409, "FileAlreadyExists");
                return;
            }
        }
        objects.put(key, new Stored(body, contentType, Instant.now()));
        exchange.getResponseHeaders().set("ETag", "\"etag-" + requestIds.incrementAndGet() + "\"");
        exchange.sendResponseHeaders(200, -1);
    }

    private void handleGet(HttpExchange exchange, String key) throws IOException, InterruptedException {
        Long delay = getDelaysMs.get(key);
        if (delay != null && delay > 0) {
            Thread.sleep(delay);
        }
        Stored stored = objects.get(key);
        if (stored == null) {
            sendError(exchange, 404, "NoSuchKey");
            return;
        }
        exchange.getResponseHeaders().set("Content-Type", stored.contentType());
        exchange.getResponseHeaders().set("ETag", stored.etag());
        exchange.getResponseHeaders().set("Last-Modified", HTTP_DATE.format(stored.lastModified()));
        if (key.equals(truncatedGetKey)) {
            int declared = stored.content().length + 100;
            exchange.sendResponseHeaders(200, declared);
            try (OutputStream out = exchange.getResponseBody()) {
                int toWrite = Math.min(truncatedGetBytes, stored.content().length);
                out.write(stored.content(), 0, toWrite);
                out.flush();
            } catch (IOException ignored) {
                // 模拟响应中途断开。
            }
            exchange.close();
            return;
        }
        exchange.sendResponseHeaders(200, stored.content().length);
        if (key.equals(slowBodyKey)) {
            try (OutputStream out = exchange.getResponseBody()) {
                byte[] content = stored.content();
                for (int offset = 0; offset < content.length;
                     offset += slowBodyChunkBytes) {
                    int count = Math.min(slowBodyChunkBytes, content.length - offset);
                    out.write(content, offset, count);
                    out.flush();
                    if (offset + count < content.length) {
                        Thread.sleep(slowBodyChunkDelayMs);
                    }
                }
            } catch (IOException ex) {
                slowBodyClosed = true;
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                slowBodyClosed = true;
            }
            exchange.close();
            return;
        }
        try (OutputStream out = exchange.getResponseBody()) {
            out.write(stored.content());
        }
    }

    private void handleDelete(HttpExchange exchange, String key) throws IOException {
        objects.remove(key);
        exchange.sendResponseHeaders(204, -1);
    }

    private void handleList(HttpExchange exchange, Map<String, String> query) throws IOException {
        String prefix = query.getOrDefault("prefix", "");
        String marker = query.getOrDefault("marker", "");
        int maxKeys = parsePositive(query.get("max-keys"), 1000);
        List<String> keys = objects.keySet().stream()
                .filter(key -> key.startsWith(prefix))
                .filter(key -> marker.isEmpty() || key.compareTo(marker) > 0)
                .sorted()
                .toList();
        int count = Math.min(maxKeys, keys.size());
        List<String> page = keys.subList(0, count);
        boolean truncated = count < keys.size();
        String nextMarker = truncated && !page.isEmpty() ? page.get(page.size() - 1) : "";

        StringBuilder xml = new StringBuilder(512);
        xml.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
                .append("<ListBucketResult>")
                .append("<Name>").append(escapeXml(bucket)).append("</Name>")
                .append("<Prefix>").append(escapeXml(prefix)).append("</Prefix>")
                .append("<Marker>").append(escapeXml(marker)).append("</Marker>")
                .append("<MaxKeys>").append(maxKeys).append("</MaxKeys>")
                .append("<IsTruncated>").append(truncated).append("</IsTruncated>");
        if (truncated) {
            xml.append("<NextMarker>").append(escapeXml(nextMarker)).append("</NextMarker>");
        }
        for (String key : page) {
            Stored stored = objects.get(key);
            xml.append("<Contents>")
                    .append("<Key>").append(escapeXml(key)).append("</Key>")
                    .append("<LastModified>").append(OSS_DATE.format(stored.lastModified()))
                    .append("</LastModified>")
                    .append("<ETag>").append(escapeXml(stored.etag())).append("</ETag>")
                    .append("<Size>").append(stored.content().length).append("</Size>")
                    .append("<StorageClass>Standard</StorageClass>")
                    .append("<Owner><ID>local-owner</ID><DisplayName>local-owner</DisplayName></Owner>")
                    .append("</Contents>");
        }
        xml.append("</ListBucketResult>");
        sendXml(exchange, 200, xml.toString());
    }

    private void sendXml(HttpExchange exchange, int status, String xml) throws IOException {
        byte[] body = xml.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/xml");
        exchange.getResponseHeaders().set("x-oss-request-id", nextRequestId());
        exchange.sendResponseHeaders(status, body.length);
        try (OutputStream out = exchange.getResponseBody()) {
            out.write(body);
        }
    }

    private void sendError(HttpExchange exchange, int status, String code) throws IOException {
        String requestId = nextRequestId();
        String safeCode = code == null ? "InternalError" : code;
        String xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"
                + "<Error><Code>" + escapeXml(safeCode) + "</Code>"
                + "<Message>" + escapeXml(safeCode) + "</Message>"
                + "<RequestId>" + requestId + "</RequestId>"
                + "<HostId>local-oss</HostId></Error>";
        byte[] body = xml.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/xml");
        exchange.getResponseHeaders().set("x-oss-request-id", requestId);
        exchange.sendResponseHeaders(status, body.length);
        try (OutputStream out = exchange.getResponseBody()) {
            out.write(body);
        }
    }

    private String nextRequestId() {
        return "local-request-" + requestIds.incrementAndGet();
    }

    private String keyFromPath(String rawPath) {
        String decoded = URLDecoder.decode(rawPath == null ? "/" : rawPath, StandardCharsets.UTF_8);
        String bucketPath = "/" + bucket;
        if (decoded.startsWith(bucketPath + "/")) {
            return decoded.substring(bucketPath.length() + 1);
        }
        if (decoded.equals(bucketPath)) {
            return "";
        }
        return decoded.startsWith("/") ? decoded.substring(1) : decoded;
    }

    private static Map<String, String> parseQuery(String rawQuery) {
        Map<String, String> query = new LinkedHashMap<>();
        if (rawQuery == null || rawQuery.isEmpty()) {
            return query;
        }
        for (String pair : rawQuery.split("&")) {
            int separator = pair.indexOf('=');
            String name = separator < 0 ? pair : pair.substring(0, separator);
            String value = separator < 0 ? "" : pair.substring(separator + 1);
            query.put(URLDecoder.decode(name, StandardCharsets.UTF_8),
                    URLDecoder.decode(value, StandardCharsets.UTF_8));
        }
        return query;
    }

    private static int parsePositive(String value, int fallback) {
        if (value == null || value.isBlank()) {
            return fallback;
        }
        try {
            return Math.max(1, Integer.parseInt(value));
        } catch (NumberFormatException ex) {
            return fallback;
        }
    }

    private static String escapeXml(String value) {
        return value.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&apos;");
    }

    private static final String FORBID_OVERWRITE = "x-oss-forbid-overwrite";

    record Stored(byte[] content, String contentType, Instant lastModified) {
        String etag() {
            return "\"etag-" + Integer.toHexString(java.util.Arrays.hashCode(content)) + "\"";
        }
    }

    record ErrorRule(int status, String code) {
    }

    record Request(String method, String key, Map<String, String> query,
                   Map<String, String> headers, int remotePort, byte[] body) {
        Request {
            body = body.clone();
        }

        String header(String name) {
            return headers.get(name.toLowerCase(Locale.ROOT));
        }

        @Override
        public byte[] body() {
            return body.clone();
        }
    }
}
