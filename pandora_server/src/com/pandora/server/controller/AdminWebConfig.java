package com.pandora.server.controller;

import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.core.io.DefaultResourceLoader;
import org.springframework.core.io.Resource;
import org.springframework.web.HttpRequestHandler;
import org.springframework.web.servlet.handler.SimpleUrlHandlerMapping;
import org.springframework.web.servlet.resource.PathResourceResolver;
import org.springframework.web.servlet.resource.ResourceResolverChain;
import org.springframework.web.util.UriUtils;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * 管理端 Web 产物的静态托管配置。
 *
 * <p>负责 {@code /admins} 下的同源静态分发。契约来源：
 * <ul>
 *   <li>{@code standard--backend-admin-web-hosting}：单页深链回退、资源缺失 404、
 *       基础路径一致、HTTP 预压缩协商、稳定 URL 重校验缓存；</li>
 *   <li>{@code standard--self-contained-build}：构建期生成 gzip/Brotli 变体；</li>
 *   <li>{@code frontend--client-entrypoints}：16 MiB 首屏预算与浏览器冷暖验收
 *       （本类只负责正确分发，预算由客户端工具测量）。</li>
 * </ul>
 *
 * <p><b>⚠️ base-href 耦合</b>：{@code /admins/} 必须与客户端构建参数
 * {@code --base-href=/admins/} 完全一致；客户端对应位置
 * {@code pandora_actions/lib/main_admin.dart} 与 {@code web/index.html}。
 * 两处是成对修改关系，改一处必须改另一处。
 *
 * <p>路径安全：相对路径一律交给 Spring 的 {@link PathResourceResolver} 解析
 * （来源限定在产物目录内），本类不自写路径拼接旁路，也不做手工 {@code ../} 清洗。
 */
@Configuration
public class AdminWebConfig {

    /** 管理端挂载路径 —— 必须与客户端 --base-href 一致。 */
    static final String ADMIN_PATH = "/admins";

    /** 默认产物位置（构建流程把 web 产物拷入 classpath 的 static/admins）。 */
    static final String DEFAULT_LOCATION = "classpath:/static/admins/";

    /** 单页应用入口页文件名。 */
    static final String INDEX_FILE = "index.html";

    private final Resource location;

    public AdminWebConfig(
            @Value("${pandora.admin-web.location:" + DEFAULT_LOCATION + "}") String location) {
        this.location = new DefaultResourceLoader().getResource(location);
    }

    /**
     * 注册 {@code /admins} 与 {@code /admins/**} 的处理器。
     *
     * <p>排在默认静态资源处理器之前，避免 {@code /**} 抢走管理端路径。
     */
    @Bean
    public SimpleUrlHandlerMapping adminWebHandlerMapping() {
        AdminWebRequestHandler handler = new AdminWebRequestHandler(location);
        Map<String, Object> urlMap = new LinkedHashMap<>();
        // 同时注册挂载根路径：只注册 /** 的话 /admins 本身不会被匹配。
        urlMap.put(ADMIN_PATH, handler);
        urlMap.put(ADMIN_PATH + "/**", handler);
        SimpleUrlHandlerMapping mapping = new SimpleUrlHandlerMapping();
        mapping.setUrlMap(urlMap);
        mapping.setOrder(Ordered.LOWEST_PRECEDENCE - 10);
        return mapping;
    }

