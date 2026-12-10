package com.pandora.server.controller;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.ServletWebRequest;
import org.springframework.web.filter.OncePerRequestFilter;
import org.springframework.web.util.ContentCachingResponseWrapper;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.nio.charset.StandardCharsets;
import java.util.HexFormat;

/**
 * 通知和任务列表的强 ETag 条件读取。
 *
 * <p>只包裹 {@code GET /api/notifications} 的成功表示：控制器先完成真实认证、
 * 当前可见关系过滤、筛选、排序、{@code total} 与分页，过滤器再基于实际响应
 * 正文生成强 ETag。{@code If-None-Match} 的弱比较与逗号列表交给 Spring 的
 * {@link ServletWebRequest#checkNotModified(String)}；{@code *} 按 RFC 9110
 * 表示“当前存在表示即匹配”，单独在调用标准比较前判定。命中时 304 且不复制
 * 正文，401/403/5xx 因非 2xx 不生成 ETag，也不会返回 304。
 */
@Component
public class NotificationConditionalGetFilter extends OncePerRequestFilter {

    static final String PATH = "/api/notifications";

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        if (!HttpMethod.GET.matches(request.getMethod())) {
            return true;
        }
        String uri = request.getRequestURI();
        String contextPath = request.getContextPath();
        String path = uri == null ? "" : uri.substring(contextPath == null ? 0 : contextPath.length());
        return !PATH.equals(path) && !"/api/tasks".equals(path);
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {
        ContentCachingResponseWrapper wrapped = new ContentCachingResponseWrapper(response);
        chain.doFilter(request, wrapped);

        int status = wrapped.getStatus();
        if (status < 200 || status >= 300) {
            wrapped.copyBodyToResponse();
            return;
        }

        String etag = strongEtag(wrapped.getContentAsByteArray());
        response.setHeader(HttpHeaders.ETAG, etag);
        response.setHeader(HttpHeaders.CACHE_CONTROL, "private, no-cache");
        if (response.getHeaders(HttpHeaders.VARY).stream().noneMatch(v -> v.equalsIgnoreCase(HttpHeaders.AUTHORIZATION))) {
            response.addHeader(HttpHeaders.VARY, HttpHeaders.AUTHORIZATION);
        }

        String ifNoneMatch = request.getHeader(HttpHeaders.IF_NONE_MATCH);
        boolean validLength = ifNoneMatch != null && !ifNoneMatch.isBlank()
                && ifNoneMatch.getBytes(StandardCharsets.UTF_8).length <= 8192;
        boolean wildcard = validLength && "*".equals(ifNoneMatch.trim());
        if (validLength && (wildcard || new ServletWebRequest(request, response).checkNotModified(etag))) {
            response.setStatus(HttpServletResponse.SC_NOT_MODIFIED);
            response.setHeader(HttpHeaders.CONTENT_LENGTH, null);
            return;
        }
        wrapped.copyBodyToResponse();
    }

    private static String strongEtag(byte[] body) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(body);
            return '"' + HexFormat.of().formatHex(digest) + '"';
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("SHA-256 unavailable", impossible);
        }
    }
}
