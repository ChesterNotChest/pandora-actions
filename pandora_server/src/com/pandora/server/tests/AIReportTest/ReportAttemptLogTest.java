package com.pandora.server.tests.AIReportTest;
import com.pandora.server.tests.shared.EntityIds;



import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.services.ReportAttemptService;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;
import com.pandora.server.requests.AIReportDtos;

/**
 * 持久化最近尝试、ticket 顺序与受限重试资格。
 *
 * <p>使用 {@link InMemoryAIReportAttemptRepository} 表达真实仓储的令牌条件写入；
 * 重启语义通过「同一仓储、新门面实例」验证，记录不会随进程内对象消失。
 */
public class ReportAttemptLogTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 19);
    private static final long HOLDER = 7L;

    private static ReportAttemptService newLog() {
        return new ReportAttemptService(new InMemoryAIReportAttemptRepository());
    }

    private static ReportAttemptService failedLog() {
        ReportAttemptService log = newLog();
        Ticket ticket = log.begin(HOLDER, DAY);
        assertTrue(log.record(ticket, GenerationAttempt.failed("上游失败")));
        return log;
    }

    @Test
    @DisplayName("中途实例重建：未过期任务保留，过期任务可重试且旧令牌失效")
    void interruptedAttemptExpiresAfterFacadeReplacement() {
        InMemoryAIReportAttemptRepository attempts = new InMemoryAIReportAttemptRepository();
        Ticket lost = new ReportAttemptService(attempts).begin(HOLDER, DAY);
        ReportAttemptService restarted = new ReportAttemptService(attempts);
        assertEquals("IN_PROGRESS", restarted.last(HOLDER, DAY).orElseThrow().outcome());
        assertTrue(restarted.beginRetry(HOLDER, DAY).isEmpty());
        var row = attempts.findByHolderIdAndReportDateAndDisabledFalse(HOLDER, DAY).orElseThrow();
        EntityIds.assign(row, "attemptedAt", java.time.Instant.now().minusSeconds(7426));
        assertTrue(restarted.canRetry(HOLDER, DAY));
        assertEquals("FAILED", restarted.last(HOLDER, DAY).orElseThrow().outcome());
        assertFalse(restarted.record(lost, GenerationAttempt.succeeded()));
        Ticket retry = restarted.beginRetry(HOLDER, DAY).orElseThrow();
        assertTrue(restarted.record(retry, GenerationAttempt.succeeded()));
    }

    @Test
    @DisplayName("租约随队列超时预算增长，非法或过短配置必须启动失败")
    void leaseConfigurationMustCoverQueueBudget() {
        var attempts = new InMemoryAIReportAttemptRepository();
        for (String invalid : java.util.List.of("0", "-1", "abc", "7424", "9223372036854775807")) {
            assertThrows(IllegalArgumentException.class,
                    () -> new ReportAttemptService(attempts, invalid, 15, 180));
        }
        assertThrows(IllegalArgumentException.class, () -> new ReportAttemptService(attempts, "7425", 15, 181));
        assertThrows(IllegalArgumentException.class, () -> new ReportAttemptService(attempts, "", 0, 180));
        Ticket lost = new ReportAttemptService(attempts, "", 15, 181).begin(HOLDER, DAY);
        EntityIds.assign(attempts.findByHolderIdAndReportDateAndDisabledFalse(HOLDER, DAY).orElseThrow(),
                "attemptedAt", java.time.Instant.now().minusSeconds(7426));
        assertFalse(new ReportAttemptService(attempts, "", 15, 181).canRetry(HOLDER, DAY));
        assertTrue(new ReportAttemptService(attempts).record(lost, GenerationAttempt.succeeded()));
    }

    @Test
    @DisplayName("只有真实 FAILED 可进入重试，且只能进入一次")
    void onlyFailedCanStartRetry() {
        ReportAttemptService log = newLog();

        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        Ticket succeeded = log.begin(HOLDER, DAY);
        assertTrue(log.record(succeeded, GenerationAttempt.succeeded()));
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        Ticket noContent = log.begin(HOLDER, DAY);
        assertTrue(log.record(noContent, GenerationAttempt.noContent()));
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        Ticket running = log.begin(HOLDER, DAY);
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        assertTrue(log.record(running, GenerationAttempt.failed("上游失败")));

        Optional<Ticket> claimed = log.beginRetry(HOLDER, DAY);
        assertTrue(claimed.isPresent());
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        assertEquals("IN_PROGRESS", log.last(HOLDER, DAY).orElseThrow().outcome());
    }

    @Test
    @DisplayName("旧 ticket 的失败/成功不能覆盖新 ticket 的 IN_PROGRESS")
    void staleAttemptCannotOverwriteNewerInProgress() {
        ReportAttemptService log = newLog();
        Ticket older = log.begin(HOLDER, DAY);
        Ticket newer = log.begin(HOLDER, DAY);

        assertFalse(log.record(older, GenerationAttempt.failed("旧失败")));
        assertFalse(log.record(older, GenerationAttempt.succeeded()));
        assertEquals("IN_PROGRESS", log.last(HOLDER, DAY).orElseThrow().outcome());
        assertFalse(log.canRetry(HOLDER, DAY));

        assertTrue(log.record(newer, GenerationAttempt.failed("新失败")));
        assertEquals("FAILED", log.last(HOLDER, DAY).orElseThrow().outcome());
        assertTrue(log.canRetry(HOLDER, DAY));
    }

    @Test
    @DisplayName("旧 ticket 的完成不能抹掉较新的失败；新 ticket 失败后才可重试")
    void staleCompletionCannotEraseNewerFailure() {
        ReportAttemptService log = newLog();
        Ticket older = log.begin(HOLDER, DAY);
        Ticket newer = log.begin(HOLDER, DAY);
        assertTrue(log.record(newer, GenerationAttempt.failed("新失败")));

        assertFalse(log.record(older, GenerationAttempt.succeeded()));
        assertEquals("FAILED", log.last(HOLDER, DAY).orElseThrow().outcome());
        assertTrue(log.canRetry(HOLDER, DAY));
    }

    @Test
    @DisplayName("并发点击只有一个调用取得重试资格")
    void concurrentRetryHasSingleWinner() throws Exception {
        ReportAttemptService log = failedLog();

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<Boolean> first = pool.submit(() -> {
                start.await();
                return log.beginRetry(HOLDER, DAY).isPresent();
            });
            Future<Boolean> second = pool.submit(() -> {
                start.await();
                return log.beginRetry(HOLDER, DAY).isPresent();
            });
            start.countDown();

            boolean firstWon = first.get();
            boolean secondWon = second.get();
            assertTrue(firstWon ^ secondWon, "只能有一个调用取得重试资格");
        } finally {
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("重启后最近 FAILED 仍可读取并取得重试资格")
    void restartKeepsFailedAttemptAndRetryEligibility() {
        InMemoryAIReportAttemptRepository attempts = new InMemoryAIReportAttemptRepository();
        ReportAttemptService original = new ReportAttemptService(attempts);
        Ticket ticket = original.begin(HOLDER, DAY);
        assertTrue(original.record(ticket, GenerationAttempt.failed("上游失败")));
        assertTrue(original.canRetry(HOLDER, DAY));

        ReportAttemptService restarted = new ReportAttemptService(attempts);
        assertEquals("FAILED", restarted.last(HOLDER, DAY).orElseThrow().outcome());
        assertTrue(restarted.canRetry(HOLDER, DAY), "最近失败在服务实例重建后仍可读取");
        assertTrue(restarted.beginRetry(HOLDER, DAY).isPresent());
        assertEquals("IN_PROGRESS", restarted.last(HOLDER, DAY).orElseThrow().outcome());
        assertFalse(restarted.beginRetry(HOLDER, DAY).isPresent(),
                "重试已在进行时不能再次取得资格");
    }

    @Test
    @DisplayName("重启后旧 ticket 仍不能覆盖新 ticket 的完成状态")
    void restartKeepsTicketConditionalWrites() {
        InMemoryAIReportAttemptRepository attempts = new InMemoryAIReportAttemptRepository();
        ReportAttemptService original = new ReportAttemptService(attempts);
        Ticket older = original.begin(HOLDER, DAY);

        ReportAttemptService restarted = new ReportAttemptService(attempts);
        Ticket newer = restarted.begin(HOLDER, DAY);

        assertFalse(restarted.record(older, GenerationAttempt.failed("旧失败")));
        assertTrue(restarted.record(newer, GenerationAttempt.succeeded()));
        assertEquals("SUCCEEDED", restarted.last(HOLDER, DAY).orElseThrow().outcome());
        assertFalse(restarted.canRetry(HOLDER, DAY));
    }
}
