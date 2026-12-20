package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import tools.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 测试专用 Tomcat access log：验证正常认证请求的访问日志只记录请求行，
 * 不记录请求体口令、Authorization 凭据、响应中的一次性口令。
 *
 * <p>访问日志仅在测试上下文启用；生产默认配置未改变。查询字符串会被
 * access log 记录（用无害探针证明），因此本测试不声称能阻止调用方把
 * 密钥主动放进 URL；它只验证服务端自身路径不在 URL 中放密钥。
 */
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.config.import=",
                "server.ssl.enabled=false",
                "server.tomcat.accesslog.enabled=true",
                "server.tomcat.accesslog.buffered=false",
                "server.tomcat.accesslog.rotate=false",
                "server.tomcat.accesslog.prefix=auth-access",
                "server.tomcat.accesslog.suffix=.log",
                "server.tomcat.accesslog.pattern=%h %l %u %t \"%r\" %s %b"
        })
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class CredentialAccessLogTest {

    private static final Path ACCESS_LOG_DIR = Path.of(
            "target", "credential-access-log", UUID.randomUUID().toString().replace("-", ""))
            .toAbsolutePath();

    static {
        try {
            Files.createDirectories(ACCESS_LOG_DIR);
        } catch (Exception ex) {
            throw new ExceptionInInitializerError(ex);
        }
    }

    @DynamicPropertySource
    static void accessLogDirectory(DynamicPropertyRegistry registry) {
        registry.add("server.tomcat.accesslog.directory", ACCESS_LOG_DIR::toString);
    }

    @LocalServerPort
    int port;

    @Autowired
    ModuleTestConfiguration.TestUsers testUsers;

    @Autowired
    ObjectMapper json;

    @MockitoBean
    EmployeeContractAttachments attachments;

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    private final HttpClient http = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(5))
            .build();

    @Test
    @DisplayName("访问日志不含登录/建立/重置密钥与 Authorization，正常 URL 不带密钥")
    void accessLogOmitsCredentialsButShowsQueryStringProbe() throws Exception {
        var admin = testUsers.create(Role.ADMIN);
        String adminAuthorization = testUsers.authorization(admin);
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        String username = "accesslog_" + suffix;

        HttpResponse<String> created = postJson("/api/users", adminAuthorization, Map.of(
                "username", username,
                "realName", "访问日志测试",
                "idCard", TestIdCards.next(),
                "contract", OnboardingContractTestSupport.contractPayload()));
        assertEquals(200, created.statusCode(), created.body());
        var createdData = json.readTree(created.body()).path("data");
        String initialPassword = createdData.path("initialPassword").asText();
        long userId = createdData.path("userId").asLong();

        HttpResponse<String> login = postJson("/api/auth/login", null, Map.of(
                "username", username,
                "password", initialPassword));
        assertEquals(200, login.statusCode(), login.body());
        var loginData = json.readTree(login.body()).path("data");
        String accessToken = loginData.path("token").asText();
        assertFalse(accessToken.isBlank());

        String probe = "access-log-probe-" + suffix;
        HttpResponse<String> me = get("/api/auth/me?probe=" + probe, "Bearer " + accessToken);
        assertEquals(200, me.statusCode(), me.body());

        HttpResponse<String> reset = postJson(
                "/api/users/" + userId + "/password-reset", adminAuthorization, Map.of());
        assertEquals(200, reset.statusCode(), reset.body());
        String resetPassword = json.readTree(reset.body()).path("data").path("initialPassword").asText();

        String log = waitForLog(probe);
        assertTrue(log.contains("POST /api/users "), "access log 应记录建立人员请求");
        assertTrue(log.contains("POST /api/auth/login "), "access log 应记录登录请求");
        assertTrue(log.contains("GET /api/auth/me?probe=" + probe + " "),
                "access log 应记录查询字符串，证明 URL 查询会被记录");
        assertTrue(log.contains("POST /api/users/" + userId + "/password-reset "),
                "access log 应记录重置请求");
        assertTrue(log.contains(probe), "探针必须出现，证明测试读取的是真实 access log");

        assertFalse(log.contains(initialPassword), "登录/建立请求体口令不得进入 access log");
        assertFalse(log.contains(resetPassword), "重置响应一次性口令不得进入 access log");
        assertFalse(log.contains(accessToken), "员工 Authorization 令牌不得进入 access log");
        assertFalse(log.contains(adminAuthorization), "管理员 Authorization 令牌不得进入 access log");
        assertFalse(log.contains("password="), "正常认证 URL 不应带 password 参数");
        assertFalse(log.contains("token="), "正常认证 URL 不应带 token 参数");
        assertFalse(log.contains("initialPassword="), "正常认证 URL 不应带一次性口令参数");
    }

    private HttpResponse<String> postJson(String path, String authorization, Map<String, String> body)
            throws Exception {
        HttpRequest.Builder request = HttpRequest.newBuilder(uri(path))
                .timeout(Duration.ofSeconds(10))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body)));
        if (authorization != null) {
            request.header("Authorization", authorization);
        }
        return http.send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    private HttpResponse<String> get(String path, String authorization) throws Exception {
        return http.send(HttpRequest.newBuilder(uri(path))
                        .timeout(Duration.ofSeconds(10))
                        .header("Authorization", authorization)
                        .GET()
                        .build(),
                HttpResponse.BodyHandlers.ofString());
    }

    private URI uri(String path) {
        return URI.create("http://127.0.0.1:" + port + path);
    }

    private String waitForLog(String probe) throws Exception {
        long deadline = System.nanoTime() + Duration.ofSeconds(10).toNanos();
        while (System.nanoTime() < deadline) {
            if (Files.isDirectory(ACCESS_LOG_DIR)) {
                try (var files = Files.list(ACCESS_LOG_DIR)) {
                    String log = files.filter(path -> path.toString().endsWith(".log"))
                            .map(this::read)
                            .reduce("", (a, b) -> a + b);
                    if (log.contains(probe)) {
                        return log;
                    }
                }
            }
            Thread.sleep(50);
        }
        throw new AssertionError("access log 未在超时内写入探针：" + ACCESS_LOG_DIR);
    }

    private String read(Path path) {
        try {
            return Files.readString(path);
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }
}