    /**
     * 管理端静态资源处理器。
     *
     * <p>语义要点（对应验收场景）：
     * <ol>
     *   <li>真实存在的文件原样返回；<b>缺失的静态资源返回 404</b>（不回退成 index，
     *       也不设长期缓存）；</li>
     *   <li>无扩展名且不在资源目录下的路径按单页深链回退到 index（客户端路由接管）；</li>
     *   <li>按 {@code Accept-Encoding} 协商 {@code .br}/{@code .gz} 变体，设置
     *       {@code Content-Encoding}、原资源 MIME 与 {@code Vary: Accept-Encoding}；
     *       {@code q=0} 表示排除，全部不可接受时返回 406（含 Vary）；</li>
     *   <li>稳定 URL 一律 {@code Cache-Control: no-cache}，并返回按<b>表示内容</b>
     *       计算的强 ETag；{@code If-None-Match} 命中返回 304（无正文）；内容变化
     *       即使时间戳不变也会得到新 ETag；</li>
     *   <li>仅内容版本字体分片使用 {@code immutable}；稳定地址继续重校验。</li>
     * </ol>
     */
    public static final class AdminWebRequestHandler implements HttpRequestHandler {

        /** 资源目录前缀：这些路径缺失时必须 404，不能回退成 HTML。 */
        private static final List<String> ASSET_DIRECTORIES =
                List.of("assets/", "canvaskit/", "icons/");

        private static final Map<String, String> CONTENT_TYPES = contentTypes();

        /**
         * 仅这些实际内容哈希路径可长期 immutable：版本化字体、Dart 主程序/part、
         * CanvasKit 组。稳定入口、bootstrap、清单、图标字体和图片继续重校验。
         */
        private static final Pattern VERSIONED_ASSET = Pattern.compile(
                "^(?:assets/fonts/web-[0-9a-f]{64}/.+"
                        + "|code/[0-9a-f]{64}/.+"
                        + "|canvaskit/[0-9a-f]{64}/.+)$");

        /** 交给 PathResourceResolver 的占位链：解析只依赖传入的受限位置。 */
        private static final ResourceResolverChain NO_CHAIN = new ResourceResolverChain() {
            @Override
            public Resource resolveResource(
                    HttpServletRequest request, String requestPath,
                    List<? extends Resource> locations) {
                return null;
            }

            @Override
            public String resolveUrlPath(
                    String resourcePath, List<? extends Resource> locations) {
                return null;
            }
        };

        private final PathResourceResolver resolver = new PathResourceResolver();
        private final List<Resource> allowedLocations;

        public AdminWebRequestHandler(Resource location) {
            this.allowedLocations = List.of(location);
        }

        @Override
        public void handleRequest(HttpServletRequest request, HttpServletResponse response)
                throws ServletException, IOException {
            boolean isHead = "HEAD".equalsIgnoreCase(request.getMethod());
            if (!isHead && !"GET".equalsIgnoreCase(request.getMethod())) {
                // 静态托管只接受读取语义；其它方法明确 405 并声明允许的方法。
                response.setHeader("Allow", "GET, HEAD");
                response.setStatus(HttpServletResponse.SC_METHOD_NOT_ALLOWED);
                response.setHeader("Cache-Control", "no-store");
                return;
            }

            final String resourcePath;
            try {
                resourcePath = extractResourcePath(request);
            } catch (IllegalArgumentException invalidPath) {
                // 非法百分号编码：请求本身不合法，返回 400，不得 500。
                writePlainText(
                        response, HttpServletResponse.SC_BAD_REQUEST,
                        "Bad Request: invalid URL encoding", isHead);
                return;
            }

            // 1. 真实资源：交给 Spring 默认解析器，来源限定在产物目录内。
            Resource requested = resourcePath.isEmpty()
                    ? null
                    : resolver.resolveResource(request, resourcePath, allowedLocations, NO_CHAIN);

            boolean fallbackToIndex = false;
            if (requested == null || !requested.exists() || !requested.isReadable()) {
                if (looksLikeStaticAsset(resourcePath)) {
                    // 2. 缺失的脚本/引擎/字体等：必须 404，不返回入口 HTML。
                    writePlainText(
                            response, HttpServletResponse.SC_NOT_FOUND,
                            "Not Found: /admins/" + resourcePath, isHead);
                    return;
                }
                requested = resolveIndex(request);
                fallbackToIndex = true;
                if (requested == null) {
                    writePlainText(
                            response, HttpServletResponse.SC_NOT_FOUND,
                            "Not Found: /admins/" + resourcePath, isHead);
                    return;
                }
            }

            String servedName = fallbackToIndex ? INDEX_FILE : resourcePath;
            serveNegotiated(request, response, requested, servedName, isHead);
        }

