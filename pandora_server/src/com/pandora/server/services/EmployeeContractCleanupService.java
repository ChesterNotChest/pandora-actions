package com.pandora.server.services;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;

/**
 * 未引用合同附件的定向清理。
 *
 * <p>只扫描本环境 {@code employee-contracts} 前缀；宽限期严格大于凭据有效期，
 * 且必须先持目标用户行锁、数据库确认无任何合同引用（含已停用）才删除。
 * 读库失败、Key 不规范、用户行锁失败一律跳过，留待下次。
 */
@Service
public class EmployeeContractCleanupService {

    /** 宽限期：24 小时，大于默认 1 小时凭据与 OSS 总预算。 */
    public static final Duration GRACE = Duration.ofHours(24);

    private final OssStorage storage;
    private final EmployeeContractAttachments attachments;
    private final EmployeeContractRepository contracts;
    private final UserLifecycleLockPort userLocks;
    private final Clock clock;
    private final String keyPrefix;

    public EmployeeContractCleanupService(OssStorage storage,
                                          EmployeeContractAttachments attachments,
                                          EmployeeContractRepository contracts,
                                          UserLifecycleLockPort userLocks,
                                          Clock clock,
                                          OssStorageProperties properties) {
        this.storage = storage;
        this.attachments = attachments;
        this.contracts = contracts;
        this.userLocks = userLocks;
        this.clock = clock;
        this.keyPrefix = properties.getKeyPrefix();
    }

    /**
     * 扫描一页（至多 {@code limit} 个 Key），返回删除数量。不清除有引用或宽限内对象。
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public int cleanupOnce(int limit) {
        String prefix = (keyPrefix == null || keyPrefix.isBlank()
                ? "employee-contracts" : keyPrefix + "/employee-contracts") + "/";
        OssStorage.Page page = storage.list(prefix, null, Math.max(1, Math.min(limit, 1000)));
        Instant now = clock.instant();
        int deleted = 0;
        for (OssStorage.Entry entry : page.entries()) {
            Long userId = userIdOf(entry.key(), prefix);
            if (userId == null) {
                continue;
            }
            Instant lastModified = entry.lastModified();
            if (lastModified == null || lastModified.plus(GRACE).isAfter(now)) {
                continue;
            }
            try {
                userLocks.lock(userId);
                if (contracts.existsByAttachmentObjectKey(entry.key())) {
                    continue;
                }
                attachments.delete(entry.key());
                deleted++;
            } catch (RuntimeException ex) {
                // 锁失败、数据库不可查或删除失败：保留对象，后续再清理。
            }
        }
        return deleted;
    }

    private static Long userIdOf(String key, String prefix) {
        if (key == null || !key.startsWith(prefix)) {
            return null;
        }
        String rest = key.substring(prefix.length());
        int slash = rest.indexOf('/');
        if (slash <= 0) {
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
