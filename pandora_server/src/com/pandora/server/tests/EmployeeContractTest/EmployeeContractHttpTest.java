package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractRecognition;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractStatus;
import com.pandora.server.services.EmployeeContractService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ai.OpenAiCompatibleModelClient;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.sun.net.httpserver.HttpServer;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Base64;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Consumer;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTimeoutPreemptively;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.asyncDispatch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.request;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 劳动合同 HTTP：管理员专属、真实上传凭据、异步附件下载与提醒。
 *
 * <p>下载控制器返回 {@link org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody}，
 * 必须先等 {@code asyncStarted} 再 {@code asyncDispatch}，并比较本次上传的原字节，
 * 不能重新生成 PDF 当预期。测试对象存储只存在于测试装配，不使用本地生产回退。
 */
@SpringBootTest(properties = {
        "pandora.employee-contract.upload-signing-key="
                + EmployeeContractHttpTest.SIGNING_KEY
})
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import({ModuleTestConfiguration.class, EmployeeContractTestOss.Configuration.class,
        EmployeeContractHttpTest.RecognitionConfiguration.class})
public class EmployeeContractHttpTest {

    static final String SIGNING_KEY = "0123456789abcdef0123456789abcdef";
    static final AdjustableClock TEST_CLOCK = new AdjustableClock(Instant.now());
    static final JsonMapper MODEL_JSON = JsonMapper.builder().build();
    static final String JPEG_DATA_PREFIX = "data:image/jpeg;base64,";

    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper json;
    @Autowired
    ModuleTestConfiguration.TestUsers users;
    @Autowired
    OssStorage storage;
    @Autowired
    OssStorageProperties ossProperties;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    EmployeeContractService contracts;
    @Autowired
    FakeModelClient fakeModel;

    @BeforeEach
    void resetTestDoubles() {
        TEST_CLOCK.set(Instant.now());
        fakeModel.reset();
    }

    @AfterEach
    void cleanupNonTransactionalFixtures() {
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            users.cleanupDatabase();
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class RecognitionConfiguration {
        @Bean
        @Primary
        Clock employeeContractHttpClock() {
            return TEST_CLOCK;
        }

        @Bean
        @Primary
        FakeModelClient fakeModelClient() {
            return new FakeModelClient();
        }
    }

    static final class FakeModelClient extends OpenAiCompatibleModelClient {
        String response;
        BusinessException failure;
        Runnable onComplete;
        boolean configured = true;
        String lastSystemPrompt;
        String lastUserPrompt;
        List<String> lastImageDataUrls = List.of();
        Duration lastTimeout;
        int callCount;

        FakeModelClient() {
            super("", "", "", 1, "none", 1, 1);
        }

        void reset() {
            response = null;
            failure = null;
            onComplete = null;
            configured = true;
            lastSystemPrompt = null;
            lastUserPrompt = null;
            lastImageDataUrls = List.of();
            lastTimeout = null;
            callCount = 0;
        }

        @Override
        public boolean configured() {
            return configured;
        }

        @Override
        public List<String> missingConfiguration() {
            return configured ? List.of() : List.of("AI_BASE_URL", "AI_API_KEY", "AI_MODEL");
        }

        @Override
        public String completeJson(String systemPrompt, String userPrompt, String schemaName,
                                   String schemaJson, Duration timeout) {
            callCount++;
            lastSystemPrompt = systemPrompt;
            lastUserPrompt = userPrompt;
            lastTimeout = timeout;
            if (onComplete != null) {
                onComplete.run();
            }
            if (failure != null) {
                throw failure;
            }
            if (response == null) {
                throw ApiErrors.upstreamFailed("模型替身未配置响应");
            }
            return response;
        }

        @Override
        public String completeJsonWithImages(String systemPrompt, String userPrompt,
                                             List<String> imageDataUrls, String schemaName,
                                             String schemaJson, Duration timeout) {
            callCount++;
            lastSystemPrompt = systemPrompt;
            lastUserPrompt = userPrompt;
            lastImageDataUrls = List.copyOf(imageDataUrls);
            lastTimeout = timeout;
            if (onComplete != null) {
                onComplete.run();
            }
            if (!configured) {
                return super.completeJsonWithImages(systemPrompt, userPrompt, imageDataUrls,
                        schemaName, schemaJson, timeout);
            }
            if (failure != null) {
                throw failure;
            }
            if (response == null) {
                throw ApiErrors.upstreamFailed("模型替身未配置响应");
            }
            return response;
        }
    }

    static final class AdjustableClock extends Clock {
        private volatile Instant current;

        AdjustableClock(Instant current) {
            this.current = current;
        }

        void set(Instant instant) {
            this.current = instant;
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return new Clock() {
                @Override
                public ZoneId getZone() {
                    return zone;
                }

                @Override
                public Clock withZone(ZoneId next) {
                    return this;
                }

                @Override
                public Instant instant() {
                    return current;
                }
            };
        }

        @Override
        public Instant instant() {
            return current;
        }
    }

    static final class SteppingClock extends Clock {
        private Instant current;
        private final Duration step;

        SteppingClock(Instant start, Duration step) {
            this.current = start;
            this.step = step;
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            Instant value = current;
            current = current.plus(step);
            return value;
        }
    }

    static final class ModelServer implements AutoCloseable {
        final HttpServer server;
        final ExecutorService executor;
        final List<JsonNode> requests = new CopyOnWriteArrayList<>();
        volatile int status = 200;
        volatile String body = "";
        volatile Consumer<JsonNode> onRequest;

        ModelServer() throws IOException {
            server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
            executor = Executors.newCachedThreadPool(runnable -> {
                Thread thread = new Thread(runnable, "contract-model-http");
                thread.setDaemon(true);
                return thread;
            });
            server.setExecutor(executor);
            server.createContext("/v1/chat/completions", exchange -> {
                try {
                    byte[] requestBytes = exchange.getRequestBody().readAllBytes();
                    JsonNode request = MODEL_JSON.readTree(requestBytes);
                    requests.add(request);
                    Consumer<JsonNode> hook = onRequest;
                    if (hook != null) {
                        hook.accept(request);
                    }
                    byte[] responseBytes = body.getBytes(StandardCharsets.UTF_8);
                    exchange.getResponseHeaders().add("Content-Type", "application/json");
                    exchange.sendResponseHeaders(status,
                            responseBytes.length == 0 ? -1 : responseBytes.length);
                    try (OutputStream out = exchange.getResponseBody()) {
                        if (responseBytes.length > 0) {
                            out.write(responseBytes);
                        }
                    }
                } catch (Exception ignored) {
                    // 客户端超时或测试关闭服务器
                } finally {
                    exchange.close();
                }
            });
            server.start();
        }

        String baseUrl() {
            return "http://127.0.0.1:" + server.getAddress().getPort() + "/v1";
        }

        @Override
        public void close() {
            server.stop(0);
            executor.shutdownNow();
        }
    }

    private static String chatResponse(String content, String finishReason) {
        Map<String, Object> response = Map.of(
                "choices", List.of(Map.of(
                        "finish_reason", finishReason,
                        "message", Map.of("content", content))));
        return MODEL_JSON.writeValueAsString(response);
    }

    private static String validRecognitionResponse() {
        return """
                {"idCard":"110101199504160111","name":"林知远","phone":"13800001001",
                 "startsOn":"2027-01-01","endsOn":"2029-12-31","salary":"8500"}
                """;
    }

    private static byte[] coloredPagesPdf() throws Exception {
        try (PDDocument document = new PDDocument()) {
            addFilledPage(document, PDRectangle.A4, Color.RED);
            document.addPage(new PDPage(PDRectangle.A4));
            addFilledPage(document, new PDRectangle(PDRectangle.A4.getHeight(),
                    PDRectangle.A4.getWidth()), Color.BLUE);
            addFilledPage(document, new PDRectangle(2400f, 1200f), Color.GREEN);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            document.save(out);
            return out.toByteArray();
        }
    }

    private static void addFilledPage(PDDocument document, PDRectangle size, Color color)
            throws IOException {
        PDPage page = new PDPage(size);
        document.addPage(page);
        try (PDPageContentStream content = new PDPageContentStream(document, page)) {
            content.setNonStrokingColor(color);
            content.addRect(0, 0, size.getWidth(), size.getHeight());
            content.fill();
        }
    }

    private static JsonNode userContent(JsonNode request) {
        for (JsonNode message : request.path("messages")) {
            if ("user".equals(message.path("role").asText())) {
                return message.path("content");
            }
        }
        throw new AssertionError("missing user message in model request");
    }

    private static List<String> pageImageUrls(JsonNode request) {
        JsonNode content = userContent(request);
        List<String> urls = new ArrayList<>();
        for (JsonNode block : content) {
            if ("image_url".equals(block.path("type").asText())) {
                urls.add(block.path("image_url").path("url").asText());
            }
        }
        return urls;
    }

    private static List<BufferedImage> pageImages(JsonNode request) throws IOException {
        List<BufferedImage> images = new ArrayList<>();
        for (String url : pageImageUrls(request)) {
            images.add(decodeJpegDataUrl(url));
        }
        return images;
    }

    private static BufferedImage decodeJpegDataUrl(String url) throws IOException {
        assertTrue(url.startsWith(JPEG_DATA_PREFIX), "expected JPEG data URL");
        byte[] jpeg = Base64.getDecoder().decode(url.substring(JPEG_DATA_PREFIX.length()));
        BufferedImage image = ImageIO.read(new ByteArrayInputStream(jpeg));
        assertTrue(image != null, "data URL is not a valid JPEG image");
        return image;
    }

    private static void assertPageImagesAndTextPrompt(JsonNode request, int expectedPages)
            throws IOException {
        JsonNode content = userContent(request);
        assertTrue(content.isArray(), "user content must be an array");
        assertEquals(expectedPages + 1, content.size());
        for (int i = 0; i < expectedPages; i++) {
            JsonNode block = content.get(i);
            assertEquals("image_url", block.path("type").asText());
            String url = block.path("image_url").path("url").asText();
            assertFalse(url.contains("http://") || url.contains("https://"));
            decodeJpegDataUrl(url);
        }
        JsonNode text = content.get(expectedPages);
        assertEquals("text", text.path("type").asText());
        assertFalse(text.path("text").asText().isBlank());
        assertTrue(text.path("text").asText().contains("JSON"));
        for (JsonNode block : content) {
            assertFalse("file".equals(block.path("type").asText()));
        }
    }

    private static void assertA4Portrait(BufferedImage image) {
        assertTrue(Math.abs(image.getWidth() - 1240) <= 3,
                "A4 width expected ~1240, actual=" + image.getWidth());
        assertTrue(Math.abs(image.getHeight() - 1754) <= 3,
                "A4 height expected ~1754, actual=" + image.getHeight());
    }

    private static void assertA4Landscape(BufferedImage image) {
        assertTrue(Math.abs(image.getWidth() - 1754) <= 3,
                "landscape width expected ~1754, actual=" + image.getWidth());
        assertTrue(Math.abs(image.getHeight() - 1240) <= 3,
                "landscape height expected ~1240, actual=" + image.getHeight());
    }

    private static void assertWhitePage(BufferedImage image) {
        int rgb = image.getRGB(image.getWidth() / 2, image.getHeight() / 2);
        int red = (rgb >> 16) & 0xff;
        int green = (rgb >> 8) & 0xff;
        int blue = rgb & 0xff;
        assertTrue(red > 240 && green > 240 && blue > 240,
                "blank page should be white: " + red + "," + green + "," + blue);
    }

    private static void assertDominantColor(BufferedImage image, boolean red, boolean green,
                                            boolean blue) {
        int rgb = image.getRGB(image.getWidth() / 2, image.getHeight() / 2);
        int r = (rgb >> 16) & 0xff;
        int g = (rgb >> 8) & 0xff;
        int b = rgb & 0xff;
        if (red) {
            assertTrue(r > 200 && g < 80 && b < 80,
                    "expected red page: " + r + "," + g + "," + b);
        } else if (green) {
            assertTrue(g > 200 && r < 80 && b < 80,
                    "expected green page: " + r + "," + g + "," + b);
        } else if (blue) {
            assertTrue(b > 200 && r < 80 && g < 80,
                    "expected blue page: " + r + "," + g + "," + b);
        }
    }

    private static byte[] pdf(int pages) throws Exception {
        try (PDDocument document = new PDDocument()) {
            for (int i = 0; i < pages; i++) {
                document.addPage(new PDPage());
            }
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            document.save(out);
            return out.toByteArray();
        }
    }

    private String upload(long userId, String token, byte[] content, String fileName)
            throws Exception {
        MvcResult result = mvc.perform(multipart("/api/users/%d/employee-contract-uploads"
                        .formatted(userId))
                        .file(new MockMultipartFile("file", fileName, "application/pdf", content))
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode data = json.readTree(result.getResponse().getContentAsString()).path("data");
        String receipt = data.path("uploadReceipt").asText();
        assertFalse(receipt.isBlank());
        assertEquals(content.length, data.path("size").asLong());
        return receipt;
    }

    private JsonNode create(long userId, String token, String contractNo, String termType,
                            LocalDate signedOn, LocalDate startsOn, LocalDate endsOn,
                            String receipt) throws Exception {
        return create(userId, token, contractNo, termType, signedOn, startsOn, endsOn, receipt,
                "12000");
    }

    private JsonNode create(long userId, String token, String contractNo, String termType,
                            LocalDate signedOn, LocalDate startsOn, LocalDate endsOn,
                            String receipt, String salary) throws Exception {
        String body = json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                contractNo, termType, signedOn, startsOn, endsOn, salary, receipt));
        MvcResult result = mvc.perform(post("/api/users/%d/employee-contracts".formatted(userId))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isOk())
                .andReturn();
        String raw = result.getResponse().getContentAsString();
        assertFalse(raw.contains("objectKey"));
        assertFalse(raw.contains(receipt));
        assertFalse(raw.contains("uploadReceipt"));
        return json.readTree(raw).path("data");
    }

