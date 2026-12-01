package com.pandora.server.services;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import jakarta.annotation.PostConstruct;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.regex.Pattern;

/**
 * 未引用合同附件的定向清理。
 *
 * <p>只扫描本环境 {@code employee-contracts} 前缀；宽限期严格大于凭据有效期
 * 加 OSS 总预算。每个解析出的用户在独立新事务中持行锁，锁后确认真实用户与
 * 全部合同引用（含已停用）才删除；Key 形状不完整、无用户或读库失败跳过。
 * 游标在一次调用内推进，避免永远重扫第一页；不新增持久游标表。
 */
@Service
public class EmployeeContractCleanupService {

    /** 宽限期：24 小时，必须严格大于凭据有效期加 OSS 总预算。 */
    public static final Duration GRACE = Duration.ofHours(24);

    /** OSS 读写与网络重试的保守预算，用于校验宽限期关系。 */
    private static final Duration OSS_BUDGET = Duration.ofMinutes(5);

    /** 本领域对象名：{uuid}.pdf。 */
    private static final Pattern OBJECT_NAME = Pattern.compile(
            "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\\.pdf");

    private final OssStorage storage;
    private final EmployeeContractAttachments attachments;
    private final EmployeeContractRepository contracts;
    private final UserRepository users;
    private final UserLifecycleLockPort userLocks;
    private final Clock clock;
    private final String keyPrefix;
    private final TransactionTemplate perUserTx;
    private final Duration receiptTtl;

    public EmployeeContractCleanupService(OssStorage storage,
                                          EmployeeContractAttachments attachments,
                                          EmployeeContractRepository contracts,
                                          UserRepository users,
                                          UserLifecycleLockPort userLocks,
                                          Clock clock,
                                          OssStorageProperties properties,
                                          PlatformTransactionManager transactionManager,
                                          @Value("${pandora.employee-contract.upload-receipt-ttl:PT1H}")
                                          Duration receiptTtl) {
        this.storage = storage;
        this.attachments = attachments;
        this.contracts = contracts;
        this.users = users;
        this.userLocks = userLocks;
        this.clock = clock;
        this.keyPrefix = properties.getKeyPrefix();
        this.receiptTtl = receiptTtl;
        this.perUserTx = new TransactionTemplate(transactionManager);
        this.perUserTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    @PostConstruct
    void validateGrace() {
        if (GRACE.compareTo(receiptTtl.plus(OSS_BUDGET)) <= 0) {
            throw new IllegalStateException(
                    "EMPLOYEE_CONTRACT_UPLOAD_RECEIPT_TTL must be shorter than the 24h cleanup grace");
        }
    }

    /**
     * 推进扫描并删除确定的孤儿对象，返回删除数量。
     *
     * <p>单次调用最多检查 {@code 5 × limit} 个条目，保证有界；返回的游标在本次
     * 调用内消费，不跨调用保存。
     */
    public int cleanupOnce(int limit) {
        int bound = Math.max(1, Math.min(limit, 1000));
        String prefix = (keyPrefix == null || keyPrefix.isBlank()
                ? "employee-contracts" : keyPrefix + "/employee-contracts") + "/";
        Instant now = clock.instant();
        int deleted = 0;
        int scanned = 0;
        String cursor = null;
        do {
            OssStorage.Page page = storage.list(prefix, cursor, bound);
            for (OssStorage.Entry entry : page.entries()) {
                scanned++;
                if (deleted >= bound || scanned > bound * 5) {
                    return deleted;
                }
                Long userId = userIdOf(entry.key(), prefix);
                if (userId == null) {
                    continue;
                }
                Instant lastModified = entry.lastModified();
                if (lastModified == null || lastModified.plus(GRACE).isAfter(now)) {
                    continue;
                }
                try {
                    Boolean removed = perUserTx.execute(status -> tryDelete(userId, entry.key()));
                    if (Boolean.TRUE.equals(removed)) {
                        deleted++;
                    }
                } catch (RuntimeException ex) {
                    // 锁失败、数据库不可查或删除失败：保留对象，后续再清理。
                }
            }
            cursor = page.nextCursor();
        } while (cursor != null && !cursor.isEmpty() && scanned <= bound * 5);
        return deleted;
    }

    /** 单用户新事务：锁后确认真实用户和全部引用，再删除。 */
    private boolean tryDelete(long userId, String key) {
        userLocks.lock(userId);
        if (users.findById(userId).isEmpty()) {
            return false;
        }
        if (contracts.existsByAttachmentObjectKey(key)) {
            return false;
        }
        attachments.delete(key);
        return true;
    }

    /** 只接受 {@prefix}/{userId}/{uuid}.pdf 的完整形状。 */
    private static Long userIdOf(String key, String prefix) {
        if (key == null || !key.startsWith(prefix)) {
            return null;
        }
        String rest = key.substring(prefix.length());
        int slash = rest.indexOf('/');
        if (slash <= 0) {
            return null;
        }
        String objectName = rest.substring(slash + 1);
        if (!OBJECT_NAME.matcher(objectName).matches()) {
            return null;
        }
        try {
            long userId = Long.parseLong(rest.substring(0, slash));
            return userId > 0 ? userId : null;
        } catch (NumberFormatException ex) {
            return null;
        }
    }
}
