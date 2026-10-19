package com.pandora.server.tests;

import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.services.ReportAttemptLog;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 进程内最近尝试与受限重试资格。
 *
 * <p>只验证内存语义：真实失败才可重试、重试只有一个赢家、重启丢失后
 * 不可重试；不访问数据库，也不建立失败审计。
 */
class ReportAttemptLogTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 19);
    private static final long HOLDER = 7L;

    @Test
    @DisplayName("只有真实 FAILED 可进入重试，且只能进入一次")
    void onlyFailedCanStartRetry() {
        ReportAttemptLog log = new ReportAttemptLog();

        assertFalse(log.beginRetry(HOLDER, DAY));
        log.record(HOLDER, DAY, GenerationAttempt.succeeded());
        assertFalse(log.beginRetry(HOLDER, DAY));
        log.record(HOLDER, DAY, GenerationAttempt.noContent());
        assertFalse(log.beginRetry(HOLDER, DAY));
        log.begin(HOLDER, DAY);
        assertFalse(log.beginRetry(HOLDER, DAY));

        log.record(HOLDER, DAY, GenerationAttempt.failed("上游失败"));
        assertTrue(log.beginRetry(HOLDER, DAY));
        assertFalse(log.beginRetry(HOLDER, DAY));
        assertEquals("IN_PROGRESS", log.last(HOLDER, DAY).orElseThrow().outcome());
    }

    @Test
    @DisplayName("并发点击只有一个调用取得重试资格")
    void concurrentRetryHasSingleWinner() throws Exception {
        ReportAttemptLog log = new ReportAttemptLog();
        log.record(HOLDER, DAY, GenerationAttempt.failed("上游失败"));

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<Boolean> first = pool.submit(() -> {
                start.await();
                return log.beginRetry(HOLDER, DAY);
            });
            Future<Boolean> second = pool.submit(() -> {
                start.await();
                return log.beginRetry(HOLDER, DAY);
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
        ReportAttemptLog original = new ReportAttemptLog();
        original.record(HOLDER, DAY, GenerationAttempt.failed("上游失败"));
        assertTrue(original.canRetry(HOLDER, DAY));

        ReportAttemptLog restarted = new ReportAttemptLog();
        assertFalse(restarted.canRetry(HOLDER, DAY));
        assertFalse(restarted.beginRetry(HOLDER, DAY));
    }
}
