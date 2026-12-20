package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import jakarta.annotation.PostConstruct;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.UUID;

/**
 * 劳动合同附件的完整文件处理：PDF 准入、对象 Key、上传凭据与受控读取。
 *
 * <p>复用共享 {@link OssStorage}，不建立本地存储或 File 表。对象 Key 由本环境
 * 前缀 + 员工 id + UUID 生成；凭据是 HMAC-SHA256 签名载荷，绑定上传者、员工、
 * 对象、实际大小与摘要，有效期默认 1 小时。
 */
@Component
public class EmployeeContractAttachments {

    /** 劳动合同 PDF 的业务上限 20 MiB。 */
    public static final long MAX_PDF_BYTES = 20L * 1024 * 1024;

    private static final String RECEIPT_VERSION = "v1";
    private static final String RECEIPT_VERSION_PENDING = "v2";
    private static final String PENDING_SCOPE = "NEW_EMPLOYEE";
    private static final String HMAC_ALGORITHM = "HmacSHA256";
    private static final String OBJECT_PREFIX = "employee-contracts";

    private final OssStorage storage;
    private final String keyPrefix;
    private final Clock clock;
    private final String signingKey;
    private final Duration receiptTtl;

    /**
     * 运行时构造：test profile 没有 OSS 时仍允许 API 契约导出与文档读取；
     * 真正的附件操作遇到缺失存储必须明确失败，不建立本地或内存回退。
     */
    @Autowired
    public EmployeeContractAttachments(
            ObjectProvider<OssStorage> storageProvider,
            ObjectProvider<OssStorageProperties> propertiesProvider,
            Clock clock,
            @Value("${pandora.employee-contract.upload-signing-key:}") String signingKey,
            @Value("${pandora.employee-contract.upload-receipt-ttl:PT1H}") Duration receiptTtl) {
        OssStorageProperties properties = propertiesProvider.getIfAvailable();
        this.storage = storageProvider.getIfAvailable();
        this.keyPrefix = properties == null ? "" : properties.getKeyPrefix();
        this.clock = clock;
        this.signingKey = signingKey == null ? "" : signingKey;
        this.receiptTtl = receiptTtl;
    }

    /** 直接构造入口，供领域单元测试显式提供受控对象存储。 */
    public EmployeeContractAttachments(OssStorage storage, OssStorageProperties ossProperties,
                                       Clock clock, String signingKey, Duration receiptTtl) {
        this.storage = storage;
        this.keyPrefix = ossProperties == null ? "" : ossProperties.getKeyPrefix();
        this.clock = clock;
        this.signingKey = signingKey == null ? "" : signingKey;
        this.receiptTtl = receiptTtl;
    }

    /** 配置了密钥就必须足够长；未配置时上传明确失败，不阻断其他接口启动。 */
    @PostConstruct
    void validateSigningKey() {
        if (!signingKey.isEmpty() && signingKey.getBytes(StandardCharsets.UTF_8).length < 32) {
            throw new IllegalStateException(
                    "EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY must be at least 32 random bytes");
        }
    }

    /** 已签名上传结果；对象已写入 OSS，但尚未创建合同。 */
    public record Uploaded(String objectKey, long size, String sha256, Instant issuedAt,
                           Instant expiresAt) {
    }

    public record Receipt(String token, String objectKey, long size, String sha256,
                          Instant expiresAt) {
    }

    /**
     * 校验真实 PDF 并写入本员工的对象 Key，返回签名凭据。
     */
    public Receipt upload(long actorId, long userId, MultipartFile file) {
        return store(actorId, Long.toString(userId), file);
    }

    public Receipt uploadPending(long actorId, MultipartFile file) {
        return store(actorId, PENDING_SCOPE, file);
    }

