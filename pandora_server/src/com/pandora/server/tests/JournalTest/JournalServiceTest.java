package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.AIReportTest.InMemoryAIReportAttemptRepository;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalWriteService;


import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.requests.JournalSaveResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AsyncReportGenerationService;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.ReportAttemptService;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.AbstractExecutorService;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 日志保存只投递后台报告任务，HTTP 门面不等待模型。
 */
public class JournalServiceTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 20);
    private static final long HOLDER = 7L;
    private static final UserFact ACTOR = new UserFact(HOLDER, Role.EMPLOYEE);
    private static final JournalView SAVED = new JournalView(77L, "已保存原文", HOLDER, DAY);

    @Test
    @DisplayName("原文提交发生在投递后台任务之前")
    void journalSavePrecedesSubmission() {
        JournalWriter writer = mock(JournalWriter.class);
        JournalReportPort reports = mock(JournalReportPort.class);
        when(writer.save(ACTOR, HOLDER, DAY, "已保存原文")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(
                new JournalSaveResult.GenerationResult(true, "IN_PROGRESS", null, null));
        JournalService service = new JournalService(new JournalWriteService(writer), mock(JournalReader.class), reports);

        service.save(ACTOR, HOLDER, DAY, "已保存原文");

        var ordered = inOrder(writer, reports);
        ordered.verify(writer).save(ACTOR, HOLDER, DAY, "已保存原文");
        ordered.verify(reports).submit(SAVED);
    }

    @Test
    @DisplayName("保存立即返回 accepted/IN_PROGRESS，后台任务尚未调用模型")
    void saveReturnsBeforeModel() {
        JournalWriter writer = mock(JournalWriter.class);
        InsightService insight = mock(InsightService.class);
        ReportAttemptService attemptLog = new ReportAttemptService(new InMemoryAIReportAttemptRepository());
        ControlledExecutor executor = new ControlledExecutor();
        JournalService service = new JournalService(new JournalWriteService(writer), mock(JournalReader.class),
                new AsyncReportGenerationService(insight, attemptLog, executor));
        when(writer.save(any(), anyLong(), any(), anyString())).thenReturn(SAVED);

        JournalSaveResult result = service.save(ACTOR, HOLDER, DAY, "已保存原文");

        assertTrue(result.saved());
        assertEquals(SAVED, result.journal());
        assertTrue(result.generation().accepted());
        assertEquals("IN_PROGRESS", result.generation().state());
        assertNull(result.generation().code());
        assertNull(result.generation().report());
        assertEquals("IN_PROGRESS", attemptLog.last(HOLDER, DAY).orElseThrow().outcome());
        verifyNoInteractions(insight);

        executor.runAll();

        verify(insight).generate(any(JournalView.class), any(Ticket.class));
    }

    @Test
    @DisplayName("队列拒绝：记录 FAILED，保存仍成功，原文不回滚")
    void queueRejectionKeepsSavedJournal() {
        JournalWriter writer = mock(JournalWriter.class);
        InsightService insight = mock(InsightService.class);
        ReportAttemptService attemptLog = new ReportAttemptService(new InMemoryAIReportAttemptRepository());
        ControlledExecutor executor = new ControlledExecutor();
        executor.shutdown();
        JournalService service = new JournalService(new JournalWriteService(writer), mock(JournalReader.class),
                new AsyncReportGenerationService(insight, attemptLog, executor));
        when(writer.save(any(), anyLong(), any(), anyString())).thenReturn(SAVED);

        JournalSaveResult result = service.save(ACTOR, HOLDER, DAY, "已保存原文");

        assertTrue(result.saved());
        assertFalse(result.generation().accepted());
        assertEquals("FAILED", result.generation().state());
        assertEquals("INTERNAL_ERROR", result.generation().code());
        assertEquals("FAILED", attemptLog.last(HOLDER, DAY).orElseThrow().outcome());
        verifyNoInteractions(insight);
    }

    @Test
    @DisplayName("后台任务异常：任务内收口为 FAILED，不抛回请求线程")
    void backgroundFailureIsContained() {
        JournalWriter writer = mock(JournalWriter.class);
        InsightService insight = mock(InsightService.class);
        ReportAttemptService attemptLog = new ReportAttemptService(new InMemoryAIReportAttemptRepository());
        ControlledExecutor executor = new ControlledExecutor();
        JournalService service = new JournalService(new JournalWriteService(writer), mock(JournalReader.class),
                new AsyncReportGenerationService(insight, attemptLog, executor));
        when(writer.save(any(), anyLong(), any(), anyString())).thenReturn(SAVED);
        org.mockito.Mockito.doThrow(new IllegalStateException("后台故障"))
                .when(insight).generate(any(JournalView.class), any(Ticket.class));

        JournalSaveResult result = service.save(ACTOR, HOLDER, DAY, "已保存原文");
        assertTrue(result.generation().accepted());

        executor.runAll();

        assertEquals("FAILED", attemptLog.last(HOLDER, DAY).orElseThrow().outcome());
    }

    @Test
    @DisplayName("投递实现抛错：保存仍成功，generation 为 FAILED")
    void submitFailureIsContained() {
        JournalWriter writer = mock(JournalWriter.class);
        when(writer.save(any(), anyLong(), any(), anyString())).thenReturn(SAVED);
        JournalReportPort failing = saved -> {
            throw new IllegalStateException("投递失败");
        };
        JournalService service = new JournalService(new JournalWriteService(writer), mock(JournalReader.class), failing);

        JournalSaveResult result = service.save(ACTOR, HOLDER, DAY, "已保存原文");

        assertTrue(result.saved());
        assertFalse(result.generation().accepted());
        assertEquals("FAILED", result.generation().state());
        assertEquals("INTERNAL_ERROR", result.generation().code());
    }

    private static final class ControlledExecutor extends AbstractExecutorService {

        private final List<Runnable> tasks = new ArrayList<>();
        private boolean shutdown;

        @Override
        public void execute(Runnable command) {
            if (shutdown) {
                throw new RejectedExecutionException("测试执行器已关闭");
            }
            tasks.add(command);
        }

        void runAll() {
            List<Runnable> queued = List.copyOf(tasks);
            tasks.clear();
            queued.forEach(Runnable::run);
        }

        @Override
        public void shutdown() {
            shutdown = true;
        }

        @Override
        public List<Runnable> shutdownNow() {
            shutdown = true;
            List<Runnable> queued = List.copyOf(tasks);
            tasks.clear();
            return queued;
        }

        @Override
        public boolean isShutdown() {
            return shutdown;
        }

        @Override
        public boolean isTerminated() {
            return shutdown && tasks.isEmpty();
        }

        @Override
        public boolean awaitTermination(long timeout, TimeUnit unit) {
            return isTerminated();
        }
    }
}
