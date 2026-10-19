package com.pandora.server.services;

import com.pandora.server.requests.AIReportDtos.ReportReadResult;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.JournalView;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;

import java.time.LocalDate;

/**
 * 仅本人、今天、最近一次真实失败可用的受限重试。
 *
 * <p>不做通用手动生成：没有持有者、日期或报告内容参数，目标由已认证身份与
 * 东八区业务当天推导。重试只重新执行与自动生成相同的链路，当前已保存的
 * 日志原文是唯一输入，客户端不能借重试写入报告字段，也不扩大 {@code airp.edit}。
 *
 * <p>并发保护在 {@link ReportAttemptLog#beginRetry}：只有把最新
 * {@code FAILED} 原子换成 {@code IN_PROGRESS} 的调用才能启动任务；重复点击
 * 得到 {@code STATE_CONFLICT}。失败后再次尝试时，最近一次失败就是新的
 * {@code FAILED}，仍可重试。
 */
@Service
public class InsightRetryService {

    private final InsightService insightService;
    private final ReportAttemptLog attemptLog;
    private final CurrentJournalReader currentJournals;
    private final BusinessDate businessDate;

    public InsightRetryService(InsightService insightService,
                               ReportAttemptLog attemptLog,
                               CurrentJournalReader currentJournals,
                               BusinessDate businessDate) {
        this.insightService = insightService;
        this.attemptLog = attemptLog;
        this.currentJournals = currentJournals;
        this.businessDate = businessDate;
    }

    /**
     * 对当前登录者今天的最近一次真实失败发起一次重试。
     *
     * @param actor 已认证身份；不接受客户端指定目标
     * @return 重试成功后的报告读取结果
     * @throws BusinessException 无资格、无原文或重试进行中为 {@code STATE_CONFLICT}；
     *                           生成失败沿用统一错误族
     */
    public ReportReadResult retry(UserFact actor) {
        long holderId = actor.id();
        LocalDate today = businessDate.today();

        if (!attemptLog.beginRetry(holderId, today)) {
            throw ApiErrors.stateConflict("没有可重试的最近一次真实失败，或重试已在运行");
        }

        JournalView current;
        try {
            current = currentJournals.current(holderId, today).orElse(null);
        } catch (RuntimeException ex) {
            attemptLog.record(holderId, today, GenerationAttempt.failed("读取当前日志原文失败"));
            throw ApiErrors.internalError("读取当前日志原文失败");
        }
        if (current == null) {
            attemptLog.record(holderId, today, GenerationAttempt.noContent());
            throw ApiErrors.stateConflict("当前没有已保存的日志原文，不能重试");
        }

        try {
            // 走与自动生成相同的入口：首次完整 JSON 或已有内容单工具修订，
            // 原文核验与整份原子上写仍由 InsightService / 仓储保证。
            insightService.generate(current);
        } catch (BusinessException ex) {
            // generate 已把本次失败记为新的 FAILED，读取时 canRetry 会重新为 true。
            throw ex;
        } catch (RuntimeException ex) {
            attemptLog.record(holderId, today, GenerationAttempt.failed("报告重试失败"));
            throw ApiErrors.internalError("报告重试失败");
        }

        // generate 是独立 Bean 的事务方法，返回时已提交；这里读到的是最新结果。
        return insightService.read(actor, null, today);
    }
}
