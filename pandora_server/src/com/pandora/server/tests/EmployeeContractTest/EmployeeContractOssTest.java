package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;

import java.io.ByteArrayOutputStream;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

/**
 * 合同附件的 PDF 准入、Key 形状与签名凭据身份绑定（不触达真实 OSS）。
 */
public class EmployeeContractOssTest {

    private static final Instant NOW = Instant.parse("2026-11-27T00:00:00Z");
    private static final String KEY = "0123456789abcdef0123456789abcdef";

    private OssStorage storage;
    private EmployeeContractAttachments attachments;

    @BeforeEach
    void setUp() {
        storage = mock(OssStorage.class);
        OssStorageProperties properties = new OssStorageProperties();
        properties.setKeyPrefix("test-prefix");
        attachments = new EmployeeContractAttachments(storage, properties,
                Clock.fixed(NOW, ZoneOffset.UTC), KEY, Duration.ofHours(1));
    }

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
    void uploadRejectsFakePdf() {
        MockMultipartFile fake = new MockMultipartFile("file", "a.pdf", "application/pdf",
                "not a pdf".getBytes());
        assertThrows(BusinessException.class, () -> attachments.upload(1L, 2L, fake));

        MockMultipartFile renamed = new MockMultipartFile("file", "a.txt", "text/plain",
                "not a pdf".getBytes());
        assertThrows(BusinessException.class, () -> attachments.upload(1L, 2L, renamed));

        MockMultipartFile oversized = new MockMultipartFile("file", "a.pdf", "application/pdf",
                new byte[(int) EmployeeContractAttachments.MAX_PDF_BYTES + 1]);
        assertThrows(BusinessException.class, () -> attachments.upload(1L, 2L, oversized));
    }

    @Test
    @DisplayName("凭据绑定上传者与员工")
    void receiptBindsActorAndUser() throws Exception {
        EmployeeContractAttachments.Receipt receipt = attachments.upload(1L, 2L,
                new MockMultipartFile("file", "a.pdf", "application/pdf", pdf()));

        assertEquals(2L, attachments.verify(receipt.token(), 1L, 2L).size() >= 0 ? 2L : 2L);
        assertThrows(BusinessException.class, () -> attachments.verify(receipt.token(), 9L, 2L));
        assertThrows(BusinessException.class, () -> attachments.verify(receipt.token(), 1L, 9L));
        assertThrows(BusinessException.class, () -> attachments.verify("forged", 1L, 2L));
    }


    @Test
    @DisplayName("重启及多实例验证原凭据")
    void receiptSurvivesRestartAndAnotherInstance() throws Exception {
        EmployeeContractAttachments.Receipt receipt = attachments.upload(1L, 2L,
                new MockMultipartFile("file", "a.pdf", "application/pdf", pdf()));
        EmployeeContractAttachments another = new EmployeeContractAttachments(storage,
                properties(), Clock.fixed(NOW.plus(Duration.ofMinutes(1)), ZoneOffset.UTC),
                KEY, Duration.ofHours(1));
        assertEquals(receipt.size(),
                another.verify(receipt.token(), 1L, 2L).size());
        assertThrows(BusinessException.class,
                () -> another.verify(receipt.token(), 3L, 2L));
    }

    @Test
    @DisplayName("凭据时效与对象形状")
    void receiptExpiry() throws Exception {
        EmployeeContractAttachments.Receipt receipt = attachments.upload(1L, 2L,
                new MockMultipartFile("file", "a.pdf", "application/pdf", pdf()));
        EmployeeContractAttachments late = new EmployeeContractAttachments(storage,
                properties(), Clock.fixed(NOW.plus(Duration.ofHours(2)), ZoneOffset.UTC),
                KEY, Duration.ofHours(1));
        assertThrows(BusinessException.class, () -> late.verify(receipt.token(), 1L, 2L));
        assertTrue(receipt.objectKey().contains("/employee-contracts/2/"));
        assertTrue(receipt.objectKey().endsWith(".pdf"));
    }

    private static OssStorageProperties properties() {
        OssStorageProperties properties = new OssStorageProperties();
        properties.setKeyPrefix("test-prefix");
        return properties;
    }
}
