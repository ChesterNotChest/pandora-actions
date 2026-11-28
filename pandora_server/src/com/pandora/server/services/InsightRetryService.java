package com.pandora.server.services;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.AIReportModule.InsightOperations;


import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.ReportReadResult;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.Optional;
import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.JournalSaveResult;

/**
 * 仅本人、今天、最近一次真实失败可用的受限重试。
 *
 * <p>不做通用手动生成：没有持有者、日期或报告内容参数，目标由已认证身份与
 * 业务时区（默认 +08:00）业务当天推导。重试只重新执行与自动生成相同的链路，当前已保存的
 * 日志原文是唯一输入，客户端不能借重试写入报告字段，也不扩大 {@code airp.edit}。
 *
 * <p>并发保护在 {@link ReportAttemptService#beginRetry}：只有把最新
 * {@code FAILED} 原子换成 {@code IN_PROGRESS} 的调用才能入队。HTTP 只返回
 * 当前读取快照（{@code lastAttempt=IN_PROGRESS}、{@code canRetry=false}），
 * 不等待模型。
 */
@Service
public class InsightRetryService {

    private final InsightOperations insightService;
    private final JournalReportPort reports;
    private final ReportAttemptService attemptLog;
    private final CurrentJournalService currentJournals;
    private final BusinessDate businessDate;

    public InsightRetryService(InsightOperations insightService,
                               JournalReportPort reports,
                               ReportAttemptService attemptLog,
                               CurrentJournalService currentJournals,
                               BusinessDate businessDate) {
        this.insightService = insightService;
        this.reports = reports;
        this.attemptLog = attemptLog;
        this.currentJournals = currentJournals;
        this.businessDate = businessDate;
    }

    /**
     * 对当前登录者今天的最近一次真实失败发起一次异步重试。
     *
     * @param actor 已认证身份；不接受客户端指定目标
     * @return 入队后的当前读取快照；成功入队时 {@code lastAttempt=IN_PROGRESS}
     * @throws BusinessException 无资格、无原文或重试进行中为 {@code STATE_CONFLICT}；
     *                           队列拒绝或投递失败为 {@code INTERNAL_ERROR}
     */
    public ReportReadResult retry(UserFact actor) {
        long holderId = actor.id();
        LocalDate today = businessDate.today();

        Optional<Ticket> claimed = attemptLog.beginRetry(holderId, today);
        if (claimed.isEmpty()) {
            throw ApiErrors.stateConflict("没有可重试的最近一次真实失败，或重试已在运行");
        }
        Ticket retryTicket = claimed.get();

        JournalView current;
        try {
            current = currentJournals.current(holderId, today).orElse(null);
        } catch (RuntimeException ex) {
            attemptLog.record(retryTicket, GenerationAttempt.failed("读取当前日志原文失败"));
            throw ApiErrors.internalError("读取当前日志原文失败");
        }
        if (current == null) {
            attemptLog.record(retryTicket, GenerationAttempt.noContent());
            throw ApiErrors.stateConflict("当前没有已保存的日志原文，不能重试");
        }

        GenerationResult submission;
        try {
            submission = reports.submit(current);
        } catch (RuntimeException ex) {
            attemptLog.record(retryTicket, GenerationAttempt.failed("报告重试任务投递失败"));
            throw ApiErrors.internalError("报告重试任务投递失败");
        }
        if (submission == null || !submission.accepted()) {
            // 投递实现已用新 ticket 记录 FAILED；这里只在仍是 retry ticket 时兜底。
            attemptLog.record(retryTicket, GenerationAttempt.failed("报告生成队列已满"));
            throw ApiErrors.internalError("报告生成队列已满，请稍后重试");
        }

        // 只返回入队后的读取快照，不在 HTTP 内等待模型。
        return insightService.read(actor, null, today);
    }
}
