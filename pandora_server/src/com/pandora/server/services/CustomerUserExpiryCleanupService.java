package com.pandora.server.services;

import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.schema.CustomerUser;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 客户授权预约收回的到期自动销毁。
 *
 * <p>沿用合同附件清理的调度惯例：定时轮询、keyset 游标分批、逐行独立新事务。
 * 扫描只看 {@code revoke_at IS NOT NULL AND revoke_at <= now}，不因
 * {@code disabled_at} 非空而跳过（D-C3）：人工撤销过的行到期同样销毁。
 * 销毁在事务内先 {@code FOR UPDATE} 锁行、复核同一谓词，再走带同一谓词的
 * 条件删除，返回 0 即并发期间收回时刻被改到未来，静默跳过。
 *
 * <p>不写审计：自动到期是系统清理，不伪造操作者；人工撤销的既有审计不变。
 * 单行失败只记日志并推进游标，失败行在下一轮绕回后重试；游标是进程内
 * 优化，不落库，重启后从头重扫一轮，不改变删除合同的正确性。
 */
@Service
public class CustomerUserExpiryCleanupService {

    private static final Logger log =
            LoggerFactory.getLogger(CustomerUserExpiryCleanupService.class);

    private final CustomerUserRepository customerUsers;
    private final Clock clock;
    private final TransactionTemplate perRowTx;
    private final int batchSize;
    private final int maxPages;

    /** 跨轮内存 keyset 游标 (lastRevokeAt, lastId)：仅本进程性能优化，不落库。 */
    private Instant cursorRevokeAt;
    private long cursorId;

    @Autowired
    public CustomerUserExpiryCleanupService(CustomerUserRepository customerUsers,
                                            Clock clock,
                                            PlatformTransactionManager transactionManager,
                                            @Value("${pandora.customer-user.expiry-cleanup-batch-size:100}")
                                            int batchSize,
                                            @Value("${pandora.customer-user.expiry-cleanup-max-pages:10}")
                                            int maxPages) {
        this.customerUsers = customerUsers;
        this.clock = clock;
        this.batchSize = Math.max(1, batchSize);
        this.maxPages = Math.max(1, maxPages);
        this.perRowTx = new TransactionTemplate(transactionManager);
        this.perRowTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    /** Spring 定时入口：单轮失败只记录日志，下一轮继续。 */
    @Scheduled(fixedDelayString =
            "${pandora.customer-user.expiry-cleanup-interval-ms:60000}")
    public void scheduled() {
        try {
            runOnce();
        } catch (RuntimeException ex) {
            log.warn("客户授权到期清理轮次失败 type={} message={}",
                    ex.getClass().getSimpleName(), ex.getMessage());
        }
    }

    /**
     * 执行至多 {@code maxPages} 批；按每扫描一行推进一次游标，页空或末页时
     * 重置为开头。返回本轮销毁数量。
     */
    public int runOnce() {
        Instant now = clock.instant().truncatedTo(ChronoUnit.MILLIS);
        int destroyed = 0;
        for (int pageNumber = 0; pageNumber < maxPages; pageNumber++) {
            List<CustomerUser> batch = customerUsers.findExpiredAfter(cursorRevokeAt,
                    cursorId, now, PageRequest.of(0, batchSize));
            if (batch.isEmpty()) {
                resetCursor();
                break;
            }
            for (CustomerUser relation : batch) {
                try {
                    Integer removed = perRowTx.execute(status ->
                            destroyIfExpired(relation.getId(), now));
                    if (Integer.valueOf(1).equals(removed)) {
                        destroyed++;
                    }
                } catch (RuntimeException ex) {
                    log.warn("客户授权到期销毁失败 relationId={} type={} message={}",
                            relation.getId(), ex.getClass().getSimpleName(), ex.getMessage());
                }
                cursorRevokeAt = relation.getRevokeAt();
                cursorId = relation.getId();
            }
            if (batch.size() < batchSize) {
                resetCursor();
                break;
            }
        }
        return destroyed;
    }

    /** 单行销毁判定：独立事务内锁行、复核谓词、条件删除；0 行即并发编辑所致。 */
    public int destroyIfExpired(long relationId, Instant now) {
        CustomerUser relation = customerUsers.findRowByIdForUpdate(relationId)
                .orElse(null);
        if (relation == null || relation.getRevokeAt() == null
                || relation.getRevokeAt().isAfter(now)) {
            return 0;
        }
        return customerUsers.deleteExpiredById(relationId, now);
    }

    private void resetCursor() {
        cursorRevokeAt = null;
        cursorId = 0;
    }
}
