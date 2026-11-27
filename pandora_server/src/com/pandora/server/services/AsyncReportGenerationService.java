package com.pandora.server.services;

import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.GenerationOutcome;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.stereotype.Service;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.RejectedExecutionException;
import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.JournalSaveResult;

/**
 * 把已提交日志投递为真实后台报告任务，HTTP 不等待模型。
 *
 * <p>原文事务已由日志模块提交；这里只做持久化 attempt 标记与有界队列投递。
 * 成功投递返回 {@code accepted=true / IN_PROGRESS}，不代表生成完成。队列拒绝
 * 或投递异常记录 {@code FAILED} 并返回 {@code accepted=false}；已保存日志不会
 * 回滚。后台任务自身异常在任务内收口，不抛回请求线程。
 */
@Service
public class AsyncReportGenerationService implements JournalReportPort {

    private static final Logger log = LoggerFactory.getLogger(AsyncReportGenerationService.class);

    private final InsightService insightService;
    private final ReportAttemptService attemptLog;
    private final ExecutorService executor;

    public AsyncReportGenerationService(InsightService insightService,
                                        ReportAttemptService attemptLog,
                                        @Qualifier("reportGenerationExecutor") ExecutorService executor) {
        this.insightService = insightService;
        this.attemptLog = attemptLog;
        this.executor = executor;
    }

    @Override
    public GenerationResult submit(JournalView committedJournal) {
        long holderId = committedJournal.creatorId();
        var date = committedJournal.date();
        Ticket ticket = attemptLog.begin(holderId, date);
        try {
            executor.execute(() -> run(committedJournal, ticket));
        } catch (RejectedExecutionException ex) {
            log.warn("报告生成队列已满：用户 {} 在 {}", holderId, date);
            attemptLog.record(ticket, GenerationAttempt.failed("报告生成队列已满"));
            return new GenerationResult(false, GenerationResult.FAILED, "INTERNAL_ERROR", null);
        } catch (RuntimeException ex) {
            log.error("report_dispatch_failed attempt={} holder={} date={} code=INTERNAL_ERROR", ticket.token(), holderId, date);
            attemptLog.record(ticket, GenerationAttempt.failed("报告生成任务投递失败"));
            return new GenerationResult(false, GenerationResult.FAILED, "INTERNAL_ERROR", null);
        }
        return new GenerationResult(true, GenerationResult.IN_PROGRESS, null, null);
    }

    private void run(JournalView journal, Ticket ticket) {
        long holderId = journal.creatorId();
        var date = journal.date();
        try {
            // 后台开始不重新 begin；只允许本次 ticket 仍是当前最新时更新结局。
            insightService.generate(journal, ticket);
        } catch (Throwable ex) {
            log.error("report_worker_failed attempt={} holder={} date={} code=INTERNAL_ERROR", ticket.token(), holderId, date);
            // generate 已记录具体失败时不覆盖；仅在仍为 IN_PROGRESS 时兜底 FAILED。
            attemptLog.last(holderId, date)
                    .filter(attempt -> GenerationOutcome.IN_PROGRESS.value().equals(attempt.outcome()))
                    .ifPresent(attempt -> attemptLog.record(ticket,
                            GenerationAttempt.failed("报告生成失败")));
        }
    }
}