    private MvcResult download(long userId, String token, long contractId) throws Exception {
        MvcResult started = mvc.perform(get("/api/users/%d/employee-contracts/%d/attachment"
                        .formatted(userId, contractId))
                        .header("Authorization", token))
                .andExpect(request().asyncStarted())
                .andReturn();
        return mvc.perform(asyncDispatch(started))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.APPLICATION_PDF))
                .andReturn();
    }

    private static String encodedFileName(String headerValue) {
        int marker = headerValue.indexOf("filename*=UTF-8''");
        if (marker < 0) {
            throw new AssertionError("Content-Disposition lacks UTF-8 filename: " + headerValue);
        }
        String value = headerValue.substring(marker + "filename*=UTF-8''".length());
        int end = value.indexOf(';');
        if (end >= 0) {
            value = value.substring(0, end);
        }
        return URLDecoder.decode(value, StandardCharsets.UTF_8);
    }

    @Test
    @DisplayName("上传准入与提交前提")
    void uploadAndCreate() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);

        byte[] valid = pdf(1);
        mvc.perform(multipart("/api/users/%d/employee-contract-uploads".formatted(admin.id()))
                        .file(new MockMultipartFile("file", "fake.pdf", "application/pdf",
                                "not a pdf".getBytes(StandardCharsets.UTF_8)))
                        .header("Authorization", token))
                .andExpect(status().isBadRequest());
        mvc.perform(multipart("/api/users/%d/employee-contract-uploads".formatted(admin.id()))
                        .header("Authorization", token))
                .andExpect(status().isBadRequest());

        String receipt = upload(admin.id(), token, valid, "original-name.pdf");
        String body = json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                "HT/2026:001", "FIXED", LocalDate.of(2026, 1, 1),
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 12, 31), "12000", receipt));
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isOk());

        // 过期凭据：同一持久密钥、同一对象存储，但签发时钟已超过有效期。
        EmployeeContractAttachments expiredSigner = new EmployeeContractAttachments(storage,
                ossProperties, Clock.fixed(Instant.parse("2026-01-01T00:00:00Z"), ZoneOffset.UTC),
                SIGNING_KEY, Duration.ofHours(1));
        EmployeeContractAttachments.Receipt expired = expiredSigner.upload(admin.id(), admin.id(),
                new MockMultipartFile("file", "expired.pdf", "application/pdf", pdf(1)));
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                                "EXPIRED", "FIXED", LocalDate.of(2030, 1, 1),
                                LocalDate.of(2030, 1, 1), LocalDate.of(2030, 12, 31),
                                "12000", expired.token()))))
                .andExpect(status().isBadRequest());

        // 单管理员约束下不创建第二个管理员行；用同一管理员请求携带为另一
        // 操作者签发的有效凭据，仍验证凭据的操作者绑定不可绕过。
        long foreignActor = admin.id() + 1;
        EmployeeContractAttachments foreignSigner = new EmployeeContractAttachments(
                storage, ossProperties, Clock.systemUTC(), SIGNING_KEY, Duration.ofHours(1));
        EmployeeContractAttachments.Receipt foreign = foreignSigner.upload(
                foreignActor, admin.id(),
                new MockMultipartFile("file", "foreign.pdf", "application/pdf", pdf(1)));
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                                "OTHER-ACTOR", "FIXED", LocalDate.of(2031, 1, 1),
                                LocalDate.of(2031, 1, 1), LocalDate.of(2031, 12, 31),
                                "12000", foreign.token()))))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(employee.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                                "OTHER-TARGET", "FIXED", LocalDate.of(2031, 1, 1),
                                LocalDate.of(2031, 1, 1), LocalDate.of(2031, 12, 31), "12000",
                                receipt))))
                .andExpect(status().isBadRequest());
        // 任意客户端对象字段不参与入库；契约只接受签名凭据内的对象。
        String freshReceipt = upload(admin.id(), token, pdf(1), "arbitrary.pdf");
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"contractNo":"ARBITRARY","termType":"FIXED",
                                 "signedOn":"2031-01-01","startsOn":"2031-01-01",
                                 "endsOn":"2031-12-31","salary":"12000","uploadReceipt":"%s",
                                 "attachmentObjectKey":"contract-test/employee-contracts/1/x.pdf"}
                                """.formatted(freshReceipt)))
                .andExpect(status().isOk());
        assertEquals(2, json.readTree(mvc.perform(get("/api/users/%d/employee-contracts"
                                .formatted(admin.id()))
                        .header("Authorization", token))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString())
                .path("data").path("total").asInt());
    }

    @Test
    @DisplayName("历史下载命名与内容")
    void historicalDownloadNameAndBytes() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);

        byte[] firstBytes = pdf(1);
        byte[] secondBytes = pdf(2);
        assertFalse(java.util.Arrays.equals(firstBytes, secondBytes));
        String firstNo = "HT/2026:001";
        String secondNo = "合同/续签:002";
        String firstReceipt = upload(admin.id(), token, firstBytes, "temp-one.pdf");
        JsonNode first = create(admin.id(), token, firstNo, "FIXED",
                LocalDate.of(2025, 1, 1), LocalDate.of(2025, 1, 1),
                LocalDate.of(2025, 12, 31), firstReceipt);
        String secondReceipt = upload(admin.id(), token, secondBytes, "temp-two.pdf");
        JsonNode second = create(admin.id(), token, secondNo, "FIXED",
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 1, 1),
                LocalDate.of(2026, 12, 31), secondReceipt);

        String firstName = EmployeeContractStatus.safePdfFileName(firstNo);
        String secondName = EmployeeContractStatus.safePdfFileName(secondNo);
        assertEquals(firstName, first.path("attachmentName").asText());
        assertEquals(secondName, second.path("attachmentName").asText());

        MvcResult secondDownload = download(admin.id(), token, second.path("contractId").asLong());
        String secondHeader = secondDownload.getResponse().getHeader("Content-Disposition");
        assertTrue(secondHeader.contains("filename*=UTF-8''"), secondHeader);
        assertEquals(secondName, encodedFileName(secondHeader));
        assertFalse(secondHeader.contains("\r"));
        assertFalse(secondHeader.contains("\n"));
        assertEquals("nosniff", secondDownload.getResponse().getHeader("X-Content-Type-Options"));
        assertTrue(secondDownload.getResponse().getHeader("Cache-Control").contains("no-store"));
        assertArrayEquals(secondBytes,
                secondDownload.getResponse().getContentAsByteArray());

        MvcResult firstDownload = download(admin.id(), token, first.path("contractId").asLong());
        assertEquals(firstName, encodedFileName(
                firstDownload.getResponse().getHeader("Content-Disposition")));
        assertArrayEquals(firstBytes, firstDownload.getResponse().getContentAsByteArray());

        // 刷新列表后名称仍由服务端合同编号派生，不使用上传临时文件名。
        MvcResult page = mvc.perform(get("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andReturn();
        String pageBody = page.getResponse().getContentAsString();
        assertTrue(pageBody.contains(secondName));
        assertFalse(pageBody.contains("temp-two.pdf"));
        assertFalse(pageBody.contains("temp-one.pdf"));
        assertFalse(pageBody.contains("objectKey"));
    }

    @Test
    @DisplayName("劳动合同五职位矩阵")
    void roleMatrix() throws Exception {
        var admin = users.create(Role.ADMIN);
        String adminToken = users.authorization(admin);
        Map<Role, UserFact> roleUsers = new EnumMap<>(Role.class);
        Map<Role, Long> contractIds = new EnumMap<>(Role.class);

        // 管理员为每个职位建立一份合同；非管理员仍不得通过任何入口读取或操作。
        for (Role role : Role.values()) {
            var user = role == Role.ADMIN ? admin : users.create(role);
            roleUsers.put(role, user);
            String receipt = upload(user.id(), adminToken, pdf(1), role + ".pdf");
            JsonNode created = create(user.id(), adminToken, "ROLE-" + role, "FIXED",
                    LocalDate.of(2030, 1, 1), LocalDate.of(2030, 1, 1),
                    LocalDate.of(2030, 12, 31), receipt);
            contractIds.put(role, created.path("contractId").asLong());
        }

        var outsider = users.create(Role.EMPLOYEE);
        String outsiderToken = users.authorization(outsider);
        for (Role role : Role.values()) {
            var user = roleUsers.get(role);
            String token = users.authorization(user);
            long contractId = contractIds.get(role);
            boolean isAdmin = role == Role.ADMIN;
            String contractNo = "ROLE-" + role;

            int expected = isAdmin ? 200 : 403;
            mvc.perform(get("/api/users/%d/employee-contracts".formatted(user.id()))
                            .header("Authorization", token))
                    .andExpect(status().is(expected));
            MvcResult detail = mvc.perform(get("/api/users/%d/employee-contracts/%d"
                            .formatted(user.id(), contractId))
                            .header("Authorization", token))
                    .andExpect(status().is(expected))
                    .andReturn();
            if (!isAdmin) {
                String body = detail.getResponse().getContentAsString();
                assertFalse(body.contains(contractNo));
                assertFalse(body.contains("ROLE-"));
                assertFalse(body.contains("attachment"));
            }
            mvc.perform(multipart("/api/users/%d/employee-contract-uploads"
                            .formatted(user.id()))
                            .file(new MockMultipartFile("file", "role.pdf", "application/pdf",
                                    pdf(1)))
                            .header("Authorization", token))
                    .andExpect(status().is(expected));
            mvc.perform(post("/api/users/%d/employee-contracts/%d/disable"
                            .formatted(user.id(), contractId))
                            .header("Authorization", token))
                    .andExpect(status().is(expected));
            mvc.perform(post("/api/employee-contracts/expiry-reminders/query")
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"userIds\":[%d]}".formatted(user.id())))
                    .andExpect(status().is(expected));

            if (isAdmin) {
                String receipt = upload(user.id(), token, pdf(1), "role-create.pdf");
                create(user.id(), token, "ROLE-" + role + "-NEW", "FIXED",
                        LocalDate.of(2031, 1, 1), LocalDate.of(2031, 1, 1),
                        LocalDate.of(2031, 12, 31), receipt);
                MvcResult download = download(user.id(), token, contractId);
                assertTrue(download.getResponse().getContentAsByteArray().length > 0);
            } else {
                mvc.perform(post("/api/users/%d/employee-contracts".formatted(user.id()))
                                .header("Authorization", token)
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(json.writeValueAsString(
                                        new EmployeeContractDtos.CreateRequest(
                                                "ROLE-" + role + "-DENIED", "FIXED",
                                                LocalDate.of(2031, 1, 1),
                                                LocalDate.of(2031, 1, 1),
                                                LocalDate.of(2031, 12, 31),
                                                "12000", "forbidden-receipt"))))
                        .andExpect(status().isForbidden());
                mvc.perform(get("/api/users/%d/employee-contracts/%d/attachment"
                                .formatted(user.id(), contractId))
                                .header("Authorization", token))
                        .andExpect(status().isForbidden());
                // 本人合同、创始人客户能力、其他员工都不得扩大 ectr。
                mvc.perform(get("/api/users/%d/employee-contracts/%d/attachment"
                                .formatted(user.id(), contractId))
                                .header("Authorization", outsiderToken))
                        .andExpect(status().isForbidden());
            }
        }

        // 已授权管理员也不能把合同读成另一员工的合同。
        mvc.perform(get("/api/users/%d/employee-contracts/%d"
                        .formatted(outsider.id(), contractIds.get(Role.ADMIN)))
                        .header("Authorization", adminToken))
                .andExpect(status().isNotFound());

        // 管理员可读取指定员工合同；合同归属核验不因 ectr 管理员资格而放宽。
        JsonNode adminDetail = json.readTree(mvc.perform(get("/api/users/%d/employee-contracts/%d"
                                .formatted(admin.id(), contractIds.get(Role.ADMIN)))
                        .header("Authorization", adminToken))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString())
                .path("data");
        assertEquals(contractIds.get(Role.ADMIN).longValue(),
                adminDetail.path("contractId").asLong());
        assertEquals("ROLE-ADMIN", adminDetail.path("contractNo").asText());
        assertTrue(adminDetail.path("downloadPath").asText().startsWith("/api/users/"));
    }

    @Test
    @DisplayName("非管理员全部入口拒绝且不泄露存在性")
    void nonAdminRejected() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        String adminToken = users.authorization(admin);
        String receipt = upload(employee.id(), adminToken, pdf(1), "private.pdf");
        JsonNode created = create(employee.id(), adminToken, "PRIVATE-001", "FIXED",
                LocalDate.of(2032, 1, 1), LocalDate.of(2032, 1, 1),
                LocalDate.of(2032, 12, 31), receipt);
        long contractId = created.path("contractId").asLong();

        for (String token : new String[]{users.authorization(employee),
                users.authorization(founder)}) {
            mvc.perform(get("/api/users/%d/employee-contracts".formatted(employee.id()))
                            .header("Authorization", token))
                    .andExpect(status().isForbidden());
            MvcResult detail = mvc.perform(get("/api/users/%d/employee-contracts/%d"
                            .formatted(employee.id(), contractId))
                            .header("Authorization", token))
                    .andExpect(status().isForbidden())
                    .andReturn();
            assertFalse(detail.getResponse().getContentAsString().contains("PRIVATE-001"));
            mvc.perform(get("/api/users/%d/employee-contracts/%d/attachment"
                            .formatted(employee.id(), contractId))
                            .header("Authorization", token))
                    .andExpect(status().isForbidden());
            mvc.perform(post("/api/employee-contracts/expiry-reminders/query")
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"userIds\":[%d]}".formatted(employee.id())))
                    .andExpect(status().isForbidden());
        }
    }

    @Test
    @DisplayName("劳动合同列表超大页码返回结构化 400 且合同数据不变")
    void oversizedPageRejected() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        String receipt = upload(admin.id(), token, pdf(1), "oversized-page.pdf");
        JsonNode contract = create(admin.id(), token, "OVER-" + java.util.UUID.randomUUID().toString().substring(0, 8),
                "FIXED", LocalDate.of(2030, 1, 1), LocalDate.of(2030, 1, 1),
                LocalDate.of(2030, 12, 31), receipt);
        long contractId = contract.path("contractId").asLong();
        long contractsBefore = jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Long.class, admin.id());
        Map<String, Object> rowBefore = jdbc.queryForMap(
                "select * from employee_contract where contract_id=?", contractId);

        var result = mvc.perform(get("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .param("page", "2147483647").param("size", "20"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.page").exists())
                .andReturn();
        String body = result.getResponse().getContentAsString();
        assertFalse(body.contains("Exception"));
        assertFalse(body.contains("stacktrace"));
        assertFalse(body.contains("SQL"));
        assertEquals(contractsBefore, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Long.class, admin.id()));
        assertEquals(rowBefore, jdbc.queryForMap(
                "select * from employee_contract where contract_id=?", contractId));
    }

    @Test
    @DisplayName("缺失/错名与重复/多余文件部分在认证后被拒绝且不写入")
    void duplicateAndMultipleFilePartsRejected() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String adminToken = users.authorization(admin);
        String employeeToken = users.authorization(employee);
        String invalidToken = "Bearer unknown-token";
        String url = "/api/users/%d/employee-contract-uploads".formatted(admin.id());

        var memoryStorage = (EmployeeContractTestOss.MemoryOssStorage) storage;
        int objectsBefore = memoryStorage.size();
        int contractsBefore = jdbc.queryForObject(
                "SELECT COUNT(*) FROM employee_contract", Long.class).intValue();
        int auditsBefore = jdbc.queryForObject(
                "SELECT COUNT(*) FROM business_audit_log WHERE action_code='EMPLOYEE_CONTRACT_UPLOAD'",
                Long.class).intValue();

        // 缺失 file：绑定阶段失败，400，字段级错误。
        mvc.perform(multipart(url).header("Authorization", adminToken))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        // 错误字段名：仅有 other 文件部分，绑定阶段失败。
        mvc.perform(multipart(url)
                        .file(new MockMultipartFile("other", "x.pdf", "application/pdf", pdf(1)))
                        .header("Authorization", adminToken))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        // 重复同名 file：认证通过后、进入服务前以 400 拒绝。
        String rejected = mvc.perform(multipart(url)
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdf(1)))
                        .file(new MockMultipartFile("file", "b.pdf", "application/pdf", pdf(1)))
                        .header("Authorization", adminToken))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file")
                        .value("仅支持上传单个 file 文件部分"))
                .andReturn().getResponse().getContentAsString();
        assertFalse(rejected.contains("uploadReceipt"));
        assertFalse(rejected.contains("contract-test/"));

        // file + 额外文件字段：同样在认证后被拒绝。
        mvc.perform(multipart(url)
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdf(1)))
                        .file(new MockMultipartFile("extra", "b.pdf", "application/pdf", pdf(1)))
                        .header("Authorization", adminToken))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        // 无效令牌：认证优先，401。
        mvc.perform(multipart(url)
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdf(1)))
                        .file(new MockMultipartFile("file", "b.pdf", "application/pdf", pdf(1)))
                        .header("Authorization", invalidToken))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        // 已认证但无业务权限的账号畸形请求：形状校验先于 Service 权限矩阵，返回 400。
        mvc.perform(multipart(url)
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdf(1)))
                        .file(new MockMultipartFile("file", "b.pdf", "application/pdf", pdf(1)))
                        .header("Authorization", employeeToken))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        assertEquals(objectsBefore, memoryStorage.size(), "拒绝请求不得新增 OSS 对象");
        assertEquals(contractsBefore, jdbc.queryForObject(
                "SELECT COUNT(*) FROM employee_contract", Long.class).intValue(),
                "拒绝请求不得新增合同记录");
        assertEquals(auditsBefore, jdbc.queryForObject(
                "SELECT COUNT(*) FROM business_audit_log WHERE action_code='EMPLOYEE_CONTRACT_UPLOAD'",
                Long.class).intValue(), "拒绝请求不得新增成功上传审计");
    }

    @Test
    @DisplayName("超限文件在传输层被拒绝")
    void oversizedFileRejected() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        MockMultipartFile oversized = new MockMultipartFile("file", "big.pdf", "application/pdf",
                new byte[21 * 1024 * 1024]);
        mvc.perform(multipart("/api/users/%d/employee-contract-uploads".formatted(admin.id()))
                        .file(oversized)
                        .header("Authorization", token))
                .andExpect(status().isBadRequest());
    }

    private String objectKeyFromReceipt(String receipt) {
        int dot = receipt.lastIndexOf('.');
        String payload = new String(Base64.getUrlDecoder().decode(receipt.substring(0, dot)),
                StandardCharsets.UTF_8);
        return payload.split("\\|", -1)[3];
    }

    private JsonNode recognize(long userId, String token, String receipt) throws Exception {
        MvcResult result = mvc.perform(post(
                        "/api/users/%d/employee-contract-recognitions".formatted(userId))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isOk())
                .andReturn();
        return json.readTree(result.getResponse().getContentAsString()).path("data");
    }

    @Test
    @DisplayName("合法月薪创建、详情与分页投影")
    void salaryValidationAndProjection() throws Exception {
        var admin = users.create(Role.ADMIN);
        var fixedUser = users.create(Role.EMPLOYEE);
        var indefiniteUser = users.create(Role.EMPLOYEE);
        var maxUser = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);

        String fixedReceipt = upload(fixedUser.id(), token, pdf(1), "fixed.pdf");
        JsonNode fixed = create(fixedUser.id(), token, "SAL-FIXED", "FIXED",
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 1, 1),
                LocalDate.of(2026, 12, 31), fixedReceipt, "12000");
        assertEquals("12000.00", fixed.path("salary").asText());

        String indefiniteReceipt = upload(indefiniteUser.id(), token, pdf(1), "indef.pdf");
        JsonNode indefinite = create(indefiniteUser.id(), token, "SAL-INDEF", "INDEFINITE",
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 1, 1), null,
                indefiniteReceipt, "12000.5");
        assertEquals("12000.50", indefinite.path("salary").asText());

        String maxReceipt = upload(maxUser.id(), token, pdf(1), "max.pdf");
        JsonNode max = create(maxUser.id(), token, "SAL-MAX", "FIXED",
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 1, 1),
                LocalDate.of(2026, 12, 31), maxReceipt, "9999999999999999.99");
        assertEquals("9999999999999999.99", max.path("salary").asText());

        for (var entry : List.of(
                Map.entry(fixedUser.id(), Map.entry(fixed.path("contractId").asLong(), "12000.00")),
                Map.entry(indefiniteUser.id(), Map.entry(indefinite.path("contractId").asLong(), "12000.50")),
                Map.entry(maxUser.id(), Map.entry(max.path("contractId").asLong(), "9999999999999999.99")))) {
            MvcResult page = mvc.perform(get(
                            "/api/users/%d/employee-contracts".formatted(entry.getKey()))
                            .header("Authorization", token))
                    .andExpect(status().isOk())
                    .andReturn();
            JsonNode pageData = json.readTree(page.getResponse().getContentAsString()).path("data");
            assertEquals(entry.getValue().getValue(),
                    pageData.path("items").get(0).path("salary").asText());
            MvcResult detail = mvc.perform(get(
                            "/api/users/%d/employee-contracts/%d".formatted(
                                    entry.getKey(), entry.getValue().getKey()))
                            .header("Authorization", token))
                    .andExpect(status().isOk())
                    .andReturn();
            assertEquals(entry.getValue().getValue(),
                    json.readTree(detail.getResponse().getContentAsString())
                            .path("data").path("salary").asText());
        }
    }

    @Test
    @DisplayName("非法或缺省月薪整单拒绝且不新增合同")
    void salaryValidationRejects() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);
        String receipt = upload(employee.id(), token, pdf(1), "salary-bad.pdf");
        String key = objectKeyFromReceipt(receipt);
        long contractsBefore = jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Long.class, employee.id());
        String[] invalid = {null, "", "   ", "0", "-1", "12.345", "1e3",
                "12345678901234567", "10000000000000000.00"};
        for (String salary : invalid) {
            String body = json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                    "SAL-BAD", "FIXED", LocalDate.of(2026, 1, 1),
                    LocalDate.of(2026, 1, 1), LocalDate.of(2026, 12, 31), salary, receipt));
            mvc.perform(post("/api/users/%d/employee-contracts".formatted(employee.id()))
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.salary").exists());
        }
        String missingSalary = """
                {"contractNo":"SAL-MISSING","termType":"FIXED",
                 "signedOn":"2026-01-01","startsOn":"2026-01-01","endsOn":"2026-12-31",
                 "uploadReceipt":"%s"}
                """.formatted(receipt);
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(employee.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(missingSalary))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.salary").exists());
        assertEquals(contractsBefore, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Long.class, employee.id()));
        assertTrue(((EmployeeContractTestOss.MemoryOssStorage) storage).exists(key));
    }

    @Test
    @DisplayName("识别返回六字段并逐字段归 null")
    void recognitionReturnsSixFieldsAndNulls() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);
        String receipt = upload(employee.id(), token, pdf(2), "recognize.pdf");
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        fakeModel.response = """
                {"idCard":"110101199504160111","name":" 林知远 ","phone":null,
                 "startsOn":"2027-01-01","endsOn":"2027-02-30","salary":"12000.5",
                 "unknown":"ignored"}
                """;
        JsonNode result = recognize(employee.id(), token, receipt);
        assertEquals("110101199504160111", result.path("idCard").asText());
        assertEquals("林知远", result.path("name").asText());
        assertTrue(result.path("phone").isNull());
        assertEquals("2027-01-01", result.path("startsOn").asText());
        assertTrue(result.path("endsOn").isNull());
        assertEquals("12000.50", result.path("salary").asText());
        assertEquals(1, fakeModel.callCount);
        assertEquals(2, fakeModel.lastImageDataUrls.size());
        for (String url : fakeModel.lastImageDataUrls) {
            assertTrue(url.startsWith(JPEG_DATA_PREFIX));
        }
        assertTrue(fakeModel.lastTimeout != null && !fakeModel.lastTimeout.isNegative());
        assertTrue(fakeModel.lastUserPrompt.contains("JSON"));
        for (String key : List.of("idCard", "name", "phone", "startsOn", "endsOn", "salary")) {
            assertTrue(fakeModel.lastSystemPrompt.contains(key));
        }
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));

        fakeModel.response = """
                {"idCard":123,"name":"","phone":null,
                 "startsOn":"2027/01/01","endsOn":null,"salary":"0"}
                """;
        JsonNode allNull = recognize(employee.id(), token, receipt);
        assertTrue(allNull.path("idCard").isNull());
        assertTrue(allNull.path("name").isNull());
        assertTrue(allNull.path("phone").isNull());
        assertTrue(allNull.path("startsOn").isNull());
        assertTrue(allNull.path("endsOn").isNull());
        assertTrue(allNull.path("salary").isNull());
        assertEquals(2, fakeModel.callCount);
        assertEquals(2, fakeModel.lastImageDataUrls.size());
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
        assertTrue(((EmployeeContractTestOss.MemoryOssStorage) storage)
                .exists(objectKeyFromReceipt(receipt)));
    }

    @Test
    @DisplayName("识别凭据、权限与对象校验拒绝且不调用模型")
    void recognitionEndpointRequiresAdminAndValidReceipt() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        var other = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        var dept = users.create(Role.DEPARTMENT_HEAD);
        var team = users.create(Role.TEAM_LEAD);
        String adminToken = users.authorization(admin);
        byte[] pdf = pdf(2);
        String receipt = upload(admin.id(), adminToken, pdf, "role-valid.pdf");
        String pendingReceipt = uploadPending(adminToken, pdf, "role-pending.pdf");
        EmployeeContractAttachments expiredSigner = new EmployeeContractAttachments(storage,
                ossProperties, Clock.fixed(Instant.now().minus(Duration.ofHours(2)), ZoneOffset.UTC),
                SIGNING_KEY, Duration.ofHours(1));
        String expiredReceipt = expiredSigner.upload(admin.id(), admin.id(),
                new MockMultipartFile("file", "expired.pdf", "application/pdf", pdf)).token();
        String employeeReceipt = upload(employee.id(), adminToken, pdf, "foreign-target.pdf");
        long foreignActor = admin.id() + 1;
        EmployeeContractAttachments foreignSigner = new EmployeeContractAttachments(storage,
                ossProperties, Clock.fixed(Instant.now(), ZoneOffset.UTC),
                SIGNING_KEY, Duration.ofHours(1));
        String foreignReceipt = foreignSigner.upload(foreignActor, admin.id(),
                new MockMultipartFile("file", "foreign-actor.pdf", "application/pdf", pdf)).token();
        String mismatchReceipt = upload(admin.id(), adminToken, pdf, "mismatch.pdf");
        String mismatchKey = objectKeyFromReceipt(mismatchReceipt);
        ((EmployeeContractTestOss.MemoryOssStorage) storage).put(mismatchKey,
                "tampered".getBytes(StandardCharsets.UTF_8), 8, "application/pdf");

        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);

        for (var nonAdmin : List.of(employee, founder, dept, team)) {
            List<Map.Entry<String, String>> endpoints = List.of(
                    Map.entry("/api/users/%d/employee-contract-recognitions".formatted(admin.id()),
                            json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(receipt))),
                    Map.entry("/api/employee-contract-recognitions",
                            json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(pendingReceipt))));
            for (var endpoint : endpoints) {
                MvcResult response = mvc.perform(post(endpoint.getKey())
                                .header("Authorization", users.authorization(nonAdmin))
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(endpoint.getValue()))
                        .andExpect(status().isForbidden())
                        .andReturn();
                String raw = response.getResponse().getContentAsString();
                assertFalse(raw.contains("idCard"));
                assertFalse(raw.contains("uploadReceipt"));
                assertFalse(raw.contains("objectKey"));
            }
        }

        for (String invalid : List.of("", "forged-token", "a.b")) {
            mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                            .header("Authorization", adminToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(invalid))))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        }

        mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(expiredReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(employeeReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(foreignReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(mismatchReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        assertEquals(0, fakeModel.callCount);
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));

        fakeModel.response = validRecognitionResponse();
        MvcResult validResponse = mvc.perform(post(
                        "/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isOk())
                .andReturn();
        String validRaw = validResponse.getResponse().getContentAsString();
        assertEquals("林知远", json.readTree(validRaw).path("data").path("name").asText());
        assertFalse(validRaw.contains(receipt));
        assertFalse(validRaw.contains(objectKeyFromReceipt(receipt)));
        assertFalse(validRaw.contains("objectKey"));
        assertEquals(1, fakeModel.callCount);
        assertEquals(2, fakeModel.lastImageDataUrls.size());

        MvcResult validPending = mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(pendingReceipt))))
                .andExpect(status().isOk())
                .andReturn();
        String pendingRaw = validPending.getResponse().getContentAsString();
        assertEquals("林知远", json.readTree(pendingRaw).path("data").path("name").asText());
        assertFalse(pendingRaw.contains(pendingReceipt));
        assertFalse(pendingRaw.contains(objectKeyFromReceipt(pendingReceipt)));
        assertEquals(2, fakeModel.callCount);
        assertEquals(2, fakeModel.lastImageDataUrls.size());
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
    }

    @Test
    @DisplayName("识别上游失败保留凭据，重试可成功")
    void recognitionUpstreamFailureKeepsReceipt() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);
        String receipt = upload(employee.id(), token, pdf(2), "retry.pdf");
        String key = objectKeyFromReceipt(receipt);
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        fakeModel.failure = ApiErrors.upstreamFailed("模型调用失败");
        mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(employee.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isBadGateway())
                .andExpect(jsonPath("$.error.code").value("AI_UPSTREAM_FAILED"));
        assertEquals(1, fakeModel.callCount);
        byte[] content = ((EmployeeContractTestOss.MemoryOssStorage) storage).bytes(key);
        assertTrue(content != null && content.length > 0);
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
        fakeModel.failure = null;
        fakeModel.response = """
                {"idCard":null,"name":"周映秋","phone":null,
                 "startsOn":"2026-07-01","endsOn":"2027-06-30","salary":"6200.5"}
                """;
        JsonNode retried = recognize(employee.id(), token, receipt);
        assertEquals("周映秋", retried.path("name").asText());
        assertEquals("6200.50", retried.path("salary").asText());
        assertEquals(2, fakeModel.callCount);
        assertEquals(2, fakeModel.lastImageDataUrls.size());
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
    }

    @Test
    @DisplayName("模型失败返回 502 且不泄露候选字段")
    void recognitionModelFailureReturnsUpstreamError() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);
        String receipt = upload(employee.id(), token, pdf(1), "model-fail.pdf");
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        fakeModel.failure = ApiErrors.upstreamFailed("模型调用失败");
        MvcResult failed = mvc.perform(post(
                        "/api/users/%d/employee-contract-recognitions".formatted(employee.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isBadGateway())
                .andExpect(jsonPath("$.error.code").value("AI_UPSTREAM_FAILED"))
                .andReturn();
        assertFalse(failed.getResponse().getContentAsString().contains("idCard"));
        assertEquals(1, fakeModel.callCount);

        fakeModel.failure = null;
        fakeModel.configured = false;
        MvcResult unconfigured = mvc.perform(post(
                        "/api/users/%d/employee-contract-recognitions".formatted(employee.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isBadGateway())
                .andExpect(jsonPath("$.error.code").value("AI_UPSTREAM_FAILED"))
                .andReturn();
        assertFalse(unconfigured.getResponse().getContentAsString().contains("idCard"));
        assertEquals(2, fakeModel.callCount);

        fakeModel.configured = true;
        fakeModel.response = """
                {"idCard":"110101199504160111","name":null,"phone":null,
                 "startsOn":null,"endsOn":null,"salary":null}
                """;
        JsonNode retried = recognize(employee.id(), token, receipt);
        assertEquals("110101199504160111", retried.path("idCard").asText());
        assertTrue(retried.path("name").isNull());
        assertEquals(3, fakeModel.callCount);
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
    }

    @Test
    @DisplayName("统一 deadline 耗尽后停止后续识别且不调用模型")
    void recognitionDeadlineStopsBeforeNextPageOrModel() throws Exception {
        Instant base = Instant.parse("2026-12-23T00:00:00Z");
        FakeModelClient directModel = new FakeModelClient();
        EmployeeContractRecognition stepped = new EmployeeContractRecognition(
                directModel, new SteppingClock(base, Duration.ofSeconds(40)));
        BusinessException stopped = assertThrows(BusinessException.class,
                () -> stepped.recognize(pdf(2), base.plusSeconds(100)));
        assertEquals("AI_UPSTREAM_FAILED", stopped.code());
        assertEquals(0, directModel.callCount);

        FakeModelClient expiredModel = new FakeModelClient();
        EmployeeContractRecognition expiredRecognition = new EmployeeContractRecognition(
                expiredModel, Clock.fixed(base, ZoneOffset.UTC));
        BusinessException expired = assertThrows(BusinessException.class,
                () -> expiredRecognition.recognize(pdf(1), base.minusSeconds(1)));
        assertEquals("AI_UPSTREAM_FAILED", expired.code());
        assertEquals(0, expiredModel.callCount);

        var admin = users.create(Role.ADMIN);
        // 后端配置 60/180/300 秒时预算分别为 60/180/180 秒，两入口在 OSS 读取前创建同一 deadline。
        for (long configured : new long[]{60, 180, 300}) {
            long expected = Math.min(configured, 180);
            var ops = org.mockito.Mockito.mock(
                    com.pandora.server.services.EmployeeContractModule.EmployeeContractOperations.class);
            var attach = org.mockito.Mockito.mock(EmployeeContractAttachments.class);
            var recognition = org.mockito.Mockito.mock(EmployeeContractRecognition.class);
            var permissions = org.mockito.Mockito.mock(
                    com.pandora.server.services.PermissionService.class);
            var audit = org.mockito.Mockito.mock(
                    com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.class);
            Instant fixed = Instant.parse("2026-12-22T00:00:00Z");
            var uploaded = new EmployeeContractAttachments.Uploaded(
                    "key", 1, "sha", fixed, fixed.plusSeconds(3600));
            var actor = new UserFact(admin.id(), Role.ADMIN);
            org.mockito.Mockito.when(attach.verify(org.mockito.ArgumentMatchers.eq("receipt"),
                    org.mockito.ArgumentMatchers.eq(admin.id()),
                    org.mockito.ArgumentMatchers.eq(admin.id()))).thenReturn(uploaded);
            org.mockito.Mockito.when(attach.verifyPending(org.mockito.ArgumentMatchers.eq("receipt"),
                    org.mockito.ArgumentMatchers.eq(admin.id()))).thenReturn(uploaded);
            org.mockito.Mockito.when(attach.readVerified(org.mockito.ArgumentMatchers.eq(uploaded),
                    org.mockito.ArgumentMatchers.any(Instant.class))).thenReturn(new byte[]{1});
            org.mockito.Mockito.when(recognition.recognize(
                    org.mockito.ArgumentMatchers.any(byte[].class),
                    org.mockito.ArgumentMatchers.any(Instant.class))).thenReturn(
                    new EmployeeContractDtos.Recognition(null, null, null, null, null, null));
            var service = new EmployeeContractService(ops, attach, recognition, permissions, audit,
                    Clock.fixed(fixed, ZoneOffset.UTC), configured);
            service.recognize(actor, admin.id(), "receipt");
            service.recognizeForNewEmployee(actor, "receipt");
            var deadlineCaptor = org.mockito.ArgumentCaptor.forClass(Instant.class);
            org.mockito.Mockito.verify(attach, org.mockito.Mockito.times(2)).readVerified(
                    org.mockito.ArgumentMatchers.eq(uploaded), deadlineCaptor.capture());
            assertEquals(2, deadlineCaptor.getAllValues().size());
            for (Instant captured : deadlineCaptor.getAllValues()) {
                assertEquals(expected, Duration.between(fixed, captured).getSeconds());
            }
            var recognitionDeadline = org.mockito.ArgumentCaptor.forClass(Instant.class);
            org.mockito.Mockito.verify(recognition, org.mockito.Mockito.times(2)).recognize(
                    org.mockito.ArgumentMatchers.any(byte[].class), recognitionDeadline.capture());
            assertEquals(2, recognitionDeadline.getAllValues().size());
            for (Instant captured : recognitionDeadline.getAllValues()) {
                assertEquals(expected, Duration.between(fixed, captured).getSeconds());
            }
        }
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("外部识别调用不占事务也不持员工行锁")
    void recognitionExternalCallsHoldNoTransactionOrLock() throws Exception {
        var admin = users.create(Role.ADMIN);
        var target = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);
        String receipt = upload(target.id(), token, pdf(1), "no-tx.pdf");
        String writerReceipt = upload(target.id(), token, pdf(2), "no-tx-writer.pdf");
        fakeModel.response = """
                {"idCard":null,"name":"林知远","phone":null,
                 "startsOn":null,"endsOn":null,"salary":null}
                """;
        AtomicBoolean sawTransaction = new AtomicBoolean(true);
        AtomicLong writerContractId = new AtomicLong(-1);
        CountDownLatch entered = new CountDownLatch(1);
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Long> writer = pool.submit(() -> {
                if (!entered.await(5, TimeUnit.SECONDS)) {
                    throw new IllegalStateException("recognition did not start");
                }
                return contracts.create(admin, target.id(),
                        new EmployeeContractDtos.CreateRequest("WRITER-CONTRACT", "FIXED",
                                LocalDate.of(2027, 1, 1), LocalDate.of(2027, 1, 1),
                                LocalDate.of(2027, 12, 31), "12000", writerReceipt)).contractId();
            });
            fakeModel.onComplete = () -> {
                sawTransaction.set(TransactionSynchronizationManager.isActualTransactionActive());
                entered.countDown();
                try {
                    writerContractId.set(writer.get(5, TimeUnit.SECONDS));
                } catch (Exception ex) {
                    throw new IllegalStateException("concurrent write blocked or failed", ex);
                }
            };
            JsonNode result = recognize(target.id(), token, receipt);
            assertEquals("林知远", result.path("name").asText());
            assertFalse(sawTransaction.get(), "recognition must not hold a transaction");
            assertTrue(writerContractId.get() > 0, "concurrent write must not be blocked");
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from employee_contract where contract_id=?",
                    Integer.class, writerContractId.get()));
        } finally {
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("识别日志与错误响应不包含敏感原文和字段")
    void recognitionLogsExcludeSensitiveContent() throws Exception {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(admin);
        String receipt = upload(employee.id(), token, pdf(1), "log.pdf");
        String objectKey = objectKeyFromReceipt(receipt);
        fakeModel.response = """
                {"idCard":"110101199504160111","name":"林知远","phone":"13800001001",
                 "startsOn":"2027-01-01","endsOn":"2029-12-31","salary":"8500.00"}
                """;
        Logger recognitionLogger = (Logger) LoggerFactory.getLogger(
                EmployeeContractRecognition.class);
        Logger sharedLogger = (Logger) LoggerFactory.getLogger(
                OpenAiCompatibleModelClient.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        recognitionLogger.addAppender(appender);
        sharedLogger.addAppender(appender);
        try {
            JsonNode result = recognize(employee.id(), token, receipt);
            assertEquals("林知远", result.path("name").asText());
            String systemPrompt = fakeModel.lastSystemPrompt;
            String userPrompt = fakeModel.lastUserPrompt;
            String pageImageDataUrl = fakeModel.lastImageDataUrls.get(0);
            fakeModel.response = "MODEL_SECRET_RAW_NOT_JSON";
            MvcResult failed = mvc.perform(post(
                            "/api/users/%d/employee-contract-recognitions".formatted(employee.id()))
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(receipt))))
                    .andExpect(status().isBadGateway())
                    .andReturn();
            String logs = appender.list.stream()
                    .map(ILoggingEvent::getFormattedMessage)
                    .reduce("", (a, b) -> a + b);
            String errorBody = failed.getResponse().getContentAsString();
            for (String secret : List.of("110101199504160111", "林知远",
                    "13800001001", "8500.00", "MODEL_SECRET_RAW_NOT_JSON", receipt, objectKey,
                    systemPrompt, userPrompt, pageImageDataUrl, JPEG_DATA_PREFIX)) {
                assertFalse(logs.contains(secret), "logs leaked: " + secret);
                assertFalse(errorBody.contains(secret), "response leaked: " + secret);
            }
        } finally {
            recognitionLogger.detachAppender(appender);
            sharedLogger.detachAppender(appender);
            appender.stop();
        }
    }

    @Test
    @DisplayName("识别使用配置的 AI_MODEL 与三种响应格式且只调用一次")
    void recognitionUsesConfiguredModelAndResponseFormatModes() throws Exception {
        byte[] content = pdf(3);
        for (String mode : List.of("json_object", "json_schema", "none")) {
            try (ModelServer server = new ModelServer()) {
                server.body = chatResponse("""
                        {"idCard":null,"name":"林知远","phone":null,
                         "startsOn":"2027-01-01","endsOn":"2029-12-31","salary":"8500.00"}
                        """, "stop");
                OpenAiCompatibleModelClient client = new OpenAiCompatibleModelClient(
                        server.baseUrl(), "test-key", "configured-model-for-contract",
                        1024, mode, 2, 30);
                EmployeeContractRecognition recognition = new EmployeeContractRecognition(
                        client, Clock.systemUTC());
                EmployeeContractDtos.Recognition result =
                        recognition.recognize(content, Instant.now().plusSeconds(60));
                assertEquals("林知远", result.name());
                assertEquals(1, server.requests.size());
                JsonNode request = server.requests.get(0);
                assertEquals("configured-model-for-contract", request.path("model").asText());
                assertFalse(request.has("tools"));
                if ("json_object".equals(mode)) {
                    assertEquals("json_object",
                            request.path("response_format").path("type").asText());
                } else if ("json_schema".equals(mode)) {
                    assertEquals("json_schema",
                            request.path("response_format").path("type").asText());
                    assertEquals("employee_contract_recognition",
                            request.path("response_format").path("json_schema").path("name").asText());
                } else {
                    assertFalse(request.has("response_format"));
                }
                assertPageImagesAndTextPrompt(request, 3);
            }
        }
    }

    @Test
    @DisplayName("模型按原页序读取多页中文 PDF 页图（含空白页与超长边等比缩放）")
    void modelReadsChinesePdfPageImagesInOrder() throws Exception {
        byte[] content = coloredPagesPdf();
        try (ModelServer server = new ModelServer()) {
            server.body = chatResponse(validRecognitionResponse(), "stop");
            OpenAiCompatibleModelClient client = new OpenAiCompatibleModelClient(
                    server.baseUrl(), "test-key", "configured-model", 1024, "json_object", 2, 30);
            EmployeeContractRecognition recognition = new EmployeeContractRecognition(
                    client, Clock.systemUTC());
            EmployeeContractDtos.Recognition result =
                    recognition.recognize(content, Instant.now().plusSeconds(60));
            assertEquals("林知远", result.name());
            assertEquals("110101199504160111", result.idCard());
            assertEquals("8500.00", result.salary());
            assertEquals(1, server.requests.size());
            JsonNode request = server.requests.get(0);
            assertPageImagesAndTextPrompt(request, 4);
            List<BufferedImage> images = pageImages(request);
            assertEquals(4, images.size());
            assertA4Portrait(images.get(0));
            assertDominantColor(images.get(0), true, false, false);
            assertA4Portrait(images.get(1));
            assertWhitePage(images.get(1));
            assertA4Landscape(images.get(2));
            assertDominantColor(images.get(2), false, false, true);
            BufferedImage oversized = images.get(3);
            assertTrue(Math.abs(Math.max(oversized.getWidth(), oversized.getHeight()) - 2000) <= 2,
                    "长边应控制到约 2000px: " + oversized.getWidth() + "x" + oversized.getHeight());
            assertTrue(oversized.getWidth() > oversized.getHeight());
            assertEquals(2.0, (double) oversized.getWidth() / oversized.getHeight(), 0.02);
            assertDominantColor(oversized, false, true, false);
            JsonNode messages = request.path("messages");
            String system = messages.get(0).path("content").asText();
            for (String key : List.of("idCard", "name", "phone", "startsOn", "endsOn", "salary")) {
                assertTrue(system.contains(key));
            }
        }
    }

    @Test
    @DisplayName("模型 HTTP 失败与畸形响应统一映射 AI_UPSTREAM_FAILED 且不重试")
    void recognitionModelHttpFailureMapsToUpstreamFailed() throws Exception {
        List<Map.Entry<Integer, String>> cases = List.of(
                Map.entry(500, "PRIVATE_UPSTREAM_BODY"),
                Map.entry(200, "not-json"),
                Map.entry(200, chatResponse("", "stop")),
                Map.entry(200, chatResponse("{\"idCard\":\"a\"}", "length")),
                Map.entry(200, chatResponse("[1,2]", "stop")),
                Map.entry(200, chatResponse("{\"idCard\":\"a\",\"idCard\":\"b\"}", "stop")));
        for (var modelCase : cases) {
            try (ModelServer server = new ModelServer()) {
                server.status = modelCase.getKey();
                server.body = modelCase.getValue();
                OpenAiCompatibleModelClient client = new OpenAiCompatibleModelClient(
                        server.baseUrl(), "test-key", "configured-model", 1024, "json_object",
                        1, 2);
                EmployeeContractRecognition recognition = new EmployeeContractRecognition(
                        client, Clock.systemUTC());
                BusinessException failure = assertThrows(BusinessException.class,
                        () -> recognition.recognize(pdf(1), Instant.now().plusSeconds(30)));
                assertEquals("AI_UPSTREAM_FAILED", failure.code());
                assertEquals(1, server.requests.size(), "must not retry model request");
                assertFalse(failure.getMessage() != null
                        && failure.getMessage().contains("PRIVATE_UPSTREAM_BODY"));
                assertFalse(failure.getMessage() != null
                        && failure.getMessage().contains("not-json"));
            }
        }
    }

    @Test
    @DisplayName("模型请求实际超时取配置读取超时与剩余 deadline 的较小值")
    void recognitionModelRequestTimeoutUsesRemainingDeadline() throws Exception {
        assertBlockingModelTimeout(30, Duration.ofSeconds(1));
        assertBlockingModelTimeout(1, Duration.ofSeconds(30));
    }

    private static void assertBlockingModelTimeout(long configuredReadSeconds, Duration budget)
            throws Exception {
        try (ModelServer server = new ModelServer()) {
            CountDownLatch entered = new CountDownLatch(1);
            CountDownLatch release = new CountDownLatch(1);
            server.onRequest = request -> {
                entered.countDown();
                try {
                    release.await(10, TimeUnit.SECONDS);
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                }
            };
            OpenAiCompatibleModelClient client = new OpenAiCompatibleModelClient(
                    server.baseUrl(), "test-key", "configured-model", 1024, "json_object",
                    1, configuredReadSeconds);
            EmployeeContractRecognition recognition = new EmployeeContractRecognition(
                    client, Clock.systemUTC());
            long[] elapsedMs = new long[1];
            BusinessException[] failureRef = new BusinessException[1];
            try {
                assertTimeoutPreemptively(Duration.ofSeconds(8), () -> {
                    long started = System.nanoTime();
                    failureRef[0] = assertThrows(BusinessException.class,
                            () -> recognition.recognize(pdf(2), Instant.now().plus(budget)));
                    elapsedMs[0] = (System.nanoTime() - started) / 1_000_000;
                });
                assertEquals("AI_UPSTREAM_FAILED", failureRef[0].code());
                assertTrue(entered.await(5, TimeUnit.SECONDS), "model request should be sent");
                assertEquals(1, server.requests.size());
                assertEquals(2, pageImageUrls(server.requests.get(0)).size());
                assertTrue(elapsedMs[0] < 5000,
                        "timeout should use min(read timeout, remaining budget), elapsedMs="
                                + elapsedMs[0]);
            } finally {
                release.countDown();
            }
        }
    }

    @Test
    @DisplayName("提醒只返回本页合法人员")
    void reminders() throws Exception {
        var admin = users.create(Role.ADMIN);
        var active = users.create(Role.EMPLOYEE);
        var departed = users.create(Role.EMPLOYEE);
        jdbc.update("UPDATE app_user SET status='DISABLED' WHERE user_id=?", departed.id());
        String token = users.authorization(admin);
        MvcResult result = mvc.perform(post("/api/employee-contracts/expiry-reminders/query")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(java.util.Map.of("userIds",
                                java.util.List.of(active.id(), departed.id(), Long.MAX_VALUE, 0L, -1L)))))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode items = json.readTree(result.getResponse().getContentAsString()).path("data").path("items");
        assertTrue(items.isArray());
        assertEquals(1, items.size());
        assertEquals(active.id(), items.get(0).path("userId").asLong());
        assertEquals("NO_CONTRACT", items.get(0).path("kind").asText());
        assertTrue(items.get(0).path("contractId").isNull());
        assertTrue(items.get(0).path("daysRemaining").isNull());
    }

    private static final String ONBOARDING_UPLOAD = "/api/employee-contract-uploads";

    @Test
    void pendingUploadAndRecognitionWithoutUserId() throws Exception {
        var admin = users.create(Role.ADMIN);
        String adminToken = users.authorization(admin);
        long before = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long audits = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        byte[] bytes = pdf(2);
        MvcResult uploaded = mvc.perform(multipart(ONBOARDING_UPLOAD)
                        .file(new MockMultipartFile("file", "first.pdf", "application/pdf", bytes))
                        .header("Authorization", adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.uploadReceipt").isNotEmpty())
                .andExpect(jsonPath("$.data.fileName").value("first.pdf"))
                .andExpect(jsonPath("$.data.size").value(bytes.length))
                .andExpect(jsonPath("$.data.expiresAt").exists())
                .andExpect(jsonPath("$.data.objectKey").doesNotExist())
                .andReturn();
        String receipt = json.readTree(uploaded.getResponse().getContentAsString())
                .path("data").path("uploadReceipt").asText();
        mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"uploadReceipt\":\"" + receipt + "x\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        assertEquals(0, fakeModel.callCount);
        assertEquals(before, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(audits, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));

        fakeModel.response = validRecognitionResponse();
        MvcResult recognized = mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isOk())
                .andReturn();
        String recognizedRaw = recognized.getResponse().getContentAsString();
        JsonNode data = json.readTree(recognizedRaw).path("data");
        assertEquals("林知远", data.path("name").asText());
        assertEquals("8500.00", data.path("salary").asText());
        assertFalse(recognizedRaw.contains(receipt));
        assertFalse(recognizedRaw.contains("objectKey"));
        assertEquals(1, fakeModel.callCount);
        assertEquals(2, fakeModel.lastImageDataUrls.size());
        assertEquals(before, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(audits, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
    }

    @Test
    void pendingReceiptScopeAndRoleMatrix() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        String pendingReceipt = uploadPending(token, pdf(1), "role-pending.pdf");
        record NonAdmin(UserFact actor, String token) {}
        List<NonAdmin> nonAdmins = new ArrayList<>();
        for (Role role : Role.values()) {
            if (role == Role.ADMIN) continue;
            var actor = users.create(role);
            nonAdmins.add(new NonAdmin(actor, users.authorization(actor)));
        }
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        for (var nonAdmin : nonAdmins) {
            String actorToken = nonAdmin.token();
            mvc.perform(multipart(ONBOARDING_UPLOAD)
                            .file(new MockMultipartFile("file", "first.pdf", "application/pdf", pdf(1)))
                            .header("Authorization", actorToken))
                    .andExpect(status().isForbidden());
            mvc.perform(post("/api/employee-contract-recognitions")
                            .header("Authorization", actorToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(pendingReceipt))))
                    .andExpect(status().isForbidden());
            mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                            .header("Authorization", actorToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(pendingReceipt))))
                    .andExpect(status().isForbidden());
        }
        assertEquals(0, fakeModel.callCount);
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
    }

    @Test
    @DisplayName("待入职识别一次发送全部页图并复用 OSS 读取前创建的 180 秒预算")
    void pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        Instant base = Instant.now();
        TEST_CLOCK.set(base);
        String receipt = uploadPending(token, coloredPagesPdf(), "pending-recognize.pdf");
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        fakeModel.response = validRecognitionResponse();
        MvcResult recognized = mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(receipt))))
                .andExpect(status().isOk())
                .andReturn();
        String raw = recognized.getResponse().getContentAsString();
        JsonNode data = json.readTree(raw).path("data");
        assertEquals("林知远", data.path("name").asText());
        assertEquals("110101199504160111", data.path("idCard").asText());
        assertFalse(raw.contains(receipt));
        assertFalse(raw.contains(objectKeyFromReceipt(receipt)));
        assertFalse(raw.contains("objectKey"));
        assertEquals(1, fakeModel.callCount);
        assertEquals(4, fakeModel.lastImageDataUrls.size());
        for (String url : fakeModel.lastImageDataUrls) {
            assertTrue(url.startsWith(JPEG_DATA_PREFIX));
        }
        assertEquals(Duration.ofSeconds(180), fakeModel.lastTimeout);
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
    }

    @Test
    void pendingUploadSingleFileAndPdfLimits() throws Exception {
        String token = users.authorization(users.create(Role.ADMIN));
        var memory = (EmployeeContractTestOss.MemoryOssStorage) storage;
        int before = memory.size();
        var file = new MockMultipartFile("file", "first.pdf", "application/pdf", pdf(1));
        var extra = new MockMultipartFile("other", "other.pdf", "application/pdf", pdf(1));
        for (var builder : java.util.List.of(multipart(ONBOARDING_UPLOAD),
                multipart(ONBOARDING_UPLOAD).file(extra),
                multipart(ONBOARDING_UPLOAD).file(file).file(extra),
                multipart(ONBOARDING_UPLOAD).file(file).file(file),
                multipart(ONBOARDING_UPLOAD).file("file", new byte[0]),
                multipart(ONBOARDING_UPLOAD).file("file", new byte[]{1, 2}),
                multipart(ONBOARDING_UPLOAD).file("file", new byte[20 * 1024 * 1024 + 1]))) {
            mvc.perform(builder.header("Authorization", token))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.file").exists());
        }
        assertEquals(before, memory.size());
    }


    private String uploadPending(String token, byte[] content, String fileName) throws Exception {
        MvcResult result = mvc.perform(multipart("/api/employee-contract-uploads")
                        .file(new MockMultipartFile("file", fileName, "application/pdf", content))
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode data = json.readTree(result.getResponse().getContentAsString()).path("data");
        String receipt = data.path("uploadReceipt").asText();
        assertFalse(receipt.isBlank());
        assertEquals(content.length, data.path("size").asLong());
        return receipt;
    }

    private Map<String, Object> onboardingBody(String username, String idCard,
                                               Map<String, Object> contract) {
        Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("username", username);
        body.put("realName", "李四");
        body.put("idCard", idCard);
        body.put("phone", "13800138000");
        body.put("mbti", "INFJ");
        if (contract != null) body.put("contract", contract);
        return body;
    }

    private Map<String, Object> onboardingContract(String receipt) {
        Map<String, Object> contract = new java.util.LinkedHashMap<>();
        contract.put("contractNo", "HT-ONBOARD-1");
        contract.put("termType", "FIXED");
        contract.put("signedOn", "2026-01-01");
        contract.put("startsOn", "2026-01-01");
        contract.put("endsOn", "2026-12-31");
        contract.put("salary", "9000.5");
        contract.put("uploadReceipt", receipt);
        return contract;
    }

    private MvcResult postUser(String token, Map<String, Object> body) throws Exception {
        return mvc.perform(post("/api/users")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(body)))
                .andReturn();
    }

    private void cleanupApiCreatedUser(String username) {
        java.util.List<Long> ids = jdbc.queryForList(
                "select user_id from app_user where username=?", Long.class, username);
        for (Long id : ids) {
            jdbc.update("delete from business_audit_log where action_code='EMPLOYEE_CONTRACT_CREATE' "
                    + "and target_type='EMPLOYEE_CONTRACT' and target_id in "
                    + "(select contract_id from employee_contract where user_id=?)", id);
            jdbc.update("delete from business_audit_log where action_code='USER_CREATE' and target_id=?", id);
            jdbc.update("delete from employee_contract where user_id=?", id);
            jdbc.update("delete from app_user where user_id=?", id);
        }
    }

    @Test
    void createRejectsMissingOrInvalidContract() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        String receipt = uploadPending(token, pdf(1), "first.pdf");

        java.util.List<Map<String, Object>> invalidBodies = new java.util.ArrayList<>();
        invalidBodies.add(onboardingBody("no-contract", com.pandora.server.tests.UserTest.TestIdCards.next(), null));
        Map<String, Object> noNo = onboardingContract(receipt);
        noNo.put("contractNo", "");
        invalidBodies.add(onboardingBody("no-number", com.pandora.server.tests.UserTest.TestIdCards.next(), noNo));
        Map<String, Object> noEnd = onboardingContract(receipt);
        noEnd.remove("endsOn");
        invalidBodies.add(onboardingBody("no-end", com.pandora.server.tests.UserTest.TestIdCards.next(), noEnd));
        Map<String, Object> badSalary = onboardingContract(receipt);
        badSalary.put("salary", "0");
        invalidBodies.add(onboardingBody("bad-salary", com.pandora.server.tests.UserTest.TestIdCards.next(), badSalary));
        Map<String, Object> noReceipt = onboardingContract(receipt);
        noReceipt.remove("uploadReceipt");
        invalidBodies.add(onboardingBody("no-receipt", com.pandora.server.tests.UserTest.TestIdCards.next(), noReceipt));
        invalidBodies.add(onboardingBody("bad-receipt", com.pandora.server.tests.UserTest.TestIdCards.next(),
                onboardingContract("tampered." + receipt)));

        java.util.List<String> expectedFields = java.util.List.of(
                "contract", "contract.contractNo", "contract.endsOn",
                "contract.salary", "contract.uploadReceipt");
        for (Map<String, Object> body : invalidBodies) {
            MvcResult rejected = mvc.perform(post("/api/users")
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(body)))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andReturn();
            JsonNode fields = json.readTree(rejected.getResponse().getContentAsString())
                    .path("error").path("fields");
            assertTrue(expectedFields.stream().anyMatch(fields::has),
                    fields.toString());
        }
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
    }

    @Test
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.NOT_SUPPORTED)
    void createSuccessLinksPendingObject() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        byte[] content = pdf(2);
        String receipt = uploadPending(token, content, "first.pdf");
        String username = "onboard-" + java.util.UUID.randomUUID();
        String idCard = com.pandora.server.tests.UserTest.TestIdCards.next();
        try {
            MvcResult result = postUser(token,
                    onboardingBody(username, idCard, onboardingContract(receipt)));
            assertEquals(200, result.getResponse().getStatus(),
                    result.getResponse().getContentAsString());
            String raw = result.getResponse().getContentAsString();
            assertFalse(raw.contains(receipt));
            assertFalse(raw.contains("objectKey"));
            JsonNode data = json.readTree(raw).path("data");
            long userId = data.path("userId").asLong();
            assertFalse(data.path("initialPassword").asText().isBlank());
            assertEquals(username, data.path("username").asText());
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from app_user where user_id=?", Integer.class, userId));
            Map<String, Object> contract = jdbc.queryForMap(
                    "select * from employee_contract where user_id=?", userId);
            assertTrue(String.valueOf(contract.get("attachment_object_key"))
                    .contains("/pending/" + admin.id() + "/"));
            assertEquals("HT-ONBOARD-1", contract.get("contract_no"));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from business_audit_log where action_code='USER_CREATE' "
                            + "and target_id=? and success=true", Integer.class, userId));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from business_audit_log where action_code='EMPLOYEE_CONTRACT_CREATE' "
                            + "and target_id=? and success=true", Integer.class, contract.get("contract_id")));

            MvcResult list = mvc.perform(get("/api/users/%d/employee-contracts".formatted(userId))
                            .header("Authorization", token))
                    .andExpect(status().isOk())
                    .andReturn();
            String listRaw = list.getResponse().getContentAsString();
            assertFalse(listRaw.contains(receipt));
            assertFalse(listRaw.contains("objectKey"));
            assertFalse(listRaw.contains("attachment_object_key"));
            assertEquals("9000.50", json.readTree(listRaw).path("data").path("items").path(0)
                    .path("salary").asText());

            long contractId = ((Number) contract.get("contract_id")).longValue();
            MvcResult downloaded = download(userId, token, contractId);
            assertArrayEquals(content, downloaded.getResponse().getContentAsByteArray());
        } finally {
            cleanupApiCreatedUser(username);
            users.cleanupDatabase();
        }
    }

    @Test
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.NOT_SUPPORTED)
    void createConflictRollsBack() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        String receipt = uploadPending(token, pdf(1), "first.pdf");
        String username = "conflict-" + java.util.UUID.randomUUID();
        String idCard = com.pandora.server.tests.UserTest.TestIdCards.next();
        MvcResult first = postUser(token, onboardingBody(username, idCard, onboardingContract(receipt)));
        assertEquals(200, first.getResponse().getStatus(), first.getResponse().getContentAsString());
        long userId = json.readTree(first.getResponse().getContentAsString())
                .path("data").path("userId").asLong();
        long usersAfterFirst = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsAfterFirst = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsAfterFirst = jdbc.queryForObject(
                "select count(*) from business_audit_log where success=true", Long.class);

        MvcResult duplicateUsername = postUser(token,
                onboardingBody(username, com.pandora.server.tests.UserTest.TestIdCards.next(),
                        onboardingContract(uploadPending(token, pdf(1), "other.pdf"))));
        assertEquals(409, duplicateUsername.getResponse().getStatus());

        MvcResult reuseReceipt = postUser(token,
                onboardingBody("reuse-" + java.util.UUID.randomUUID(),
                        com.pandora.server.tests.UserTest.TestIdCards.next(),
                        onboardingContract(receipt)));
        assertEquals(409, reuseReceipt.getResponse().getStatus());

        assertEquals(usersAfterFirst, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsAfterFirst, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsAfterFirst, jdbc.queryForObject(
                "select count(*) from business_audit_log where success=true", Long.class));
        cleanupApiCreatedUser(username);
        users.cleanupDatabase();
    }

    @Test
    void pendingReceiptCrossScopeRejected() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);
        byte[] content = pdf(1);
        String pendingReceipt = uploadPending(token, content, "pending.pdf");
        String legacyReceipt = upload(admin.id(), token, content, "legacy.pdf");
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        long auditsBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);

        // 已有员工凭据不能用于待入职识别。
        mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"uploadReceipt\":\"" + legacyReceipt + "\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        // 待入职凭据不能用于已有员工识别或创建合同。
        mvc.perform(post("/api/users/%d/employee-contract-recognitions".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(pendingReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(onboardingContract(pendingReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        // 过期、跨操作者、篡改和对象摘要不符的待入职凭据全部拒绝。
        EmployeeContractAttachments expiredSigner = new EmployeeContractAttachments(storage,
                ossProperties, Clock.fixed(Instant.now().minus(Duration.ofHours(2)), ZoneOffset.UTC),
                SIGNING_KEY, Duration.ofHours(1));
        String expiredPending = expiredSigner.uploadPending(admin.id(),
                new MockMultipartFile("file", "expired-pending.pdf", "application/pdf", content))
                .token();
        long foreignActor = admin.id() + 1;
        EmployeeContractAttachments foreignSigner = new EmployeeContractAttachments(storage,
                ossProperties, Clock.fixed(Instant.now(), ZoneOffset.UTC),
                SIGNING_KEY, Duration.ofHours(1));
        String foreignPending = foreignSigner.uploadPending(foreignActor,
                new MockMultipartFile("file", "foreign-pending.pdf", "application/pdf", content))
                .token();
        String tamperedPending;
        {
            String[] parts = pendingReceipt.split("\\.", 2);
            tamperedPending = parts[0] + "."
                    + (parts[1].startsWith("A") ? "B" : "A") + parts[1].substring(1);
        }
        for (String invalidPending : List.of("", "forged", expiredPending, foreignPending,
                tamperedPending)) {
            mvc.perform(post("/api/employee-contract-recognitions")
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(
                                    new EmployeeContractDtos.RecognitionRequest(invalidPending))))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        }
        String mismatchPending = uploadPending(token, content, "mismatch-pending.pdf");
        String mismatchKey = objectKeyFromReceipt(mismatchPending);
        ((EmployeeContractTestOss.MemoryOssStorage) storage).put(mismatchKey,
                "tampered".getBytes(StandardCharsets.UTF_8), 8, "application/pdf");
        mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(
                                new EmployeeContractDtos.RecognitionRequest(mismatchPending))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        assertEquals(0, fakeModel.callCount);
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
        assertEquals(auditsBefore, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));

        var employee = users.create(Role.EMPLOYEE);
        assertEquals(403, postUser(users.authorization(employee),
                onboardingBody("forbidden-" + java.util.UUID.randomUUID(),
                        com.pandora.server.tests.UserTest.TestIdCards.next(),
                        onboardingContract(pendingReceipt))).getResponse().getStatus());
        mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", users.authorization(employee))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"uploadReceipt\":\"" + pendingReceipt + "\"}"))
                .andExpect(status().isForbidden());
    }

}