    private Receipt store(long actorId, String scope, MultipartFile file) {
        requireSigningKey();
        if (file == null || file.isEmpty()) {
            throw com.pandora.server.services.shared.BusinessException.invalid("file", "请选择 PDF 文件");
        }
        if (file.getSize() > MAX_PDF_BYTES) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "file", "合同附件不能超过 20 MiB");
        }
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException ex) {
            throw ApiErrors.upstreamFailed("读取上传文件失败");
        }
        if (bytes.length > MAX_PDF_BYTES) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "file", "合同附件不能超过 20 MiB");
        }
        requireRealPdf(bytes);

        OssStorage target = requireStorage();
        boolean pending = PENDING_SCOPE.equals(scope);
        String objectKey = objectPrefix() + (pending ? "pending/" + actorId : scope)
                + "/" + UUID.randomUUID() + ".pdf";
        target.put(objectKey, bytes, bytes.length, "application/pdf");
        Instant issuedAt = clock.instant();
        Instant expiresAt = issuedAt.plus(receiptTtl);
        String sha256 = sha256(bytes);
        String payload = String.join("|", pending ? RECEIPT_VERSION_PENDING : RECEIPT_VERSION,
                Long.toString(actorId), scope, objectKey, Long.toString(bytes.length), sha256,
                Long.toString(issuedAt.getEpochSecond()), Long.toString(expiresAt.getEpochSecond()));
        String token = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(payload.getBytes(StandardCharsets.UTF_8))
                + "." + Base64.getUrlEncoder().withoutPadding().encodeToString(sign(payload));
        return new Receipt(token, objectKey, bytes.length, sha256, expiresAt);
    }

    /**
     * 校验凭据的版本、签名、上传者、员工与时效；返回已确认的对象事实。
     */
    public Uploaded verify(String token, long actorId, long userId) {
        return verifyScope(token, actorId, RECEIPT_VERSION, Long.toString(userId));
    }

    public Uploaded verifyPending(String token, long actorId) {
        return verifyScope(token, actorId, RECEIPT_VERSION_PENDING, PENDING_SCOPE);
    }

    private Uploaded verifyScope(String token, long actorId, String version, String scope) {
        requireSigningKey();
        if (token == null || token.isBlank()) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传凭据不能为空");
        }
        int dot = token.lastIndexOf('.');
        if (dot <= 0 || dot == token.length() - 1) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传凭据无效");
        }
        String payload;
        byte[] signature;
        try {
            payload = new String(Base64.getUrlDecoder().decode(token.substring(0, dot)),
                    StandardCharsets.UTF_8);
            signature = Base64.getUrlDecoder().decode(token.substring(dot + 1));
        } catch (IllegalArgumentException ex) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传凭据无效");
        }
        if (!MessageDigest.isEqual(sign(payload), signature)) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传凭据无效");
        }
        String[] parts = payload.split("\\|", -1);
        if (parts.length != 8 || !version.equals(parts[0])) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传凭据无效");
        }
        try {
            long receiptActor = Long.parseLong(parts[1]);
            long size = Long.parseLong(parts[4]);
            long issued = Long.parseLong(parts[6]);
            long expires = Long.parseLong(parts[7]);
            if (receiptActor != actorId || !scope.equals(parts[2])
                    || (PENDING_SCOPE.equals(scope) && !validPendingKey(parts[3], actorId))) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "uploadReceipt", "上传凭据与当前员工或操作者不匹配");
            }
            Instant now = clock.instant();
            if (now.isAfter(Instant.ofEpochSecond(expires))) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "uploadReceipt", "上传凭据已过期");
            }
            return new Uploaded(parts[3], size, parts[5], Instant.ofEpochSecond(issued),
                    Instant.ofEpochSecond(expires));
        } catch (NumberFormatException ex) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传凭据无效");
        }
    }

    /**
     * 对象是否存在且长度/摘要与凭据一致；任一项不符都不入库。
     */
    public void requireObjectMatches(Uploaded uploaded) {
        OssStorage target = requireStorage();
        try (OssStorage.StoredObject object = target.get(uploaded.objectKey())) {
            if (object.length() >= 0 && object.length() != uploaded.size()) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "uploadReceipt", "上传对象大小与凭据不一致");
            }
            byte[] bytes;
            try (InputStream content = object.content()) {
                bytes = content.readAllBytes();
            }
            if (bytes.length != uploaded.size() || !sha256(bytes).equals(uploaded.sha256())) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "uploadReceipt", "上传对象摘要与凭据不一致");
            }
        } catch (OssStorage.OssStorageException ex) {
            if (ex.reason() == OssStorage.OssStorageException.Reason.NOT_FOUND) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "uploadReceipt", "上传对象不存在或已被清理");
            }
            throw ex;
        } catch (IOException ex) {
            throw ApiErrors.upstreamFailed("读取上传对象失败");
        }
    }

    /**
     * 在统一绝对截止时间前完整读取并校验待入职/员工合同对象。
     * 预算不足、读取超时或上游失败统一为 AI_UPSTREAM_FAILED；大小或摘要不符为凭据校验失败。
     */
    public byte[] readVerified(Uploaded uploaded, Instant deadline) {
        requireStorage();
        if (uploaded == null || deadline == null || !clock.instant().isBefore(deadline)) {
            throw ApiErrors.upstreamFailed("合同识别超时");
        }
        byte[] bytes;
        try {
            bytes = requireStorage().read(uploaded.objectKey(), deadline);
        } catch (OssStorage.OssStorageException ex) {
            if (ex.reason() == OssStorage.OssStorageException.Reason.NOT_FOUND) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "uploadReceipt", "上传对象不存在或已被清理");
            }
            throw ApiErrors.upstreamFailed("读取上传对象失败");
        } catch (RuntimeException ex) {
            throw ApiErrors.upstreamFailed("读取上传对象失败");
        }
        if (!clock.instant().isBefore(deadline)) {
            throw ApiErrors.upstreamFailed("合同识别超时");
        }
        if (bytes == null) {
            throw ApiErrors.upstreamFailed("读取上传对象失败");
        }
        if (bytes.length != uploaded.size()) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传对象大小与凭据不一致");
        }
        if (!sha256(bytes).equals(uploaded.sha256())) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "uploadReceipt", "上传对象摘要与凭据不一致");
        }
        return bytes;
    }

    public OssStorage.StoredObject open(String objectKey) {
        return requireStorage().get(objectKey);
    }

    public void delete(String objectKey) {
        requireStorage().delete(objectKey);
    }

    private boolean validPendingKey(String key, long actorId) {
        String prefix = objectPrefix() + "pending/" + actorId + "/";
        if (!key.startsWith(prefix) || !key.endsWith(".pdf")) {
            return false;
        }
        String uuid = key.substring(prefix.length(), key.length() - 4);
        try {
            return UUID.fromString(uuid).toString().equals(uuid);
        } catch (IllegalArgumentException ex) {
            return false;
        }
    }

    private String objectPrefix() {
        String prefix = keyPrefix == null || keyPrefix.isBlank()
                ? OBJECT_PREFIX
                : keyPrefix + "/" + OBJECT_PREFIX;
        return prefix + "/";
    }

    private void requireRealPdf(byte[] bytes) {
        try (PDDocument document = Loader.loadPDF(bytes)) {
            if (document.getNumberOfPages() <= 0) {
                throw com.pandora.server.services.shared.BusinessException.invalid(
                        "file", "附件不是有效的 PDF");
            }
        } catch (IOException ex) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "file", "附件不是有效的 PDF");
        }
    }

    private void requireSigningKey() {
        if (signingKey.isEmpty()) {
            throw ApiErrors.internalError("劳动合同上传签名密钥未配置");
        }
    }

    private OssStorage requireStorage() {
        if (storage == null) {
            throw ApiErrors.internalError("劳动合同附件存储未配置");
        }
        return storage;
    }

    private byte[] sign(String payload) {
        try {
            Mac mac = Mac.getInstance(HMAC_ALGORITHM);
            mac.init(new SecretKeySpec(signingKey.getBytes(StandardCharsets.UTF_8), HMAC_ALGORITHM));
            return mac.doFinal(payload.getBytes(StandardCharsets.UTF_8));
        } catch (Exception ex) {
            throw ApiErrors.internalError("签名配置不可用");
        }
    }

    private static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 unavailable", ex);
        }
    }
}
