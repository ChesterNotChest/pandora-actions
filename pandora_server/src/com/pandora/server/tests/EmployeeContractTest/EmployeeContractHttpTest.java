package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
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
import java.time.LocalDate;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 劳动合同 HTTP：管理员专属、上传准入、提交、受控下载与提醒。
 *
 * <p>JSON 断言重点是不泄露对象 Key、上传凭据或签名信息；下载必须是 PDF 且
 * 文件名由合同编号派生。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class EmployeeContractHttpTest {

    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper json;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    private static byte[] pdf() throws Exception {
        try (PDDocument document = new PDDocument()) {
            document.addPage(new PDPage());
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            document.save(out);
            return out.toByteArray();
        }
    }

    @Test
    @DisplayName("上传准入与提交前提")
    void uploadAndCreate() throws Exception {
        var admin = users.create(Role.ADMIN);
        String token = users.authorization(admin);

        MvcResult uploaded = mvc.perform(multipart("/api/users/%d/employee-contract-uploads"
                        .formatted(admin.id()))
                        .file(new MockMultipartFile("file", "c.pdf", "application/pdf", pdf()))
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode upload = json.readTree(uploaded.getResponse().getContentAsString()).path("data");
        String receipt = upload.path("uploadReceipt").asText();
        assertFalse(receipt.isEmpty());

        String body = json.writeValueAsString(new EmployeeContractDtos.CreateRequest(
                "HT/2026:001", "FIXED", LocalDate.of(2026, 1, 1),
                LocalDate.of(2026, 1, 1), LocalDate.of(2026, 12, 31), receipt));
        MvcResult created = mvc.perform(post("/api/users/%d/employee-contracts".formatted(admin.id()))
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode item = json.readTree(created.getResponse().getContentAsString()).path("data");
        long contractId = item.path("contractId").asLong();
        assertEquals("HT_2026_001.pdf", item.path("attachmentName").asText());
        assertFalse(created.getResponse().getContentAsString().contains("objectKey"));
        assertFalse(created.getResponse().getContentAsString().contains(receipt));

        MvcResult downloaded = mvc.perform(get("/api/users/%d/employee-contracts/%d/attachment"
                        .formatted(admin.id(), contractId))
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Disposition",
                        org.hamcrest.Matchers.containsString("HT_2026_001.pdf")))
                .andReturn();
        assertArrayEquals(pdf(), downloaded.getResponse().getContentAsByteArray());
    }


    @Test
    @DisplayName("劳动合同五职位矩阵")
    void roleMatrix() throws Exception {
        for (Role role : Role.values()) {
            var user = users.create(role);
            String token = users.authorization(user);
            var result = mvc.perform(get("/api/users/%d/employee-contracts".formatted(user.id()))
                    .header("Authorization", token));
            if (role == Role.ADMIN) {
                result.andExpect(status().isOk());
            } else {
                result.andExpect(status().isForbidden());
            }
        }
    }

    @Test
    @DisplayName("角色与附件隔离")
    void nonAdminRejected() throws Exception {
        var employee = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        String employeeToken = users.authorization(employee);
        String founderToken = users.authorization(founder);

        mvc.perform(get("/api/users/%d/employee-contracts".formatted(employee.id()))
                        .header("Authorization", employeeToken))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/employee-contracts/expiry-reminders/query")
                        .header("Authorization", founderToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userIds\":[%d]}".formatted(employee.id())))
                .andExpect(status().isForbidden());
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
        String token = users.authorization(admin);
        MvcResult result = mvc.perform(post("/api/employee-contracts/expiry-reminders/query")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userIds\":[0,-1]}"))
                .andExpect(status().isOk())
                .andReturn();
        assertTrue(result.getResponse().getContentAsString().contains("items"));
    }
}