        /** 从请求 URI 取出相对产物根目录的路径（按 URI 规则解码、已去掉挂载前缀）。 */
        private static String extractResourcePath(HttpServletRequest request) {
            String path = request.getRequestURI();
            String contextPath = request.getContextPath();
            if (!contextPath.isEmpty() && path.startsWith(contextPath)) {
                path = path.substring(contextPath.length());
            }
            // 必须是 URI path 解码：URLDecoder 是 form 解码，会把 '+' 变成空格。
            String decoded = UriUtils.decode(path, StandardCharsets.UTF_8);
            if (decoded.equals(ADMIN_PATH) || decoded.isEmpty()) {
                return "";
            }
            String prefix = ADMIN_PATH + "/";
            if (decoded.startsWith(prefix)) {
                return decoded.substring(prefix.length());
            }
            return decoded.startsWith("/") ? decoded.substring(1) : decoded;
        }

        /** 单页深链回退目标：必须同样经过受限解析器。 */
        private Resource resolveIndex(HttpServletRequest request) {
            Resource index = resolver.resolveResource(
                    request, INDEX_FILE, allowedLocations, NO_CHAIN);
            if (index == null || !index.exists() || !index.isReadable()) {
                return null;
            }
            return index;
        }

        /**
         * 是否"看起来就是静态资源"：有扩展名，或位于资源目录下。
         *
         * <p>这类路径缺失时必须 404；其余无扩展名路径才交给客户端路由。
         */
        private static boolean looksLikeStaticAsset(String resourcePath) {
            if (resourcePath.isEmpty()) {
                return false;
            }
            for (String directory : ASSET_DIRECTORIES) {
                if (resourcePath.startsWith(directory)) {
                    return true;
                }
            }
            String name = resourcePath.substring(resourcePath.lastIndexOf('/') + 1);
            return name.contains(".");
        }

        /** 协商编码、设置头、处理 304，并写出正文。 */
        private void serveNegotiated(
                HttpServletRequest request, HttpServletResponse response,
                Resource baseResource, String servedName, boolean isHead)
                throws IOException {

            List<String> accepted = acceptedEncodings(request.getHeader("Accept-Encoding"));
            Resource body = null;
            String contentEncoding = null;
            for (String encoding : accepted) {
                if ("identity".equals(encoding)) {
                    body = baseResource;
                    contentEncoding = null;
                    break;
                }
                Resource variant = variantResource(baseResource, encoding);
                if (variant != null) {
                    body = variant;
                    contentEncoding = encoding;
                    break;
                }
            }
            if (body == null) {
                // 全部不可接受（例如 gzip;q=0, br;q=0, identity;q=0）。
                response.setStatus(HttpServletResponse.SC_NOT_ACCEPTABLE);
                response.setHeader("Vary", "Accept-Encoding");
                response.setHeader("Cache-Control", "no-store");
                return;
            }

            byte[] bytes = readAll(body);
            String etag = "\"" + sha256Hex(bytes) + "\"";

            // 版本目录由构建期对实际内容树计算 SHA256；稳定地址仍重校验。
            boolean versionedAsset = VERSIONED_ASSET.matcher(servedName).matches();
            response.setHeader("Cache-Control", versionedAsset
                    ? "public, max-age=31536000, immutable" : "no-cache");
            response.setHeader("Vary", "Accept-Encoding");
            response.setHeader("ETag", etag);
            if (contentEncoding != null) {
                response.setHeader("Content-Encoding", contentEncoding);
            }

            if (matchesIfNoneMatch(request.getHeader("If-None-Match"), etag)) {
                response.setStatus(HttpServletResponse.SC_NOT_MODIFIED);
                return;
            }

            String contentType = contentTypeFor(servedName);
            if (contentType != null) {
                response.setContentType(contentType);
            }
            response.setContentLength(bytes.length);
            if (isHead) {
                return;
            }
            response.getOutputStream().write(bytes);
        }

