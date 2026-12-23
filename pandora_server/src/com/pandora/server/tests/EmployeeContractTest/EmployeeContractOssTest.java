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
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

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

        assertEquals(receipt.size(), attachments.verify(receipt.token(), 1L, 2L).size());
        assertThrows(BusinessException.class, () -> attachments.verify(receipt.token(), 9L, 2L));
        assertThrows(BusinessException.class, () -> attachments.verify(receipt.token(), 1L, 9L));
        assertThrows(BusinessException.class, () -> attachments.verify("forged", 1L, 2L));

        // 改动已签名载荷（员工 id）但保留原签名，必须拒绝。
        String[] parts = receipt.token().split("\\.", 2);
        String payload = new String(Base64.getUrlDecoder().decode(parts[0]),
                StandardCharsets.UTF_8).replace("|2|", "|3|");
        String tampered = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(payload.getBytes(StandardCharsets.UTF_8)) + "." + parts[1];
        assertThrows(BusinessException.class, () -> attachments.verify(tampered, 1L, 2L));
    }


    @Test
    @DisplayName("重启及多实例验证原凭据")
    void receiptSurvivesRestartAndAnotherInstance() throws Exception {
        EmployeeContractAttachments.Receipt receipt = attachments.upload(1L, 2L,
                new MockMultipartFile("file", "a.pdf", "application/pdf", pdf()));
        EmployeeContractAttachments another = new EmployeeContractAttachments(storage,
                properties(), Clock.fixed(NOW.plus(Duration.ofMinutes(1)), ZoneOffset.UTC),
                KEY, Duration.ofHours(1));
        EmployeeContractAttachments.Uploaded verified =
                another.verify(receipt.token(), 1L, 2L);
        assertEquals(receipt.size(), verified.size());
        assertEquals(receipt.expiresAt(), verified.expiresAt(),
                "跨实例验签不得延长原凭据有效期");
        assertThrows(BusinessException.class,
                () -> another.verify(receipt.token(), 3L, 2L));
    }

    @Test
    @DisplayName("缺少对象存储时附件操作明确失败")
    void missingStorageFailsExplicitly() throws Exception {
        EmployeeContractAttachments noStorage = new EmployeeContractAttachments(
                (OssStorage) null, (OssStorageProperties) null,
                Clock.fixed(NOW, ZoneOffset.UTC), KEY, Duration.ofHours(1));
        BusinessException upload = assertThrows(BusinessException.class,
                () -> noStorage.upload(1L, 2L, new MockMultipartFile("file", "a.pdf",
                        "application/pdf", pdf())));
        assertEquals(500, upload.status());
        assertTrue(upload.getMessage().contains("存储未配置"));
        BusinessException read = assertThrows(BusinessException.class,
                () -> noStorage.open("test-prefix/employee-contracts/2/a.pdf"));
        assertEquals(500, read.status());
        assertTrue(read.getMessage().contains("存储未配置"));
    }

    @Test
    @DisplayName("空签名密钥时上传明确失败")
    void emptySigningKeyFailsUpload() {
        EmployeeContractAttachments missing = new EmployeeContractAttachments(storage,
                properties(), Clock.fixed(NOW, ZoneOffset.UTC), "", Duration.ofHours(1));
        BusinessException failure = assertThrows(BusinessException.class,
                () -> missing.upload(1L, 2L, new MockMultipartFile("file", "a.pdf",
                        "application/pdf", pdf())));
        assertEquals(500, failure.status());
        assertTrue(failure.getMessage().contains("签名密钥"));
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

    @Test
    @DisplayName("识别读取在 deadline 内完整读取并校验大小与摘要")
    void readVerifiedChecksObjectSizeAndDigest() throws Exception {
        byte[] content = pdf();
        EmployeeContractAttachments.Receipt receipt = attachments.upload(1L, 2L,
                new MockMultipartFile("file", "a.pdf", "application/pdf", content));
        EmployeeContractAttachments.Uploaded uploaded =
                attachments.verify(receipt.token(), 1L, 2L);
        Instant deadline = NOW.plusSeconds(10);
        when(storage.read(anyString(), any())).thenReturn(content);
        assertArrayEquals(content, attachments.readVerified(uploaded, deadline));

        byte[] sizeMismatch = java.util.Arrays.copyOf(content, content.length - 1);
        when(storage.read(anyString(), any())).thenReturn(sizeMismatch);
        BusinessException sizeFailure = assertThrows(BusinessException.class,
                () -> attachments.readVerified(uploaded, deadline));
        assertEquals("VALIDATION_FAILED", sizeFailure.code());
        assertTrue(sizeFailure.fields().containsKey("uploadReceipt"));

        byte[] digestMismatch = content.clone();
        digestMismatch[digestMismatch.length - 1] ^= 0x01;
        when(storage.read(anyString(), any())).thenReturn(digestMismatch);
        BusinessException digestFailure = assertThrows(BusinessException.class,
                () -> attachments.readVerified(uploaded, deadline));
        assertEquals("VALIDATION_FAILED", digestFailure.code());
        assertTrue(digestFailure.fields().containsKey("uploadReceipt"));

        when(storage.read(anyString(), any())).thenThrow(
                new OssStorage.OssStorageException(
                        OssStorage.OssStorageException.Reason.TIMEOUT_UNKNOWN,
                        "read", null, "timed out"));
        BusinessException timeout = assertThrows(BusinessException.class,
                () -> attachments.readVerified(uploaded, deadline));
        assertEquals("AI_UPSTREAM_FAILED", timeout.code());

        BusinessException expired = assertThrows(BusinessException.class,
                () -> attachments.readVerified(uploaded, NOW.minusSeconds(1)));
        assertEquals("AI_UPSTREAM_FAILED", expired.code());
    }

    private static OssStorageProperties properties() {
        OssStorageProperties properties = new OssStorageProperties();
        properties.setKeyPrefix("test-prefix");
        return properties;
    }
    @Test
    void pendingReceiptBindsActorScopeAndExpiry() throws Exception {
        var receipt = attachments.uploadPending(7L,
                new MockMultipartFile("file", "first.pdf", "application/pdf", pdf()));
        String expectedPrefix = "test-prefix/employee-contracts/pending/7/";
        assertTrue(receipt.objectKey().startsWith(expectedPrefix));
        String pendingFile = receipt.objectKey().substring(expectedPrefix.length());
        assertTrue(pendingFile.endsWith(".pdf"));
        String pendingUuid = pendingFile.substring(0, pendingFile.length() - 4);
        assertEquals(pendingUuid, java.util.UUID.fromString(pendingUuid).toString());
        var uploaded = attachments.verifyPending(receipt.token(), 7L);
        assertEquals(receipt.objectKey(), uploaded.objectKey());
        assertEquals(receipt.size(), uploaded.size());
        assertEquals(receipt.sha256(), uploaded.sha256());
        assertThrows(BusinessException.class, () -> attachments.verifyPending(receipt.token(), 8L));
        assertThrows(BusinessException.class, () -> attachments.verifyPending("x" + receipt.token(), 7L));
        var late = new EmployeeContractAttachments(storage, properties(),
                Clock.fixed(NOW.plusSeconds(3601), ZoneOffset.UTC), KEY, Duration.ofHours(1));
        assertThrows(BusinessException.class, () -> late.verifyPending(receipt.token(), 7L));
        org.mockito.Mockito.when(storage.get(uploaded.objectKey())).thenThrow(
                new OssStorage.OssStorageException(OssStorage.OssStorageException.Reason.NOT_FOUND,
                        "get", null, "missing"));
        var missing = assertThrows(BusinessException.class, () -> attachments.requireObjectMatches(uploaded));
        assertEquals(400, missing.status());
    }

    @Test
    void pendingAndUserReceiptsAreNotInterchangeable() throws Exception {
        var file = new MockMultipartFile("file", "first.pdf", "application/pdf", pdf());
        var pending = attachments.uploadPending(7L, file);
        var bound = attachments.upload(7L, 7L, file);
        assertThrows(BusinessException.class, () -> attachments.verify(pending.token(), 7L, 7L));
        assertThrows(BusinessException.class, () -> attachments.verifyPending(bound.token(), 7L));
    }

}
