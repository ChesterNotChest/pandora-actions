package com.pandora.server.tests.shared;


import com.pandora.server.controller.AdminWebConfig;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Comparator;
import java.util.zip.GZIPInputStream;
import java.util.zip.GZIPOutputStream;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;

/**
 * 管理端静态托管的真实 HTTP 语义验收。
 *
 * <p>只加载 Web 层（{@code @WebMvcTest}）并用临时目录作为产物根，
 * <b>不启动业务服务、不依赖数据库</b>。断言的是响应状态、头与正文字节，
 * 不是"配置里写了某个字符串"：
 *
 * <ul>
 *   <li>/admins 深链回退 index；缺失 JS/Wasm/字体必须 404 且不回退 HTML；</li>
 *   <li>Accept-Encoding 协商 gzip/identity、q=0 排除、全部排除时 406，
 *       Content-Encoding / 原资源 MIME / Vary 正确，解压后逐字节一致；</li>
 *   <li>稳定 URL 为 Cache-Control: no-cache + 内容 ETag，If-None-Match 命中 304
 *       且无正文；内容变化后旧 ETag 不得换回 304；不使用 immutable。</li>
 * </ul>
 *
 * <p>见 openspec/specs/standard--backend-admin-web-hosting 与
 * openspec/specs/frontend--client-entrypoints。
 */
@WebMvcTest(controllers = AdminWebConfigTest.PingController.class)
@Import(AdminWebConfig.class)
public class AdminWebConfigTest {

    private static final Path WEB_ROOT;
    private static final Path OUTSIDE_SECRET;
    private static final byte[] INDEX_BYTES;
    private static final byte[] SCRIPT_BYTES;
    private static final byte[] FONT_BYTES;
    private static final byte[] WASM_BYTES;
    private static final byte[] MUTABLE_ORIGINAL =
            "console.log('mutable-v1');\n".repeat(10).getBytes(StandardCharsets.UTF_8);
    private static final byte[] PLUS_NAME_BYTES =
            "console.log('plus-name');\n".getBytes(StandardCharsets.UTF_8);
    private static final String FONT_VERSION = "a".repeat(64);
    private static final String CODE_VERSION = "c".repeat(64);
    private static final String ENGINE_VERSION = "d".repeat(64);