        private static String contentTypeFor(String name) {
            int dot = name.lastIndexOf('.');
            if (dot < 0 || dot == name.length() - 1) {
                return null;
            }
            return CONTENT_TYPES.get(name.substring(dot + 1).toLowerCase(Locale.ROOT));
        }

        /** 预压缩变体：{@code <path>.gz} / {@code <path>.br}，同样受位置约束。 */
        private static Resource variantResource(Resource base, String encoding)
                throws IOException {
            String suffix = "br".equals(encoding) ? ".br" : ".gz";
            Resource sibling = base.createRelative(base.getFilename() + suffix);
            if (sibling.exists() && sibling.isReadable()) {
                return sibling;
            }
            return null;
        }

        /**
         * 按 RFC 9110 §12.5.3 解析 Accept-Encoding，返回按**权重降序**的候选编码。
         *
         * <p>规则：
         * <ul>
         *   <li>同权重时 Brotli 优先，其次 gzip，identity 作为兜底（规格要求）；</li>
         *   <li>{@code q=0} 表示排除；未列出的内容编码不可接受，但 identity 例外：
         *       除非 {@code identity;q=0} 或 {@code *;q=0}，否则可接受；</li>
         *   <li>q 缺失按 1.0；无法解析的 q 忽略该参数（按 1.0，与 Spring MimeType 一致）；
         *       区间外按 [0,1] 边界处理；空头视为只接受 identity；</li>
         *   <li>全部不可接受时返回空列表（→ 406）。</li>
         * </ul>
         */
        public static List<String> acceptedEncodings(String header) {
            Map<String, Double> weights = new LinkedHashMap<>();
            if (header != null && !header.isBlank()) {
                for (String part : header.split(",")) {
                    String[] tokens = part.trim().split(";");
                    if (tokens.length == 0 || tokens[0].isBlank()) {
                        continue;
                    }
                    String coding = tokens[0].trim().toLowerCase(Locale.ROOT);
                    double quality = 1.0;
                    for (int i = 1; i < tokens.length; i++) {
                        String token = tokens[i].trim();
                        if (token.startsWith("q=")) {
                            quality = parseQuality(token.substring(2));
                        }
                    }
                    if ("x-gzip".equals(coding)) {
                        coding = "gzip";
                    }
                    weights.put(coding, quality);
                }
            }
            Double star = weights.get("*");
            double identity = weights.containsKey("identity")
                    ? weights.get("identity")
                    : (star != null && star == 0.0 ? 0.0 : 1.0);
            double br = weights.containsKey("br") ? weights.get("br") : (star != null ? star : 0.0);
            double gzip = weights.containsKey("gzip")
                    ? weights.get("gzip")
                    : (star != null ? star : 0.0);

            List<EncodingWeight> candidates = new ArrayList<>();
            addIfAcceptable(candidates, "br", br, 0);
            addIfAcceptable(candidates, "gzip", gzip, 1);
            addIfAcceptable(candidates, "identity", identity, 2);
            candidates.sort(Comparator
                    .comparingDouble(EncodingWeight::quality).reversed()
                    .thenComparingInt(EncodingWeight::tieRank));
            List<String> accepted = new ArrayList<>(candidates.size());
            for (EncodingWeight candidate : candidates) {
                accepted.add(candidate.coding());
            }
            return accepted;
        }

