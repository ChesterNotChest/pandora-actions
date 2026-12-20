package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractStatus;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.io.ByteArrayOutputStream;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.EnumMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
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
@Import({ModuleTestConfiguration.class, EmployeeContractTestOss.Configuration.class})
public class EmployeeContractHttpTest {

    static final String SIGNING_KEY = "0123456789abcdef0123456789abcdef";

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
        String body = json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                contractNo, termType, signedOn, startsOn, endsOn, receipt));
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
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 12, 31), receipt));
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
                                expired.token()))))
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
                                foreign.token()))))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(employee.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                                "OTHER-TARGET", "FIXED", LocalDate.of(2031, 1, 1),
                                LocalDate.of(2031, 1, 1), LocalDate.of(2031, 12, 31), receipt))))
                .andExpect(status().isBadRequest());
        // 任意客户端对象字段不参与入库；契约只接受签名凭据内的对象。
        String freshReceipt = upload(admin.id(), token, pdf(1), "arbitrary.pdf");
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"contractNo":"ARBITRARY","termType":"FIXED",
                                 "signedOn":"2031-01-01","startsOn":"2031-01-01",
                                 "endsOn":"2031-12-31","uploadReceipt":"%s",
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
                                                "forbidden-receipt"))))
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
        long before = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long audits = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        byte[] bytes = pdf(1);
        MvcResult uploaded = mvc.perform(multipart(ONBOARDING_UPLOAD)
                        .file(new MockMultipartFile("file", "first.pdf", "application/pdf", bytes))
                        .header("Authorization", users.authorization(admin)))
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
                        .header("Authorization", users.authorization(admin))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"uploadReceipt\":\"" + receipt + "x\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        assertEquals(before, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(audits, jdbc.queryForObject("select count(*) from business_audit_log", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));
    }

    @Test
    void pendingReceiptScopeAndRoleMatrix() throws Exception {
        for (Role role : Role.values()) {
            if (role == Role.ADMIN) continue;
            var actor = users.create(role);
            mvc.perform(multipart(ONBOARDING_UPLOAD)
                            .file(new MockMultipartFile("file", "first.pdf", "application/pdf", pdf(1)))
                            .header("Authorization", users.authorization(actor)))
                    .andExpect(status().isForbidden());
        }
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

        mvc.perform(post("/api/employee-contract-recognitions")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"uploadReceipt\":\"" + legacyReceipt + "\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());

        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        long contractsBefore = jdbc.queryForObject("select count(*) from employee_contract", Long.class);
        mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(onboardingContract(pendingReceipt))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.uploadReceipt").exists());
        assertEquals(usersBefore, jdbc.queryForObject("select count(*) from app_user", Long.class));
        assertEquals(contractsBefore, jdbc.queryForObject("select count(*) from employee_contract", Long.class));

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