    static {
        try {
            WEB_ROOT = Files.createTempDirectory("admin-web-test-");
            OUTSIDE_SECRET = WEB_ROOT.getParent().resolve("outside-secret-" + System.nanoTime() + ".txt");
            Files.writeString(OUTSIDE_SECRET, "TOP-SECRET-CONTENT", StandardCharsets.UTF_8);

            INDEX_BYTES = "<!DOCTYPE html><html><body>ADMIN-INDEX</body></html>"
                    .getBytes(StandardCharsets.UTF_8);
            SCRIPT_BYTES = "console.log('main');\n".repeat(40).getBytes(StandardCharsets.UTF_8);
            FONT_BYTES = new byte[4096];
            for (int i = 0; i < FONT_BYTES.length; i++) {
                FONT_BYTES[i] = (byte) (i % 251);
            }
            WASM_BYTES = new byte[4096];
            for (int i = 0; i < WASM_BYTES.length; i++) {
                WASM_BYTES[i] = (byte) (i % 241);
            }

            write("index.html", INDEX_BYTES);
            write("index.html.gz", gzip(INDEX_BYTES));
            write("main.dart.js", SCRIPT_BYTES);
            write("main.dart.js.gz", gzip(SCRIPT_BYTES));
            // 内容变化用例专用的可变文件：避免改写其它用例的固定样本。
            write("mutable.js", MUTABLE_ORIGINAL);
            write("mutable.js.gz", gzip(MUTABLE_ORIGINAL));
            write("assets/fonts/NotoSansSC-VF.ttf", FONT_BYTES);
            write("assets/fonts/NotoSansSC-VF.ttf.gz", gzip(FONT_BYTES));
            write("assets/fonts/web-" + FONT_VERSION + "/test/v1/font.woff2", FONT_BYTES);
            write("assets/fonts/web-" + FONT_VERSION + "/NotoSansSC.woff2", FONT_BYTES);
            write("assets/fonts/web-fake/test/v1/font.woff2", FONT_BYTES);
            write("code/" + CODE_VERSION + "/main.dart.js", SCRIPT_BYTES);
            write("code/" + CODE_VERSION + "/main.dart.js_1.part.js", SCRIPT_BYTES);
            write("canvaskit/" + ENGINE_VERSION + "/canvaskit.js", SCRIPT_BYTES);
            write("canvaskit/" + ENGINE_VERSION + "/chromium/canvaskit.wasm", WASM_BYTES);
            write("assets/fonts/MaterialIcons-Regular.otf", FONT_BYTES);
            write("icons/Icon-192.png", PLUS_NAME_BYTES);
            write("assets/private/avatar.png", PLUS_NAME_BYTES);
            write("canvaskit/canvaskit.wasm", WASM_BYTES);
            write("canvaskit/canvaskit.wasm.gz", gzip(WASM_BYTES));
            write("manifest.json", "{}".getBytes(StandardCharsets.UTF_8));
            // 文件名含 '+'：URI path 解码不得把它变成空格。
            write("assets/plus+name.js", PLUS_NAME_BYTES);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    @DynamicPropertySource
    static void adminWebLocation(DynamicPropertyRegistry registry) {
        String uri = WEB_ROOT.toUri().toString();
        registry.add("pandora.admin-web.location", () -> uri.endsWith("/") ? uri : uri + "/");
    }

    @AfterAll
    static void cleanup() throws IOException {
        Files.deleteIfExists(OUTSIDE_SECRET);
        if (Files.exists(WEB_ROOT)) {
            try (var stream = Files.walk(WEB_ROOT)) {
                stream.sorted(Comparator.reverseOrder()).forEach(path -> {
                    try {
                        Files.deleteIfExists(path);
                    } catch (IOException e) {
                        throw new UncheckedIOException(e);
                    }
                });
            }
        }
    }

    @Autowired
    private MockMvc mockMvc;

    /** 仅用于满足 @WebMvcTest 的 controller 选择要求；与静态托管无关。 */
    @RestController
    static class PingController {
        @GetMapping("/test/ping")
        String ping() {
            return "pong";
        }
    }

    @Test
    @DisplayName("内容版本字体分片长期缓存而稳定字体重校验")
    void versionedFontsAreImmutableWhileStableFontsRevalidate() throws Exception {
        for (String name : new String[] {"test/v1/font.woff2", "NotoSansSC.woff2"}) {
            MvcResult first = mockMvc.perform(get("/admins/assets/fonts/web-" + "a".repeat(64) + "/" + name))
                    .andExpect(status().isOk())
                    .andExpect(header().string("Cache-Control", "public, max-age=31536000, immutable"))
                    .andReturn();
            assertEquals("font/woff2", first.getResponse().getContentType());
            assertArrayEquals(FONT_BYTES, first.getResponse().getContentAsByteArray());
        }
        MvcResult stable = mockMvc.perform(get("/admins/assets/fonts/NotoSansSC-VF.ttf"))
                .andExpect(header().string("Cache-Control", "no-cache")).andReturn();
        mockMvc.perform(get("/admins/assets/fonts/NotoSansSC-VF.ttf")
                        .header("If-None-Match", stable.getResponse().getHeader("ETag")))
                .andExpect(status().isNotModified()).andExpect(content().bytes(new byte[0]));
        mockMvc.perform(get("/admins/assets/fonts/web-fake/test/v1/font.woff2"))
                .andExpect(header().string("Cache-Control", "no-cache"));
    }

    @Test
    @DisplayName("内容版本引擎、代码和字体全部 immutable")
    void versionedAssetsImmutable() throws Exception {
        for (String path : new String[] {
                "/admins/assets/fonts/web-" + FONT_VERSION + "/NotoSansSC.woff2",
                "/admins/code/" + CODE_VERSION + "/main.dart.js",
                "/admins/code/" + CODE_VERSION + "/main.dart.js_1.part.js",
                "/admins/canvaskit/" + ENGINE_VERSION + "/canvaskit.js",
                "/admins/canvaskit/" + ENGINE_VERSION + "/chromium/canvaskit.wasm"}) {
            mockMvc.perform(get(path)
                            .header("Accept-Encoding", "identity"))
                    .andExpect(status().isOk())
                    .andExpect(header().string(
                            "Cache-Control", "public, max-age=31536000, immutable"));
        }
    }

    @Test
    @DisplayName("版本化缺失与回滚资源真实 404 且不长期缓存")
    void versionedAssetsRollbackAndMissing() throws Exception {
        mockMvc.perform(get("/admins/code/" + "e".repeat(64) + "/old.part.js"))
                .andExpect(status().isNotFound())
                .andExpect(header().string("Cache-Control", "no-store"));
        mockMvc.perform(get("/admins/canvaskit/" + "f".repeat(64) + "/canvaskit.js"))
                .andExpect(status().isNotFound())
                .andExpect(header().string("Cache-Control", "no-store"));
        mockMvc.perform(get("/admins/index.html"))
                .andExpect(status().isOk())
                .andExpect(header().string("Cache-Control", "no-cache"));
    }

    @Test
    @DisplayName("私有图片不套用版本化 immutable")
    void versionedAssetsDoNotCachePrivateResponses() throws Exception {
        mockMvc.perform(get("/admins/assets/private/avatar.png"))
                .andExpect(status().isOk())
                .andExpect(header().string("Cache-Control", "no-cache"));
        mockMvc.perform(get("/admins/assets/private/missing.png"))
                .andExpect(status().isNotFound())
                .andExpect(header().string("Cache-Control", "no-store"));
    }

    @Test
    @DisplayName("稳定目录与图标字体不得 immutable")
    void stableDirectoriesAreNotImmutable() throws Exception {
        for (String path : new String[] {
                "/admins/assets/fonts/MaterialIcons-Regular.otf",
                "/admins/icons/Icon-192.png",
                "/admins/assets/fonts/web-fake/test/v1/font.woff2"}) {
            mockMvc.perform(get(path))
                    .andExpect(status().isOk())
                    .andExpect(header().string("Cache-Control", "no-cache"));
        }
    }

    @Test
    @DisplayName("缺失内容版本字体不长期缓存")
    void missingVersionedFontsAreNotCached() throws Exception {
        mockMvc.perform(get("/admins/assets/fonts/web-" + "b".repeat(64) + "/test/v1/missing.woff2"))
                .andExpect(status().isNotFound())
                .andExpect(header().string("Cache-Control", "no-store"));
    }

    @Test
    @DisplayName("深链回退：无扩展名客户端路由返回入口 HTML，并带稳定 URL 缓存语义")
    void deepLinkFallsBackToIndex() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/goals/archive"))
                .andExpect(status().isOk())
                .andExpect(header().string("Cache-Control", "no-cache"))
                .andExpect(header().string("Vary", "Accept-Encoding"))
                .andReturn();

        assertArrayEquals(INDEX_BYTES, result.getResponse().getContentAsByteArray());
        assertTrue(result.getResponse().getContentType().startsWith("text/html"));
        assertNotNull(result.getResponse().getHeader("ETag"));
        assertFalse(result.getResponse().getHeader("Cache-Control").contains("immutable"));
    }

    @Test
    @DisplayName("挂载根：/admins 与 /admins/ 都返回入口 HTML")
    void mountRootServesIndex() throws Exception {
        for (String path : new String[] {"/admins", "/admins/"}) {
            MvcResult result = mockMvc.perform(get(path))
                    .andExpect(status().isOk())
                    .andReturn();
            assertArrayEquals(INDEX_BYTES, result.getResponse().getContentAsByteArray());
        }
    }

    @Test
    @DisplayName("缺失静态资源：404 且不返回入口 HTML、不设长期缓存")
    void missingStaticAssetsAre404() throws Exception {
        for (String path : new String[] {
                "/admins/main.dart.js.map",
                "/admins/assets/missing.js",
                "/admins/canvaskit/missing.wasm",
                "/admins/assets/fonts/missing.ttf"}) {
            MvcResult result = mockMvc.perform(get(path))
                    .andExpect(status().isNotFound())
                    .andExpect(header().string("Cache-Control", "no-store"))
                    .andReturn();
            String body = result.getResponse().getContentAsString(StandardCharsets.UTF_8);
            assertFalse(body.contains("ADMIN-INDEX"), "缺失资源不得回退成入口 HTML：" + path);
        }
    }

    @Test
    @DisplayName("gzip 协商：Content-Encoding/原 MIME/Vary 正确，解压后逐字节一致")
    void gzipVariantIsServedWithCorrectHeaders() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "gzip"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Encoding", "gzip"))
                .andExpect(header().string("Vary", "Accept-Encoding"))
                .andReturn();

        assertTrue(result.getResponse().getContentType().startsWith("text/javascript"));
        byte[] encoded = result.getResponse().getContentAsByteArray();
        assertArrayEquals(gzip(SCRIPT_BYTES), encoded, "应按 HTTP 编码分发 .gz 正文");
        assertArrayEquals(SCRIPT_BYTES, gunzip(encoded), "解压后必须与源文件逐字节一致");
    }