        /** q 值解析：缺失/非法按 1.0，区间外按 [0,1] 边界。 */
        private static double parseQuality(String raw) {
            String value = raw.trim();
            if (value.isEmpty() || value.startsWith("\"")) {
                return 1.0;
            }
            try {
                double quality = Double.parseDouble(value);
                if (Double.isNaN(quality)) {
                    return 1.0;
                }
                return Math.max(0.0, Math.min(1.0, quality));
            } catch (NumberFormatException invalid) {
                return 1.0;
            }
        }

        private static void addIfAcceptable(
                List<EncodingWeight> target, String coding, double quality, int tieRank) {
            if (quality > 0.0) {
                target.add(new EncodingWeight(coding, quality, tieRank));
            }
        }

        /** 候选编码及其权重；tieRank 用于同权重时的稳定排序（br &lt; gzip &lt; identity）。 */
        private record EncodingWeight(String coding, double quality, int tieRank) {
        }

        /** If-None-Match：支持 `*`、弱比较前缀与逗号列表。 */
        static boolean matchesIfNoneMatch(String header, String etag) {
            if (header == null || header.isBlank()) {
                return false;
            }
            for (String candidate : header.split(",")) {
                String value = candidate.trim();
                if ("*".equals(value)) {
                    return true;
                }
                if (value.startsWith("W/")) {
                    value = value.substring(2);
                }
                if (value.equals(etag)) {
                    return true;
                }
            }
            return false;
        }

        private static byte[] readAll(Resource resource) throws IOException {
            try (InputStream input = resource.getInputStream()) {
                return input.readAllBytes();
            }
        }

        private static String sha256Hex(byte[] bytes) {
            try {
                byte[] digest = MessageDigest.getInstance("SHA-256").digest(bytes);
                StringBuilder builder = new StringBuilder(digest.length * 2);
                for (byte value : digest) {
                    builder.append(Character.forDigit((value >> 4) & 0xF, 16));
                    builder.append(Character.forDigit(value & 0xF, 16));
                }
                return builder.toString();
            } catch (NoSuchAlgorithmException impossible) {
                throw new IllegalStateException("SHA-256 不可用", impossible);
            }
        }

        private static void writePlainText(
                HttpServletResponse response, int status, String text, boolean isHead)
                throws IOException {
            // 缺失/非法请求不得设置长期缓存，也不能回退成状态 200 的入口 HTML。
            response.setStatus(status);
            response.setHeader("Cache-Control", "no-store");
            response.setHeader("Vary", "Accept-Encoding");
            response.setContentType("text/plain;charset=UTF-8");
            if (isHead) {
                // HEAD 与对应 GET 同状态、同头，但不带正文。
                return;
            }
            byte[] body = text.getBytes(StandardCharsets.UTF_8);
            response.setContentLength(body.length);
            response.getOutputStream().write(body);
        }

        private static Map<String, String> contentTypes() {
            Map<String, String> types = new LinkedHashMap<>();
            types.put("html", "text/html;charset=UTF-8");
            types.put("js", "text/javascript;charset=UTF-8");
            types.put("mjs", "text/javascript;charset=UTF-8");
            types.put("json", "application/json;charset=UTF-8");
            types.put("css", "text/css;charset=UTF-8");
            types.put("wasm", "application/wasm");
            types.put("ttf", "font/ttf");
            types.put("otf", "font/otf");
            types.put("woff2", "font/woff2");
            types.put("png", "image/png");
            types.put("jpg", "image/jpeg");
            types.put("jpeg", "image/jpeg");
            types.put("webp", "image/webp");
            types.put("gif", "image/gif");
            types.put("ico", "image/x-icon");
            types.put("svg", "image/svg+xml");
            types.put("map", "application/json;charset=UTF-8");
            types.put("txt", "text/plain;charset=UTF-8");
            types.put("xml", "application/xml;charset=UTF-8");
            types.put("webmanifest", "application/manifest+json");
            types.put("symbols", "text/plain;charset=UTF-8");
            return types;
        }
    }
}
