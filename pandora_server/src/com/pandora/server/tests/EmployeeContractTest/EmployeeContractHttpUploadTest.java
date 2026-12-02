package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.schema.Role;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 真实 Servlet multipart 传输的上限验收。
 *
 * <p>MockMvc 不经过容器 multipart 解析，这里用随机端口的真实 HTTP 入口验证
 * 20 MiB 合法 PDF 与超一字节请求的行为。沿用仓库既有随机端口测试的 JDK
 * {@link HttpClient}，按 {@code TestUsers.authorization} 返回的完整
 * {@code Bearer <uuid>} 原样传递，不再次添加 Bearer 前缀。multipart 文件 part
 * 显式带 filename，服务端回执的 fileName 必须是实际传输的文件名。
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "pandora.employee-contract.upload-signing-key="
                + EmployeeContractHttpTest.SIGNING_KEY
})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import({ModuleTestConfiguration.class, EmployeeContractTestOss.Configuration.class})
public class EmployeeContractHttpUploadTest {

    private static final String BOUNDARY = "----PandoraContractBoundary7f3a";
    private static final String FILE_NAME = "contract.pdf";

    @LocalServerPort
    int port;

    @Autowired
    ObjectMapper json;

    @Autowired
    ModuleTestConfiguration.TestUsers users;

    private final HttpClient http = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    private static byte[] pdf(int targetBytes) throws Exception {
        try (PDDocument document = new PDDocument()) {
            document.addPage(new PDPage());
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            document.save(out);
            byte[] base = out.toByteArray();
            if (targetBytes <= base.length) {
                return base;
            }
            byte[] padded = new byte[targetBytes];
            System.arraycopy(base, 0, padded, 0, base.length);
            // 尾部以 % 注释填充，保持 PDF 可解析。
            for (int i = base.length; i < targetBytes; i++) {
                padded[i] = '%';
            }
            return padded;
        }
    }

    private static byte[] multipartBody(byte[] content) {
        byte[] head = ("--" + BOUNDARY + "\r\n"
                + "Content-Disposition: form-data; name=\"file\"; filename=\""
                + FILE_NAME + "\"\r\n"
                + "Content-Type: application/pdf\r\n\r\n")
                .getBytes(StandardCharsets.UTF_8);
        byte[] tail = ("\r\n--" + BOUNDARY + "--\r\n").getBytes(StandardCharsets.UTF_8);
        byte[] body = new byte[head.length + content.length + tail.length];
        System.arraycopy(head, 0, body, 0, head.length);
        System.arraycopy(content, 0, body, head.length, content.length);
        System.arraycopy(tail, 0, body, head.length + content.length, tail.length);
        return body;
    }

    private HttpResponse<String> upload(String authorization, long userId, byte[] content)
            throws Exception {
        HttpRequest request = HttpRequest.newBuilder(URI.create(
                        "http://127.0.0.1:" + port + "/api/users/" + userId
                                + "/employee-contract-uploads"))
                .timeout(Duration.ofMinutes(2))
                .header("Authorization", authorization)
                .header("Content-Type", "multipart/form-data; boundary=" + BOUNDARY)
                .POST(HttpRequest.BodyPublishers.ofByteArray(multipartBody(content)))
                .build();
        return http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    @Test
    @DisplayName("真实传输 20 MiB 成功、超一字节拒绝")
    void realMultipartLimits() throws Exception {
        var admin = users.create(Role.ADMIN);
        String authorization = users.authorization(admin);
        assertTrue(authorization.startsWith("Bearer "), "测试身份必须是完整 Authorization");

        HttpResponse<String> accepted = upload(authorization, admin.id(),
                pdf(20 * 1024 * 1024));
        assertEquals(200, accepted.statusCode(), accepted.body());
        JsonNode acceptedData = json.readTree(accepted.body()).path("data");
        assertFalse(acceptedData.path("uploadReceipt").asText().isBlank(),
                accepted.body());
        assertEquals(20 * 1024 * 1024, acceptedData.path("size").asLong(),
                accepted.body());
        assertEquals(FILE_NAME, acceptedData.path("fileName").asText(),
                "服务端回显文件名必须来自真实 multipart part");

        HttpResponse<String> rejected = upload(authorization, admin.id(),
                pdf(20 * 1024 * 1024 + 1));
        assertEquals(400, rejected.statusCode(), rejected.body());
        assertTrue(rejected.body().contains("20 MiB"), rejected.body());
    }
}