    @Test
    @DisplayName("字体变体：gzip 正文解压后与源字体逐字节一致、MIME 为 font/ttf")
    void fontGzipMatchesSourceBytes() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/assets/fonts/NotoSansSC-VF.ttf")
                        .header("Accept-Encoding", "gzip"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Encoding", "gzip"))
                .andReturn();

        assertEquals("font/ttf", result.getResponse().getContentType());
        assertArrayEquals(FONT_BYTES, gunzip(result.getResponse().getContentAsByteArray()));
    }

    @Test
    @DisplayName("引擎 Wasm：gzip 正文解压后与源文件逐字节一致、MIME 为 application/wasm")
    void wasmGzipMatchesSourceBytes() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/canvaskit/canvaskit.wasm")
                        .header("Accept-Encoding", "gzip"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Encoding", "gzip"))
                .andExpect(header().string("Vary", "Accept-Encoding"))
                .andReturn();

        assertEquals("application/wasm", result.getResponse().getContentType());
        assertArrayEquals(WASM_BYTES, gunzip(result.getResponse().getContentAsByteArray()));
    }

    @Test
    @DisplayName("identity 回退：不返回压缩正文")
    void identityFallsBackToOriginal() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "identity"))
                .andExpect(status().isOk())
                .andReturn();

        assertEquals(null, result.getResponse().getHeader("Content-Encoding"));
        assertArrayEquals(SCRIPT_BYTES, result.getResponse().getContentAsByteArray());
    }

    @Test
    @DisplayName("q=0 排除 gzip：退回原始正文")
    void gzipExcludedByQualityZero() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "gzip;q=0, identity;q=1"))
                .andExpect(status().isOk())
                .andReturn();

        assertEquals(null, result.getResponse().getHeader("Content-Encoding"));
        assertArrayEquals(SCRIPT_BYTES, result.getResponse().getContentAsByteArray());
    }

    @Test
    @DisplayName("全部编码不可接受：406 且保留 Vary")
    void notAcceptableWhenEveryEncodingIsExcluded() throws Exception {
        mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "gzip;q=0, br;q=0, identity;q=0"))
                .andExpect(status().isNotAcceptable())
                .andExpect(header().string("Vary", "Accept-Encoding"));
    }

    @Test
    @DisplayName("条件请求：未变资源返回 304 且无正文，重复校验头保持一致")
    void stableAssetsRevalidateByContent() throws Exception {
        MvcResult first = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "identity"))
                .andExpect(status().isOk())
                .andReturn();
        String etag = first.getResponse().getHeader("ETag");
        assertNotNull(etag);

        MvcResult second = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "identity")
                        .header("If-None-Match", etag))
                .andExpect(status().isNotModified())
                .andExpect(header().string("ETag", etag))
                .andExpect(header().string("Cache-Control", "no-cache"))
                .andReturn();

        assertEquals(0, second.getResponse().getContentAsByteArray().length,
                "304 不得携带正文");
    }

    @Test
    @DisplayName("内容变化：即使时间戳不变，旧 ETag 也不得换回 304")
    void sameTimestampChangedContentInvalidatesEtag() throws Exception {
        MvcResult before = mockMvc.perform(get("/admins/mutable.js")
                        .header("Accept-Encoding", "identity"))
                .andExpect(status().isOk())
                .andReturn();
        String oldEtag = before.getResponse().getHeader("ETag");

        byte[] changed = "console.log('changed');\n".repeat(40).getBytes(StandardCharsets.UTF_8);
        write("mutable.js", changed);
        write("mutable.js.gz", gzip(changed));

        MvcResult after = mockMvc.perform(get("/admins/mutable.js")
                        .header("Accept-Encoding", "identity")
                        .header("If-None-Match", oldEtag))
                .andExpect(status().isOk())
                .andReturn();

        assertArrayEquals(changed, after.getResponse().getContentAsByteArray());
        assertNotEquals(oldEtag, after.getResponse().getHeader("ETag"),
                "内容变化必须得到新的表示 ETag");

        // 复原，保证与执行顺序无关。
        write("mutable.js", MUTABLE_ORIGINAL);
        write("mutable.js.gz", gzip(MUTABLE_ORIGINAL));
    }

    @Test
    @DisplayName("深链回退同样参与压缩协商")
    void fallbackResponseIsNegotiatedToo() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/system")
                        .header("Accept-Encoding", "gzip"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Encoding", "gzip"))
                .andReturn();

        assertArrayEquals(INDEX_BYTES, gunzip(result.getResponse().getContentAsByteArray()));
    }

    @Test
    @DisplayName("路径越界：不得读出产物目录之外的文件")
    void traversalOutsideRootIsRejected() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/../" + OUTSIDE_SECRET.getFileName()))
                .andReturn();

        int status = result.getResponse().getStatus();
        assertTrue(status == 400 || status == 404,
                "越界路径应被默认解析器拒绝，实际状态：" + status);
        String body = result.getResponse().getContentAsString(StandardCharsets.UTF_8);
        assertFalse(body.contains("TOP-SECRET-CONTENT"), "越界读取不得成功");
    }

    @Test
    @DisplayName("质量排序：identity 高权重时优先 identity（不是固定按 br/gzip/identity）")
    void identityWinsWhenItsQualityIsHigher() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "identity;q=1, gzip;q=0.2"))
                .andExpect(status().isOk())
                .andReturn();

        assertEquals(null, result.getResponse().getHeader("Content-Encoding"));
        assertArrayEquals(SCRIPT_BYTES, result.getResponse().getContentAsByteArray());
    }

    @Test
    @DisplayName("质量排序：gzip 权重更高时优先 gzip")
    void gzipWinsWhenItsQualityIsHigher() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/main.dart.js")
                        .header("Accept-Encoding", "gzip;q=0.9, identity;q=0.1"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Encoding", "gzip"))
                .andReturn();

        assertArrayEquals(SCRIPT_BYTES, gunzip(result.getResponse().getContentAsByteArray()));
    }

    @Test
    @DisplayName("Accept-Encoding 解析：按 q 降序，同 q 才 br 优先，q=0/非法/越界有明确结果")
    void acceptedEncodingsFollowQualityOrder() {
        assertEquals(
                java.util.List.of("identity", "gzip"),
                AdminWebConfig.AdminWebRequestHandler.acceptedEncodings(
                        "gzip;q=0.2, identity;q=0.9"),
                "q 高的编码必须排在前面");
        assertEquals(
                java.util.List.of("br", "gzip", "identity"),
                AdminWebConfig.AdminWebRequestHandler.acceptedEncodings(
                        "gzip;q=0.5, br;q=0.5, identity;q=0.1"),
                "只有同权重时才 br 先于 gzip");
        assertEquals(
                java.util.List.of("identity", "br", "gzip"),
                AdminWebConfig.AdminWebRequestHandler.acceptedEncodings(
                        "gzip;q=0.5, br;q=0.5"),
                "未列出的 identity 按 RFC 默认可接受（q=1），应排在 0.5 之前");
        assertEquals(
                java.util.List.of("gzip", "identity"),
                AdminWebConfig.AdminWebRequestHandler.acceptedEncodings(
                        "gzip;q=abc, identity;q=2"),
                "非法 q 按 1.0，越界 q 收敛到 1.0，同 q 时 gzip 先于 identity");
        assertEquals(
                java.util.List.of("identity"),
                AdminWebConfig.AdminWebRequestHandler.acceptedEncodings("gzip;q=0"),
                "q=0 必须被排除");
        assertEquals(
                java.util.List.of("identity"),
                AdminWebConfig.AdminWebRequestHandler.acceptedEncodings(null),
                "空头只接受 identity");
    }

    @Test
    @DisplayName("URI path 解码：文件名中的 '+' 不会被当成空格")
    void plusInPathIsPreserved() throws Exception {
        MvcResult result = mockMvc.perform(get("/admins/assets/plus+name.js")
                        .header("Accept-Encoding", "identity"))
                .andExpect(status().isOk())
                .andReturn();

        assertArrayEquals(PLUS_NAME_BYTES, result.getResponse().getContentAsByteArray());
    }

    @Test
    @DisplayName("非法百分号编码：返回 400，不得 500")
    void invalidPercentEncodingIsBadRequest() throws Exception {
        // MockMvc 的 URI 构建器会先拒绝非法编码，因此直接喂原始 requestURI 给处理器，
        // 验证真实 servlet 请求下的错误路径（不是绕过解析器：仍走同一 handleRequest）。
        AdminWebConfig.AdminWebRequestHandler handler =
                new AdminWebConfig.AdminWebRequestHandler(
                        new org.springframework.core.io.DefaultResourceLoader()
                                .getResource(WEB_ROOT.toUri().toString()));
        org.springframework.mock.web.MockHttpServletRequest request =
                new org.springframework.mock.web.MockHttpServletRequest(
                        "GET", "/admins/assets/%zz.js");
        request.setRequestURI("/admins/assets/%zz.js");
        org.springframework.mock.web.MockHttpServletResponse response =
                new org.springframework.mock.web.MockHttpServletResponse();

        handler.handleRequest(request, response);

        assertEquals(400, response.getStatus(), "非法编码不得导致 500");
        assertEquals("no-store", response.getHeader("Cache-Control"));
    }

    @Test
    @DisplayName("只允许 GET/HEAD：其它方法 405 并声明 Allow")
    void postIsMethodNotAllowed() throws Exception {
        mockMvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders
                        .post("/admins/main.dart.js"))
                .andExpect(status().isMethodNotAllowed())
                .andExpect(header().string("Allow", "GET, HEAD"));
    }

    @Test
    @DisplayName("HEAD：状态与头同 GET，但不返回正文（含 404 情形）")
    void headHasNoBody() throws Exception {
        MvcResult ok = mockMvc.perform(org.springframework.test.web.servlet.request
                        .MockMvcRequestBuilders.head("/admins/main.dart.js")
                        .header("Accept-Encoding", "identity"))
                .andExpect(status().isOk())
                .andExpect(header().exists("ETag"))
                .andReturn();
        assertEquals(0, ok.getResponse().getContentAsByteArray().length, "HEAD 不得返回正文");

        MvcResult missing = mockMvc.perform(org.springframework.test.web.servlet.request
                        .MockMvcRequestBuilders.head("/admins/assets/missing.js"))
                .andExpect(status().isNotFound())
                .andReturn();
        assertEquals(0, missing.getResponse().getContentAsByteArray().length,
                "HEAD 404 也不得返回正文");
    }

    private static void write(String relative, byte[] bytes) throws IOException {
        Path target = WEB_ROOT.resolve(relative);
        Files.createDirectories(target.getParent());
        Files.write(target, bytes);
    }

    private static byte[] gzip(byte[] bytes) throws IOException {
        ByteArrayOutputStream buffer = new ByteArrayOutputStream();
        try (GZIPOutputStream gzip = new GZIPOutputStream(buffer)) {
            gzip.write(bytes);
        }
        return buffer.toByteArray();
    }

    private static byte[] gunzip(byte[] bytes) throws IOException {
        try (GZIPInputStream gzip = new GZIPInputStream(
                new java.io.ByteArrayInputStream(bytes))) {
            return gzip.readAllBytes();
        }
    }
}
