package com.pandora.server.services;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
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
 * <p>沿用头像清理的 Spring 定时调度：每轮有界扫描，跨轮保留内存游标，
 * 越过已引用历史页继续推进；末尾回到开头。每个解析出的用户独立新事务，
 * 持行锁后确认真实用户和全部引用（含已停用）才删除。Key 形状不完整、
 * 无用户、读库失败或删除失败保留对象，下一轮继续。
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

    private static final Logger log = LoggerFactory.getLogger(EmployeeContractCleanupService.class);

    private final OssStorage storage;
    private final EmployeeContractAttachments attachments;
    private final EmployeeContractRepository contracts;
    private final UserRepository users;
    private final UserLifecycleLockPort userLocks;
    private final Clock clock;
    private final String keyPrefix;
    private static final Pattern PENDING_OBJECT_NAME = Pattern.compile(
            "pending/([1-9][0-9]*)/" + OBJECT_NAME.pattern());
    private final TransactionTemplate perUserTx;
    private final TransactionTemplate pendingTx;
    private final Duration receiptTtl;
    private final int batchSize;
    private final int maxPages;

    /** 跨轮内存游标：仅本进程性能优化，不落库。 */
    private String cursor;

    @Autowired
    public EmployeeContractCleanupService(ObjectProvider<OssStorage> storageProvider,
                                          ObjectProvider<OssStorageProperties> propertiesProvider,
                                          EmployeeContractAttachments attachments,
                                          EmployeeContractRepository contracts,
                                          UserRepository users,
                                          UserLifecycleLockPort userLocks,
                                          Clock clock,
                                          PlatformTransactionManager transactionManager,
                                          @Value("${pandora.employee-contract.upload-receipt-ttl:PT1H}")
                                          Duration receiptTtl,
                                          @Value("${pandora.employee-contract.cleanup.batch-size:100}")
                                          int batchSize,
                                          @Value("${pandora.employee-contract.cleanup.max-pages:5}")
                                          int maxPages) {
        this(storageProvider.getIfAvailable(), attachments, contracts, users,
                userLocks, clock, propertiesProvider.getIfAvailable(), transactionManager,
                receiptTtl, batchSize, maxPages);
    }

    /** 直接构造入口，供上传/清理单元测试显式提供受控对象存储。 */
    public EmployeeContractCleanupService(OssStorage storage,
                                          EmployeeContractAttachments attachments,
                                          EmployeeContractRepository contracts,
                                          UserRepository users,
                                          UserLifecycleLockPort userLocks,
                                          Clock clock,
                                          OssStorageProperties properties,
                                          PlatformTransactionManager transactionManager,
                                          Duration receiptTtl,
                                          int batchSize,
                                          int maxPages) {
        this.storage = storage;
        this.attachments = attachments;
        this.contracts = contracts;
        this.users = users;
        this.userLocks = userLocks;
        this.clock = clock;
        this.keyPrefix = properties == null ? "" : properties.getKeyPrefix();
        this.receiptTtl = receiptTtl;
        this.batchSize = Math.max(1, Math.min(batchSize, OssStorage.MAX_LIST_KEYS));
        this.maxPages = Math.max(1, Math.min(maxPages, 100));
        this.perUserTx = new TransactionTemplate(transactionManager);
        this.perUserTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        this.pendingTx = new TransactionTemplate(transactionManager);
        this.pendingTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        this.pendingTx.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
    }

    @PostConstruct
    void validateGrace() {
        if (GRACE.compareTo(receiptTtl.plus(OSS_BUDGET)) <= 0) {
            throw new IllegalStateException(
                    "EMPLOYEE_CONTRACT_UPLOAD_RECEIPT_TTL must be shorter than the 24h cleanup grace");
        }
    }

    /** Spring 定时入口：单轮失败只记录日志，下一轮继续。 */
    @Scheduled(fixedDelayString = "${pandora.employee-contract.cleanup-interval-ms:3600000}")
    public void scheduled() {
        try {
            runOnce();
        } catch (RuntimeException ex) {
            log.warn("合同附件清理轮次失败 type={} message={}",
                    ex.getClass().getSimpleName(), ex.getMessage());
        }
    }

    /**
     * 执行至多 {@code maxPages} 页；游标跨轮保留，扫描到末尾后重置为开头。
     * 返回本轮删除数量。
     */
    public int runOnce() {
        if (storage == null) {
            // test profile / 契约导出没有对象存储：不扫描、不删除、不建立本地回退。
            return 0;
        }
        String prefix = (keyPrefix == null || keyPrefix.isBlank()
                ? "employee-contracts" : keyPrefix + "/employee-contracts") + "/";
        Instant now = clock.instant();
        int deleted = 0;
        for (int pageNumber = 0; pageNumber < maxPages; pageNumber++) {
            OssStorage.Page page;
            try {
                page = storage.list(prefix, cursor, batchSize);
            } catch (RuntimeException ex) {
                log.warn("合同附件清理读取失败 type={} message={}",
                        ex.getClass().getSimpleName(), ex.getMessage());
                return deleted;
            }
            for (OssStorage.Entry entry : page.entries()) {
                boolean pending = entry.key() != null && entry.key().startsWith(prefix + "pending/");
                Long userId = pending ? uploaderOf(entry.key().substring(prefix.length()))
                        : userIdOf(entry.key(), prefix);
                if (userId == null) {
                    continue;
                }
                Instant lastModified = entry.lastModified();
                if (lastModified == null || lastModified.plus(GRACE).isAfter(now)) {
                    continue;
                }
                try {
                    Boolean removed = pending
                            ? pendingTx.execute(status -> deletePendingIfUnreferenced(userId, entry.key()))
                            : perUserTx.execute(status -> deleteIfUnreferenced(userId, entry.key()));
                    if (Boolean.TRUE.equals(removed)) {
                        deleted++;
                    }
                } catch (RuntimeException ex) {
                    log.warn("合同附件清理未完成，后续轮次重试 type={}", ex.getClass().getSimpleName());
                }
            }
            cursor = page.nextCursor();
            if (cursor == null || cursor.isEmpty()) {
                cursor = null;
                break;
            }
        }
        return deleted;
    }

    private static Long uploaderOf(String relativeKey) {
        var match = PENDING_OBJECT_NAME.matcher(relativeKey);
        if (!match.matches()) {
            return null;
        }
        try {
            return Long.valueOf(match.group(1));
        } catch (NumberFormatException ex) {
            return null;
        }
    }

    /** 待入职时仅上传者已有用户行，持同一行锁到引用复核和删除结束。 */
    private boolean deletePendingIfUnreferenced(long actorId, String key) {
        return deleteIfUnreferenced(actorId, key);
    }

    /** 单用户删除判定：由调用方持有该用户新事务与行锁。 */
    public boolean deleteIfUnreferenced(long userId, String key) {
        if (storage == null) {
            return false;
        }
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
