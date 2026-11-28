package com.pandora.server.services.HolidayCalendarModule;


import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Duration;
import java.util.Objects;
import com.pandora.server.schema.User;

/**
 * 使用 JDK HttpClient 的有界 HTTP 传输。
 *
 * <p>连接超时在客户端上设置，每次读取还有独立请求超时；响应体超过配置上限时
 * 立即失败，避免恶意/异常来源耗尽内存。只允许 HTTP(S) 地址。
 */
public final class JdkHolidayHttpTransport implements HolidayHttpTransport {

    private final HttpClient client;
    private final Duration requestTimeout;
    private final int maxBytes;

    public JdkHolidayHttpTransport(Duration connectTimeout,
                                   Duration requestTimeout,
                                   int maxBytes) {
        Objects.requireNonNull(connectTimeout, "connectTimeout");
        Objects.requireNonNull(requestTimeout, "requestTimeout");
        if (connectTimeout.isZero() || connectTimeout.isNegative()) {
            throw new IllegalArgumentException("连接超时必须为正: " + connectTimeout);
        }
        if (requestTimeout.isZero() || requestTimeout.isNegative()) {
            throw new IllegalArgumentException("读取超时必须为正: " + requestTimeout);
        }
        if (maxBytes <= 0) {
            throw new IllegalArgumentException("响应大小上限必须为正: " + maxBytes);
        }
        this.requestTimeout = requestTimeout;
        this.maxBytes = maxBytes;
        this.client = HttpClient.newBuilder()
                .connectTimeout(connectTimeout)
                .followRedirects(HttpClient.Redirect.NORMAL)
                .build();
    }

    @Override
    public Response get(String url) throws HolidayCalendarSourceException {
        Objects.requireNonNull(url, "url");
        URI uri;
        try {
            uri = URI.create(url);
        } catch (IllegalArgumentException ex) {
            throw new HolidayCalendarSourceException("节假日来源 URL 非法: " + url, ex);
        }
        String scheme = uri.getScheme();
        if (scheme == null
                || (!scheme.equalsIgnoreCase("http") && !scheme.equalsIgnoreCase("https"))) {
            throw new HolidayCalendarSourceException("节假日来源只允许 HTTP(S): " + url);
        }

        HttpRequest request = HttpRequest.newBuilder(uri)
                .timeout(requestTimeout)
                .header("Accept", "application/json")
                .header("User-Agent", "pandora-holiday-source/1 (bounded annual import)")
                .GET()
                .build();
        try {
            HttpResponse<InputStream> response = client.send(
                    request, HttpResponse.BodyHandlers.ofInputStream());
            long contentLength = response.headers().firstValueAsLong("Content-Length").orElse(-1);
            if (contentLength > maxBytes) {
                throw new HolidayCalendarSourceException("节假日来源响应超过大小上限: " + url);
            }
            try (InputStream input = response.body()) {
                byte[] body = input.readNBytes(maxBytes + 1);
                if (body.length > maxBytes) {
                    throw new HolidayCalendarSourceException("节假日来源响应超过大小上限: " + url);
                }
                return new Response(response.statusCode(), body);
            }
        } catch (HttpTimeoutException ex) {
            throw new HolidayCalendarSourceException("节假日来源请求超时: " + url, ex);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new HolidayCalendarSourceException("节假日来源请求被中断: " + url, ex);
        } catch (IOException ex) {
            throw new HolidayCalendarSourceException("节假日来源请求失败: " + url, ex);
        }
    }
}
