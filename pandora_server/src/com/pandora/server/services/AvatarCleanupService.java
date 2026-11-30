package com.pandora.server.services;

import com.pandora.server.services.UserModule.AvatarCompensationPort;
import com.pandora.server.services.UserModule.AvatarObjectCleanup;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorage.Entry;
import com.pandora.server.services.shared.oss.OssStorage.Page;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;

/** 头像无引用对象的有界分页清理编排与独立事务边界。 */
@Service
public class AvatarCleanupService implements AvatarCompensationPort {

    private static final Logger log = LoggerFactory.getLogger(AvatarCleanupService.class);

    private final OssStorage storage;
    private final String keyPrefix;
    private final AvatarObjectCleanup cleanup;
    private final TransactionTemplate transaction;
    private final Clock clock;
    private final Duration grace;
    private final int batchSize;
    private final int maxPages;

    private String cursor;

    public AvatarCleanupService(
            ObjectProvider<OssStorage> storageProvider,
            ObjectProvider<OssStorageProperties> propertiesProvider,
            AvatarObjectCleanup cleanup,
            PlatformTransactionManager transactionManager,
            Clock clock,
            @Value("${AVATAR_CLEANUP_GRACE_MS:86400000}") long graceMs,
            @Value("${AVATAR_CLEANUP_BATCH_SIZE:100}") int batchSize,
            @Value("${AVATAR_CLEANUP_MAX_PAGES:10}") int maxPages) {
        OssStorageProperties properties = propertiesProvider.getIfAvailable();
        this.storage = storageProvider.getIfAvailable();
        this.keyPrefix = properties == null ? "" : properties.getKeyPrefix();
        this.cleanup = cleanup;
        this.clock = clock;
        if (graceMs <= 0 || batchSize < 1 || batchSize > OssStorage.MAX_LIST_KEYS
                || maxPages < 1) {
            throw new IllegalArgumentException("头像清理配置非法");
        }
        if (properties != null && graceMs <= properties.getTotalTimeoutMs()) {
            throw new IllegalArgumentException("头像清理宽限期必须大于 OSS 总请求预算");
        }
        this.grace = Duration.ofMillis(graceMs);
        this.batchSize = batchSize;
        this.maxPages = maxPages;
        this.transaction = new TransactionTemplate(transactionManager);
        this.transaction.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    /** 事务回滚后的立即补偿：独立事务持同一用户锁，按真实当前引用决定。 */
    @Override
    public void compensateNewObject(long userId, String objectKey) {
        if (storage == null) {
            return;
        }
        transaction.executeWithoutResult(status ->
                cleanup.cleanupIfUnreferenced(userId, objectKey));
    }

    @Scheduled(fixedDelayString = "${AVATAR_CLEANUP_INTERVAL_MS:3600000}")
    public void scheduled() {
        try {
            runOnce();
        } catch (RuntimeException ex) {
            log.warn("头像清理轮次失败 type={} message={}",
                    ex.getClass().getSimpleName(), ex.getMessage());
        }
    }

    /** 执行至多 maxPages 页；逐对象独立事务，失败继续后续对象。 */
    public int runOnce() {
        if (storage == null) {
            return 0;
        }
        int deleted = 0;
        Instant now = clock.instant();
        String prefix = keyPrefix + "/avatars/";
        for (int pageNumber = 0; pageNumber < maxPages; pageNumber++) {
            Page page;
            try {
                page = storage.list(prefix, cursor, batchSize);
            } catch (RuntimeException ex) {
                log.warn("头像清理枚举失败 type={} message={}",
                        ex.getClass().getSimpleName(), ex.getMessage());
                return deleted;
            }
            List<Entry> entries = page.entries();
            for (Entry entry : entries) {
                try {
                    Boolean removed = transaction.execute(status ->
                            cleanup.cleanupCandidate(entry.key(), entry.lastModified(), now, grace));
                    if (Boolean.TRUE.equals(removed)) {
                        deleted++;
                    }
                } catch (RuntimeException ex) {
                    log.warn("头像对象清理失败 key={} type={} message={}",
                            entry.key(), ex.getClass().getSimpleName(), ex.getMessage());
                }
            }
            cursor = page.nextCursor();
            if (cursor == null) {
                return deleted;
            }
        }
        return deleted;
    }
}
