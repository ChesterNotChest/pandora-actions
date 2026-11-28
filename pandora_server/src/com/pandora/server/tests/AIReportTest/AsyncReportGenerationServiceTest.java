package com.pandora.server.tests.AIReportTest;


import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.services.AsyncReportGenerationService;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.ReportAttemptService;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.time.LocalDate;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.RejectedExecutionException;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import com.pandora.server.requests.JournalSaveResult;

/**
 * 报告后台投递的输入分区：已接收、队列拒绝和投递实现异常。
 *
 * <p>这里只验证投递边界本身，不等待模型；后台执行用 {@link ArgumentCaptor}
 * 明确取出任务后运行，避免真实线程和时序。真正的生成链路由
 * {@code InsightServiceTest} 覆盖。
 */
public class AsyncReportGenerationServiceTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 16);
    private static final long JOURNAL_ID = 77L;
    private static final long HOLDER_ID = 9L;

    private InMemoryAIReportAttemptRepository attempts;
    private ReportAttemptService attemptLog;
    private InsightService insight;
    private ExecutorService executor;
    private AsyncReportGenerationService dispatcher;
    private JournalView journal;

    @BeforeEach
    void setUp() {
        attempts = new InMemoryAIReportAttemptRepository();
        attemptLog = new ReportAttemptService(attempts);
        insight = mock(InsightService.class);
        executor = mock(ExecutorService.class);
        dispatcher = new AsyncReportGenerationService(insight, attemptLog, executor);
        journal = new JournalView(JOURNAL_ID, "已提交原文", HOLDER_ID, DAY);
    }

    @Test
    @DisplayName("正常投递：只登记 IN_PROGRESS 并排队，不等待模型")
    void acceptedSubmissionQueuesWithoutCallingModel() {
        GenerationResult result = dispatcher.submit(journal);

        assertTrue(result.accepted());
        assertEquals(GenerationResult.IN_PROGRESS, result.state());
        assertNull(result.code());
        assertNull(result.report());
        assertEquals("IN_PROGRESS", attemptLog.last(HOLDER_ID, DAY).orElseThrow().outcome());
        verify(insight, never()).generate(any(JournalView.class), any(Ticket.class));

        ArgumentCaptor<Runnable> queued = ArgumentCaptor.forClass(Runnable.class);
        verify(executor).execute(queued.capture());
        queued.getValue().run();
        verify(insight).generate(eq(journal), any(Ticket.class));
    }

    @Test
    @DisplayName("队列拒绝边界：返回 FAILED，尝试记录可重试的 FAILED，不抛给保存请求")
    void rejectedSubmissionRecordsFailedWithoutThrowing() {
        doThrow(new RejectedExecutionException("有界队列已满"))
                .when(executor).execute(any(Runnable.class));

        GenerationResult result = dispatcher.submit(journal);

        assertFalse(result.accepted());
        assertEquals(GenerationResult.FAILED, result.state());
        assertEquals("INTERNAL_ERROR", result.code());
        var attempt = attemptLog.last(HOLDER_ID, DAY).orElseThrow();
        assertEquals("FAILED", attempt.outcome());
        assertEquals("报告生成队列已满", attempt.reason());
        verify(insight, never()).generate(any(JournalView.class), any(Ticket.class));
    }

    @Test
    @DisplayName("投递实现异常：仍记录 FAILED 并返回失败结果，不向调用方抛运行期异常")
    void runtimeSubmissionFailureIsContained() {
        doThrow(new IllegalStateException("执行器实现异常"))
                .when(executor).execute(any(Runnable.class));

        GenerationResult result = dispatcher.submit(journal);

        assertFalse(result.accepted());
        assertEquals(GenerationResult.FAILED, result.state());
        assertEquals("INTERNAL_ERROR", result.code());
        var attempt = attemptLog.last(HOLDER_ID, DAY).orElseThrow();
        assertEquals("FAILED", attempt.outcome());
        assertEquals("报告生成任务投递失败", attempt.reason());
        verify(insight, never()).generate(any(JournalView.class), any(Ticket.class));
    }
}
