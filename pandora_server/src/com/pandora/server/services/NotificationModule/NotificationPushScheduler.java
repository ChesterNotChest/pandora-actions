package com.pandora.server.services.NotificationModule;

import com.pandora.server.schema.Notification;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.Executor;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * 新建通知事件的 after-commit 推送登记器。
 *
 * <p>合同：
 * <ul>
 *   <li>只在**新建**事件路径登记（`publishTaskEvent`/`informational`/`requestHandover` 的新建分支）；
 *       已存在事件（重放）、关系刷新、结案沿用原事件都不登记。</li>
 *   <li>登记发生在事务内，真正调用 provider 发生在 `afterCommit`：回滚后不推送。</li>
 *   <li>每个实际收件人各一条消息，标题/正文与应用内通知一致；异常按收件人隔离，
 *       每个消息最多重试一次，失败只记录日志。</li>
 *   <li>不建投递表、不做全局至多一次承诺、不循环重试、不影响业务事务结果。</li>
 * </ul>
 */
@Component
public class NotificationPushScheduler {

    private static final Logger LOG = LoggerFactory.getLogger(NotificationPushScheduler.class);

    /** 有界队列：provider 变慢时宁可丢弃提示，也不阻塞或堆积业务线程。 */
    private static final int QUEUE_CAPACITY = 256;
    private static final int MAX_THREADS = 2;

    private final NotificationPushPort port;
    private final Executor executor;

    @org.springframework.beans.factory.annotation.Autowired
    public NotificationPushScheduler(NotificationPushPort port) {
        this(port, new ThreadPoolExecutor(MAX_THREADS, MAX_THREADS, 30L, TimeUnit.SECONDS,
                new ArrayBlockingQueue<>(QUEUE_CAPACITY), new DaemonThreadFactory(),
                new ThreadPoolExecutor.AbortPolicy()));
    }

    /** 测试友好入口：可注入同步/直连 executor，避免用例依赖线程调度。 */
    public NotificationPushScheduler(NotificationPushPort port, Executor executor) {
        this.port = port;
        this.executor = executor;
    }

    /**
     * 登记一次新建事件的推送：事务提交后按实际收件人各推送一次。
     *
     * @param event      本次新建的通知事件
     * @param recipients 事务内实际保存的收件人集合（已去重、已按查看权过滤）
     */
    public void scheduleAfterCommit(Notification event, Collection<Long> recipients) {
        if (event == null || event.getId() == null || recipients == null || recipients.isEmpty()) {
            return;
        }
        List<NotificationPushMessage> messages = messages(event, recipients);
        if (messages.isEmpty()) {
            return;
        }
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            // 没有事务上下文时不伪造提交语义：只记录，不推送。
            LOG.debug("notification push skipped: no transaction synchronization for event {}",
                    event.getId());
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                messages.forEach(NotificationPushScheduler.this::dispatch);
            }
        });
    }

    /** 逐收件人构造消息；标题/正文复用应用内通知的同一文案来源。 */
    private List<NotificationPushMessage> messages(Notification event, Collection<Long> recipients) {
        String title = event.getTitle();
        String body = NotificationOperations.displayBody(event);
        List<NotificationPushMessage> messages = new ArrayList<>();
        for (Long recipient : new LinkedHashSet<>(recipients)) {
            if (recipient == null) continue;
            messages.add(NotificationPushMessage.of(
                    event.getId(), recipient, title, body,
                    event.getEventType(), event.getActorNameSnapshot(), event.getTargetNameSnapshot()));
        }
        return messages;
    }

    /** 单个收件人的独立推送：异常隔离 + 最多一次重试。 */
    void dispatch(NotificationPushMessage message) {
        try {
            executor.execute(() -> pushWithSingleRetry(message));
        } catch (RejectedExecutionException rejected) {
            LOG.warn("notification push dropped: executor saturated, event={} recipient={}",
                    message.notificationId(), message.recipientUserId());
        }
    }

    private void pushWithSingleRetry(NotificationPushMessage message) {
        try {
            port.push(message);
            return;
        } catch (RuntimeException first) {
            LOG.warn("notification push failed (will retry once), event={} recipient={}: {}",
                    message.notificationId(), message.recipientUserId(), first.toString());
        }
        try {
            port.push(message);
        } catch (RuntimeException second) {
            // best-effort：只记录，不回滚、不循环重试、不写投递记录。
            LOG.warn("notification push failed permanently, event={} recipient={}: {}",
                    message.notificationId(), message.recipientUserId(), second.toString());
        }
    }

    @PreDestroy
    void shutdown() {
        if (executor instanceof ExecutorService service) {
            service.shutdownNow();
        }
    }

    private static final class DaemonThreadFactory implements java.util.concurrent.ThreadFactory {
        private final AtomicInteger counter = new AtomicInteger();

        @Override
        public Thread newThread(Runnable runnable) {
            Thread thread = new Thread(runnable, "notification-push-" + counter.incrementAndGet());
            thread.setDaemon(true);
            return thread;
        }
    }
}
