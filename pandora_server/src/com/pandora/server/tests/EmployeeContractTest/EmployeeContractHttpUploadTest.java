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
import org.springframework.boot.resttestclient.TestRestTemplate;
import org.springframework.context.annotation.Import;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.boot.test.web.server.LocalServerPort;

import java.io.ByteArrayOutputStream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 真实 Servlet multipart 传输的上限验收。
 *
 * <p>MockMvc 不经过容器 multipart 解析，这里用随机端口的真实 HTTP 入口验证
 * 20 MiB 合法 PDF 与超一字节请求的行为。
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class EmployeeContractHttpUploadTest {

    @LocalServerPort
    int port;

    @Autowired
    TestRestTemplate rest;

    @Autowired
    ModuleTestConfiguration.TestUsers users;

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

    private ResponseEntity<String> upload(String token, long userId, byte[] content) {
        MultiValueMap<String, Object> body = new LinkedMultiValueMap<>();
        body.add("file", new ByteArrayResource(content) {
            @Override
            public String getFilename() {
                return "contract.pdf";
            }
        });
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.MULTIPART_FORM_DATA);
        headers.setBearerAuth(token);
        return rest.postForEntity("/api/users/" + userId + "/employee-contract-uploads",
                new HttpEntity<>(body, headers), String.class);
    }

    @Test
    @DisplayName("真实传输 20 MiB 成功、超一字节拒绝")
    void realMultipartLimits() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);

        ResponseEntity<String> accepted = upload(token, admin.id(),
                pdf(20 * 1024 * 1024));
        assertEquals(200, accepted.getStatusCode().value(), accepted.getBody());

        ResponseEntity<String> rejected = upload(token, admin.id(),
                pdf(20 * 1024 * 1024 + 1));
        assertTrue(rejected.getStatusCode().is4xxClientError(),
                "expected 4xx, got " + rejected.getStatusCode());
    }
}
