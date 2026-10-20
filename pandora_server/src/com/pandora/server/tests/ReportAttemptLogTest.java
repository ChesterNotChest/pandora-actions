package com.pandora.server.tests;

import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.services.ReportAttemptLog;
import com.pandora.server.services.ReportAttemptLog.Ticket;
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

/**
 * 进程内最近尝试、ticket 顺序与受限重试资格。
 */
class ReportAttemptLogTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 19);
    private static final long HOLDER = 7L;

    private static ReportAttemptLog failedLog() {
        ReportAttemptLog log = new ReportAttemptLog();
        Ticket ticket = log.begin(HOLDER, DAY);
        assertTrue(log.record(ticket, GenerationAttempt.failed("上游失败")));
        return log;
    }

    @Test
    @DisplayName("只有真实 FAILED 可进入重试，且只能进入一次")
    void onlyFailedCanStartRetry() {
        ReportAttemptLog log = new ReportAttemptLog();

        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        Ticket succeeded = log.begin(HOLDER, DAY);
        log.record(succeeded, GenerationAttempt.succeeded());
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        Ticket noContent = log.begin(HOLDER, DAY);
        log.record(noContent, GenerationAttempt.noContent());
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        Ticket running = log.begin(HOLDER, DAY);
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        log.record(running, GenerationAttempt.failed("上游失败"));

        Optional<Ticket> claimed = log.beginRetry(HOLDER, DAY);
        assertTrue(claimed.isPresent());
        assertTrue(log.beginRetry(HOLDER, DAY).isEmpty());
        assertEquals("IN_PROGRESS", log.last(HOLDER, DAY).orElseThrow().outcome());
    }

    @Test
    @DisplayName("旧 ticket 的失败/成功不能覆盖新 ticket 的 IN_PROGRESS")
    void staleAttemptCannotOverwriteNewerInProgress() {
        ReportAttemptLog log = new ReportAttemptLog();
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
        ReportAttemptLog log = new ReportAttemptLog();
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
        ReportAttemptLog log = failedLog();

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
    @DisplayName("重启后无记录：不可重试")
    void restartLosesRetryEligibility() {
        ReportAttemptLog original = failedLog();
        assertTrue(original.canRetry(HOLDER, DAY));

        ReportAttemptLog restarted = new ReportAttemptLog();
        assertFalse(restarted.canRetry(HOLDER, DAY));
        assertTrue(restarted.beginRetry(HOLDER, DAY).isEmpty());
    }
}
