package com.pandora.server.tests.SecurityTest;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import com.pandora.server.tests.EmployeeContractTest.EmployeeContractTestOss;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockMultipartHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.asyncDispatch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

/** FILE-01..11：头像与劳动合同上传、大小限制、文件名、凭据、下载与伪装内容边界。 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.config.import=",
        "pandora.employee-contract.upload-signing-key=0123456789abcdef0123456789abcdef"
})
@AutoConfigureMockMvc
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import({ModuleTestConfiguration.class, EmployeeContractTestOss.Configuration.class})
public class SecurityFileTest extends SyntheticSecuritySupport {
    private static final String SIGNING_KEY = "0123456789abcdef0123456789abcdef";
    private static final int AVATAR_LIMIT = 2 * 1024 * 1024;
    private static final int CONTRACT_LIMIT = 20 * 1024 * 1024;

    @LocalServerPort int port;
    @Autowired EmployeeContractTestOss.MemoryOssStorage storage;
    @Autowired EmployeeContractAttachments attachments;
    @Autowired OssStorageProperties ossProperties;

    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();

    @AfterEach
    void cleanup() {
        users.cleanupDatabase();
        storage.close();
    }

    private String uniq(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private byte[] png(int width, int height) throws Exception {
        BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = image.createGraphics();
        try {
            g.setColor(new Color(0x33, 0x88, 0xcc));
            g.fillRect(0, 0, width, height);
        } finally {
            g.dispose();
        }
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        assertThat(ImageIO.write(image, "png", out)).isTrue();
        return out.toByteArray();
    }

    private byte[] pdf(int targetBytes) throws Exception {
        try (PDDocument document = new PDDocument()) {
            document.addPage(new PDPage());
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            document.save(out);
            byte[] base = out.toByteArray();
            if (targetBytes <= base.length) return base;
            byte[] padded = new byte[targetBytes];
            System.arraycopy(base, 0, padded, 0, base.length);
            for (int i = base.length; i < targetBytes; i++) padded[i] = '%';
            return padded;
        }
    }

    private byte[] pad(byte[] base, int size) {
        byte[] bytes = new byte[size];
        System.arraycopy(base, 0, bytes, 0, Math.min(base.length, size));
        return bytes;
    }

    private R uploadAvatar(UserFact user, byte[] bytes, String filename, String declaredType) throws Exception {
        return perform(multipart("/api/profile/avatar")
                .file(new MockMultipartFile("file", filename, declaredType, bytes))
                .header("Authorization", auth(user)));
    }

    private R uploadContract(UserFact actor, long targetUserId, byte[] bytes, String filename) throws Exception {
        return perform(multipart("/api/users/" + targetUserId + "/employee-contract-uploads")
                .file(new MockMultipartFile("file", filename, "application/pdf", bytes))
                .header("Authorization", auth(actor)));
    }

    private R createContract(UserFact actor, long targetUserId, String contractNo, String termType,
                             LocalDate signed, LocalDate starts, LocalDate ends, String receipt) throws Exception {
        return jsonCallAs(actor, post("/api/users/" + targetUserId + "/employee-contracts"),
                new EmployeeContractDtos.CreateRequest(contractNo, termType, signed, starts, ends, receipt));
    }

    private byte[] downloadContract(UserFact actor, long userId, long contractId) throws Exception {
        MvcResult started = mvc.perform(get("/api/users/" + userId + "/employee-contracts/" + contractId + "/attachment")
                        .header("Authorization", auth(actor)))
                .andReturn();
        assertThat(started.getRequest().isAsyncStarted()).isTrue();
        MvcResult done = mvc.perform(asyncDispatch(started)).andReturn();
        assertThat(done.getResponse().getStatus()).isEqualTo(200);
        return done.getResponse().getContentAsByteArray();
    }

    private long setupContract(UserFact admin, UserFact target, byte[] pdfBytes, String contractNo) throws Exception {
        R up = uploadContract(admin, target.id(), pdfBytes, "contract.pdf");
        assertThat(up.status()).isEqualTo(200);
        String receipt = up.data().path("uploadReceipt").asText();
        R create = createContract(admin, target.id(), contractNo, "INDEFINITE",
                LocalDate.of(2030, 1, 1), LocalDate.of(2030, 1, 1), null, receipt);
        assertThat(create.status()).isEqualTo(200);
        return create.data().path("contractId").asLong();
    }

    private List<String> storageKeys() {
        List<String> keys = new ArrayList<>();
        for (OssStorage.Entry e : storage.list("", null, 1000).entries()) keys.add(e.key());
        return keys;
    }

    @Test
    @DisplayName("FILE-01 正常头像上传与本人读取")
    void file01AvatarUploadRead() throws Exception {
        UserFact employee = user(Role.EMPLOYEE);
        R uploaded = uploadAvatar(employee, png(64, 64), "avatar.png", "image/png");
        assertThat(uploaded.status()).isEqualTo(200);
        String url = uploaded.data().path("avatarUrl").asText();
        assertThat(url).startsWith("/api/users/" + employee.id() + "/avatar?v=").doesNotContain("avatars/");
        R read = callAs(employee, get("/api/users/" + employee.id() + "/avatar"));
        assertThat(read.status()).isEqualTo(200);
        assertThat(read.raw().getResponse().getContentType()).isEqualTo("image/png");
        assertThat(read.raw().getResponse().getContentAsByteArray()).isNotEmpty();
        assertThat(jdbc.queryForObject("select avatar_object_key from app_user where user_id=?",
                String.class, employee.id())).isNotBlank();
    }

    @Test
    @DisplayName("FILE-02 头像声明类型与实际内容不符")
    void file02AvatarTypeMismatch() throws Exception {
        UserFact employee = user(Role.EMPLOYEE);
        assertThat(uploadAvatar(employee, png(48, 48), "avatar.png", "image/png").status()).isEqualTo(200);
        String keyBefore = jdbc.queryForObject("select avatar_object_key from app_user where user_id=?",
                String.class, employee.id());
        int sizeBefore = storage.size();
        R bad = uploadAvatar(employee, "not an image but declared png".getBytes(StandardCharsets.UTF_8), "fake.png", "image/png");
        assertThat(bad.status()).isEqualTo(400);
        assertThat(bad.text()).doesNotContain("Exception").doesNotContain("at com.");
        assertThat(jdbc.queryForObject("select avatar_object_key from app_user where user_id=?",
                String.class, employee.id())).isEqualTo(keyBefore);
        assertThat(storage.size()).isEqualTo(sizeBefore);
    }

    @Test
    @DisplayName("FILE-03 合同超过 20 MiB 上限")
    void file03ContractOverLimit() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE);
        byte[] over = new byte[CONTRACT_LIMIT + 1];
        byte[] head = pdf(1);
        System.arraycopy(head, 0, over, 0, head.length);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        int storageBefore = storage.size();
        R result = uploadContract(admin, target.id(), over, "over-limit.pdf");
        assertThat(result.status()).as("bytes=%d limit=%d", over.length, CONTRACT_LIMIT).isEqualTo(400);
        assertThat(result.text()).doesNotContain("Exception").doesNotContain("at com.").doesNotContain("contract-test/");
        assertThat(jdbc.queryForObject("select count(*) from employee_contract", Long.class)).isEqualTo(contractsBefore);
        assertThat(storage.size()).isEqualTo(storageBefore);
    }

    @Test
    @DisplayName("FILE-04 无合同管理权员工不能为他人上传")
    void file04ContractUploadNoPermission() throws Exception {
        UserFact employee = user(Role.EMPLOYEE), target = user(Role.EMPLOYEE);
        int storageBefore = storage.size();
        long auditBefore = jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='EMPLOYEE_CONTRACT_UPLOAD' and success=true and actor_user_id=?",
                Long.class, employee.id());
        R denied = uploadContract(employee, target.id(), pdf(1), "contract.pdf");
        assertThat(denied.status()).isEqualTo(403);
        assertThat(denied.text()).doesNotContain("uploadReceipt").doesNotContain("contract-test/");
        assertThat(storage.size()).isEqualTo(storageBefore);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, target.id())).isZero();
        assertThat(jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='EMPLOYEE_CONTRACT_UPLOAD' and success=true and actor_user_id=?",
                Long.class, employee.id())).isEqualTo(auditBefore);
    }

    @Test
    @DisplayName("FILE-05 无下载权限账号请求合同附件被拒")
    void file05AttachmentNoPermission() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE), outsider = user(Role.EMPLOYEE);
        long contractId = setupContract(admin, target, pdf(1), "HT-FILE05-" + uniq("c"));
        R denied = callAs(outsider, get("/api/users/" + target.id() + "/employee-contracts/" + contractId + "/attachment"));
        assertThat(denied.status()).isIn(403, 404);
        assertThat(denied.text()).doesNotContain("%PDF").doesNotContain("contract-test/").doesNotContain("http");
        R targetDenied = callAs(target, get("/api/users/" + target.id() + "/employee-contracts/" + contractId + "/attachment"));
        assertThat(targetDenied.status()).isEqualTo(403);
    }

    @Test
    @DisplayName("FILE-06 有权限账号直连下载受控合同附件")
    void file06AttachmentAllowed() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE);
        byte[] original = pdf(2);
        String contractNo = "HT/2026:006-" + uniq("x");
        long contractId = setupContract(admin, target, original, contractNo);
        MvcResult started = mvc.perform(get("/api/users/" + target.id() + "/employee-contracts/" + contractId + "/attachment")
                        .header("Authorization", auth(admin)))
                .andReturn();
        assertThat(started.getRequest().isAsyncStarted()).isTrue();
        MvcResult done = mvc.perform(asyncDispatch(started)).andReturn();
        assertThat(done.getResponse().getStatus()).isEqualTo(200);
        assertThat(done.getResponse().getContentType()).isEqualTo("application/pdf");
        String disposition = done.getResponse().getHeader("Content-Disposition");
        assertThat(disposition).startsWith("attachment;").doesNotContain("..").doesNotContain("contract-test/");
        assertThat(done.getResponse().getContentAsByteArray()).isEqualTo(original);
        String bodyText = new String(done.getResponse().getContentAsByteArray(), StandardCharsets.ISO_8859_1);
        assertThat(bodyText).doesNotContain("contract-test/").doesNotContain("http");
    }

    @Test
    @DisplayName("FILE-07 头像 2 MiB 与合同 20 MiB 恰好上限成功")
    void file07ExactLimit() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE);
        byte[] exactAvatar = pad(png(64, 64), AVATAR_LIMIT);
        assertThat(exactAvatar.length).isEqualTo(AVATAR_LIMIT);
        R avatar = uploadAvatar(target, exactAvatar, "exact.png", "image/png");
        assertThat(avatar.status()).isEqualTo(200);
        assertThat(avatar.data().path("avatarUrl").asText()).startsWith("/api/users/" + target.id() + "/avatar?v=");

        byte[] exactPdf = pdf(CONTRACT_LIMIT);
        assertThat(exactPdf.length).isEqualTo(CONTRACT_LIMIT);
        R upload = uploadContract(admin, target.id(), exactPdf, "exact-limit.pdf");
        assertThat(upload.status()).isEqualTo(200);
        assertThat(upload.data().path("size").asLong()).isEqualTo(CONTRACT_LIMIT);
        String receipt = upload.data().path("uploadReceipt").asText();
        assertThat(receipt).isNotBlank();
        R created = createContract(admin, target.id(), "HT-FILE07-" + uniq("c"), "INDEFINITE",
                LocalDate.of(2032, 1, 1), LocalDate.of(2032, 1, 1), null, receipt);
        assertThat(created.status()).isEqualTo(200);
        assertThat(created.data().path("attachmentName").asText()).isNotBlank();
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, target.id())).isEqualTo(1);
    }

    @Test
    @DisplayName("FILE-08 危险文件名在头像与合同入口不产生路径穿越")
    void file08FilenamePathBoundaries() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE);
        List<String> names = List.of("../../evil.png", "..\\..\\evil.png", "%2e%2e%2fevil.png",
                "/absolute/evil.png", "a\u0000b.png", "double.php.png", "", "x".repeat(300) + ".png");
        for (String filename : names) {
            R avatar = uploadAvatar(target, png(32, 32), filename, "image/png");
            assertThat(avatar.status()).isIn(200, 400);
            if (avatar.status() == 200) {
                String key = jdbc.queryForObject("select avatar_object_key from app_user where user_id=?",
                        String.class, target.id());
                assertThat(key).startsWith("avatars/" + target.id() + "/").doesNotContain("..").doesNotContain("evil")
                        .doesNotContain("double.php").doesNotContain("/absolute");
                assertThat(avatar.text()).doesNotContain(key).doesNotContain("avatars/");
            }
            R contract = uploadContract(admin, target.id(), pdf(1), filename);
            assertThat(contract.status()).isIn(200, 400);
            if (contract.status() == 200) {
                assertThat(contract.text()).doesNotContain("contract-test/").doesNotContain("objectKey");
            }
        }
        for (String key : storageKeys()) {
            assertThat(key).doesNotContain("..").doesNotContain("\\").doesNotContain("/absolute/")
                    .doesNotContain("\u0000");
        }
        // 第一次成功上传的对象仍在存储中，后续上传使用新键，不覆盖已有对象
        assertThat(storage.size()).isGreaterThanOrEqualTo(1);
    }

    @Test
    @DisplayName("FILE-09 大小边界与 multipart 畸形/容器上限")
    void file09SizeAndMultipartBoundaries() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE);
        byte[] pngBase = png(64, 64);
        byte[] pdfBase = pdf(1);
        // 头像：0、1、上限-1 成功；上限+1 拒绝
        assertThat(uploadAvatar(target, new byte[0], "zero.png", "image/png").status()).isEqualTo(400);
        assertThat(uploadAvatar(target, new byte[]{1}, "one.png", "image/png").status()).isEqualTo(400);
        assertThat(uploadAvatar(target, pad(pngBase, AVATAR_LIMIT - 1), "a.png", "image/png").status()).isEqualTo(200);
        assertThat(uploadAvatar(target, pad(pngBase, AVATAR_LIMIT), "a.png", "image/png").status()).isEqualTo(200);
        assertThat(uploadAvatar(target, pad(pngBase, AVATAR_LIMIT + 1), "a.png", "image/png").status()).isEqualTo(400);
        // 合同：0、1 拒绝；上限-1、上限成功；上限+1 拒绝
        assertThat(uploadContract(admin, target.id(), new byte[0], "zero.pdf").status()).isEqualTo(400);
        assertThat(uploadContract(admin, target.id(), new byte[]{1}, "one.pdf").status()).isEqualTo(400);
        assertThat(uploadContract(admin, target.id(), pdf(CONTRACT_LIMIT - 1), "a.pdf").status()).isEqualTo(200);
        assertThat(uploadContract(admin, target.id(), pdf(CONTRACT_LIMIT), "a.pdf").status()).isEqualTo(200);
        assertThat(uploadContract(admin, target.id(), pdf(CONTRACT_LIMIT + 1), "a.pdf").status()).isEqualTo(400);
        // 缺失文件字段
        assertThat(perform(multipart("/api/profile/avatar").header("Authorization", auth(target))).status()).isEqualTo(400);
        assertThat(perform(multipart("/api/users/" + target.id() + "/employee-contract-uploads")
                .header("Authorization", auth(admin))).status()).isEqualTo(400);
        // 重复文件字段与多文件字段：畸形 multipart 必须返回 4xx，不得成功落库
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        int storageBefore = storage.size();
        MockMultipartHttpServletRequestBuilder dupAvatar = multipart("/api/profile/avatar");
        dupAvatar.file(new MockMultipartFile("file", "a.png", "image/png", pngBase));
        dupAvatar.file(new MockMultipartFile("file", "b.png", "image/png", pngBase));
        R duplicate = perform(dupAvatar.header("Authorization", auth(target)));
        assertThat(duplicate.status()).isIn(400, 413);
        assertThat(storage.size()).isEqualTo(storageBefore);
        MockMultipartHttpServletRequestBuilder multiContract = multipart("/api/users/" + target.id() + "/employee-contract-uploads");
        multiContract.file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfBase));
        multiContract.file(new MockMultipartFile("other", "b.pdf", "application/pdf", pdfBase));
        R multi = perform(multiContract.header("Authorization", auth(admin)));
        assertThat(multi.status()).isIn(400, 413);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract", Long.class)).isEqualTo(contractsBefore);
        assertThat(storage.size()).isEqualTo(storageBefore);

        // 容器 21MB 单文件与 22MB 请求上限：走真实 HTTP 服务器
        UserFact realAdmin = user(Role.ADMIN);
        String authorization = auth(realAdmin);
        String boundary = "----SecurityFileBoundary7f3a";
        // 单文件超过容器 21MB（使用合同上传入口，避免 2 MiB 业务上限先行判断）
        byte[] overContainer = new byte[21 * 1024 * 1024 + 1024];
        HttpResponse<String> tooLargeFile = postMultipart(authorization,
                "/api/users/" + realAdmin.id() + "/employee-contract-uploads", boundary,
                List.of(new Part("file", "big.pdf", "application/pdf", overContainer)));
        assertThat(tooLargeFile.statusCode()).isIn(400, 413);
        // multipart 总大小超过 22MB：小文件 + 超长普通字段
        byte[] tinyPdf = pdf(1);
        byte[] hugeField = new byte[22 * 1024 * 1024];
        java.util.Arrays.fill(hugeField, (byte) 'a');
        HttpResponse<String> tooLargeRequest = postMultipart(authorization,
                "/api/users/" + realAdmin.id() + "/employee-contract-uploads", boundary,
                List.of(new Part("file", "a.pdf", "application/pdf", tinyPdf),
                        new Part("padding", null, null, hugeField)));
        assertThat(tooLargeRequest.statusCode()).isIn(400, 413);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, realAdmin.id())).isZero();
    }

    private record Part(String name, String filename, String contentType, byte[] bytes) {}

    private HttpResponse<String> postMultipart(String authorization, String path, String boundary, List<Part> parts)
            throws Exception {
        ByteArrayOutputStream body = new ByteArrayOutputStream();
        for (Part part : parts) {
            StringBuilder head = new StringBuilder("--").append(boundary).append("\r\n");
            head.append("Content-Disposition: form-data; name=\"").append(part.name()).append("\"");
            if (part.filename() != null) head.append("; filename=\"").append(part.filename()).append("\"");
            head.append("\r\n");
            if (part.contentType() != null) head.append("Content-Type: ").append(part.contentType()).append("\r\n");
            head.append("\r\n");
            body.write(head.toString().getBytes(StandardCharsets.UTF_8));
            body.write(part.bytes());
            body.write("\r\n".getBytes(StandardCharsets.UTF_8));
        }
        body.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + path))
                .timeout(Duration.ofMinutes(2))
                .header("Authorization", authorization)
                .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                .POST(HttpRequest.BodyPublishers.ofByteArray(body.toByteArray()))
                .build();
        return http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    @Test
    @DisplayName("FILE-10 上传凭据幂等、篡改、过期、跨操作者与伪造对象键")
    void file10UploadReceiptAndAttachmentBoundaries() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE), other = user(Role.EMPLOYEE);
        byte[] content = pdf(1);
        R upload = uploadContract(admin, target.id(), content, "contract.pdf");
        assertThat(upload.status()).isEqualTo(200);
        String receipt = upload.data().path("uploadReceipt").asText();
        String contractNo = "HT-FILE10-" + uniq("c");
        LocalDate signed = LocalDate.of(2030, 1, 1), starts = LocalDate.of(2030, 1, 1);
        R first = createContract(admin, target.id(), contractNo, "INDEFINITE", signed, starts, null, receipt);
        assertThat(first.status()).isEqualTo(200);
        long contractId = first.data().path("contractId").asLong();
        long auditsAfterFirst = jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='EMPLOYEE_CONTRACT_CREATE' and success=true and target_id=?",
                Long.class, contractId);

        // 同凭证同字段幂等重试
        R retry = createContract(admin, target.id(), contractNo, "INDEFINITE", signed, starts, null, receipt);
        assertThat(retry.status()).isEqualTo(200);
        assertThat(retry.data().path("contractId").asLong()).isEqualTo(contractId);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, target.id())).isEqualTo(1);
        assertThat(jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='EMPLOYEE_CONTRACT_CREATE' and success=true and target_id=?",
                Long.class, contractId)).isEqualTo(auditsAfterFirst);

        // 同凭证改字段 -> 409/400，无新记录
        R changed = createContract(admin, target.id(), contractNo + "-changed", "INDEFINITE", signed, starts, null, receipt);
        assertThat(changed.status()).isIn(400, 409);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, target.id())).isEqualTo(1);

        // 同凭证换目标 -> 拒绝
        R otherTarget = createContract(admin, other.id(), contractNo, "INDEFINITE", signed, starts, null, receipt);
        assertThat(otherTarget.status()).isIn(400, 403, 409);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, other.id())).isZero();

        // 篡改凭据、伪造凭据与过期凭据
        String tampered = receipt.substring(0, receipt.length() - 2) + (receipt.endsWith("aa") ? "bb" : "aa");
        assertThat(createContract(admin, other.id(), uniq("HT-TAMPER"), "INDEFINITE", signed, starts, null, tampered).status())
                .isIn(400, 403);
        assertThat(createContract(admin, other.id(), uniq("HT-FAKE"), "INDEFINITE", signed, starts, null, "forged.object.key.signature").status())
                .isIn(400, 403);
        EmployeeContractAttachments expiredSigner = new EmployeeContractAttachments(
                storage, ossProperties, Clock.fixed(Instant.parse("2026-01-01T00:00:00Z"), ZoneOffset.UTC),
                SIGNING_KEY, Duration.ofHours(1));
        EmployeeContractAttachments.Receipt expired = expiredSigner.upload(admin.id(), other.id(),
                new MockMultipartFile("file", "expired.pdf", "application/pdf", content));
        R expiredCreate = createContract(admin, other.id(), uniq("HT-EXPIRED"), "INDEFINITE", signed, starts, null, expired.token());
        assertThat(expiredCreate.status()).isIn(400, 403);

        // 跨操作者凭证：为其他 actor 签发，由 admin 提交
        EmployeeContractAttachments foreignSigner = new EmployeeContractAttachments(
                storage, ossProperties, Clock.systemUTC(), SIGNING_KEY, Duration.ofHours(1));
        EmployeeContractAttachments.Receipt foreign = foreignSigner.upload(admin.id() + 7, other.id(),
                new MockMultipartFile("file", "foreign.pdf", "application/pdf", content));
        assertThat(createContract(admin, other.id(), uniq("HT-FOREIGN"), "INDEFINITE", signed, starts, null, foreign.token()).status())
                .isIn(400, 403);

        // 伪造对象键字段不参与入库
        String forgedKey = "contract-test/employee-contracts/" + other.id() + "/forged.pdf";
        R forged = jsonCallAs(admin, post("/api/users/" + other.id() + "/employee-contracts"),
                "{\"contractNo\":\"" + uniq("HT-KEY") + "\",\"termType\":\"INDEFINITE\","
                        + "\"signedOn\":\"2030-01-01\",\"startsOn\":\"2030-01-01\",\"endsOn\":null,"
                        + "\"uploadReceipt\":\"" + receipt + "\",\"attachmentObjectKey\":\"" + forgedKey + "\"}");
        assertThat(forged.status()).isIn(400, 403, 409);
        assertThat(jdbc.queryForObject("select count(*) from employee_contract where user_id=?", Long.class, other.id())).isZero();

        // 合法附件下载正向与无权限拒绝
        assertThat(downloadContract(admin, target.id(), contractId)).isEqualTo(content);
        R denied = callAs(other, get("/api/users/" + target.id() + "/employee-contracts/" + contractId + "/attachment"));
        assertThat(denied.status()).isEqualTo(403);
        assertThat(denied.text()).doesNotContain("%PDF").doesNotContain("contract-test/");
    }

    @Test
    @DisplayName("FILE-11 下载响应头与伪装主动内容拒绝")
    void file11DownloadHeadersAndDisguisedContent() throws Exception {
        UserFact admin = user(Role.ADMIN), target = user(Role.EMPLOYEE);
        assertThat(uploadAvatar(target, png(48, 48), "avatar.png", "image/png").status()).isEqualTo(200);
        R avatarRead = callAs(target, get("/api/users/" + target.id() + "/avatar"));
        assertThat(avatarRead.status()).isEqualTo(200);
        assertThat(avatarRead.raw().getResponse().getContentType()).isEqualTo("image/png");
        assertThat(avatarRead.raw().getResponse().getHeader("X-Content-Type-Options")).isEqualTo("nosniff");

        long contractId = setupContract(admin, target, pdf(1), "HT-FILE11-" + uniq("c"));
        MvcResult started = mvc.perform(get("/api/users/" + target.id() + "/employee-contracts/" + contractId + "/attachment")
                        .header("Authorization", auth(admin))).andReturn();
        MvcResult done = mvc.perform(asyncDispatch(started)).andReturn();
        assertThat(done.getResponse().getStatus()).isEqualTo(200);
        assertThat(done.getResponse().getContentType()).isEqualTo("application/pdf");
        assertThat(done.getResponse().getHeader("Content-Disposition")).startsWith("attachment;");
        assertThat(done.getResponse().getHeader("X-Content-Type-Options")).isEqualTo("nosniff");
        assertThat(new String(done.getResponse().getContentAsByteArray(), StandardCharsets.ISO_8859_1))
                .doesNotContain("contract-test/");

        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        int storageBefore = storage.size();
        byte[] html = "<html><script>alert(1)</script></html>".getBytes(StandardCharsets.UTF_8);
        byte[] svg = "<svg xmlns=\"http://www.w3.org/2000/svg\"><script>alert(1)</script></svg>".getBytes(StandardCharsets.UTF_8);
        R disguisedAvatarHtml = uploadAvatar(target, html, "a.png", "image/png");
        R disguisedAvatarSvg = uploadAvatar(target, svg, "a.svg", "image/svg+xml");
        assertThat(disguisedAvatarHtml.status()).isEqualTo(400);
        assertThat(disguisedAvatarSvg.status()).isEqualTo(400);
        R disguisedPdfHtml = uploadContract(admin, target.id(), html, "fake.pdf");
        R disguisedPdfScript = uploadContract(admin, target.id(), "%PDF-1.4\n<script>alert(1)</script>".getBytes(StandardCharsets.UTF_8), "fake2.pdf");
        assertThat(disguisedPdfHtml.status()).isEqualTo(400);
        assertThat(disguisedPdfScript.status()).isEqualTo(400);
        for (R r : List.of(disguisedAvatarHtml, disguisedAvatarSvg, disguisedPdfHtml, disguisedPdfScript)) {
            assertThat(r.text()).doesNotContain("contract-test/").doesNotContain("avatars/").doesNotContain("Exception");
        }
        assertThat(jdbc.queryForObject("select count(*) from employee_contract", Long.class)).isEqualTo(contractsBefore);
        assertThat(storage.size()).isEqualTo(storageBefore);
    }
}
