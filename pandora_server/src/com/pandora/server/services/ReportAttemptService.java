package com.pandora.server.services;
import com.pandora.server.services.AIReportModule.ReportGenerationExecutorConfig;


import com.pandora.server.repositories.AIReportRepository.AIReportAttemptRepository;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.GenerationOutcome;
import com.pandora.server.schema.AIReportAttempt;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import com.pandora.server.requests.AIReportDtos;

/**
 * 每个「持有者 + 日期」最近一次生成尝试的持久化门面。
 *
 * <p>尝试与成功报告分开保存，因此旧成功内容可以继续读取，最近一次失败也不会因
 * 服务重启或请求落到另一实例而消失。每次投递在 {@code ai_report_attempt} 里写入
 * 一个随机令牌与 {@code IN_PROGRESS}；完成时只更新仍持有该令牌的行，较早尝试晚到
 * 时影响 0 行，不能覆盖后来开始的尝试状态。
 *
 * <p>{@link #beginRetry} 把「最新一次确为 FAILED」与「登记新的 IN_PROGRESS」压成
 * 一条条件 UPDATE：并发点击只有一个请求能取得重试资格，不依赖进程内锁。
 *
 * <p>事务传播为 {@link Propagation#REQUIRES_NEW}：尝试记录要在调用方回滚后仍留下，
 * 并且投递线程开始后台任务前令牌必须已提交。
 */
@Component
public class ReportAttemptService {

    private static final int MAX_REASON_LENGTH = 500;

    private final AIReportAttemptRepository repository;
    private final long leaseSeconds;

    public ReportAttemptService(AIReportAttemptRepository repository) {
        this(repository, "", 15, 180);
    }

    @Autowired
    public ReportAttemptService(AIReportAttemptRepository repository,
                            @Value("${pandora.ai.attempt-timeout-seconds:}") String configuredLease,
                            @Value("${pandora.ai.connect-timeout-seconds:15}") long connectSeconds,
                            @Value("${pandora.ai.read-timeout-seconds:180}") long readSeconds) {
        this.repository = repository;
        if (connectSeconds <= 0 || readSeconds <= 0) {
            throw new IllegalArgumentException("AI 连接与读取超时必须大于 0");
        }
        // 最后一个任务最多等待整个有界队列：为每项数据库处理留 30 秒余量。
        long budget = Math.multiplyExact(ReportGenerationExecutorConfig.QUEUE_CAPACITY + 1L,
                Math.addExact(Math.addExact(connectSeconds, readSeconds), 30L));
        leaseSeconds = configuredLease == null || configuredLease.isBlank()
                ? budget : Long.parseLong(configuredLease.trim());
        if (leaseSeconds <= 0 || leaseSeconds < budget || leaseSeconds > Integer.MAX_VALUE) {
            throw new IllegalArgumentException("报告尝试租约必须在队列超时预算 " + budget
                    + " 秒与 " + Integer.MAX_VALUE + " 秒之间");
        }
    }

    /** 先持久化 IN_PROGRESS；返回令牌供完成写入做条件更新。 */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public Ticket begin(Long holderId, LocalDate date) {
        String token = UUID.randomUUID().toString();
        repository.begin(holderId, date, token);
        return new Ticket(holderId, date, token);
    }

    /**
     * 仅当最近一次尝试是真实失败时，原子地登记新的重试尝试。
     *
     * @return 取得资格时返回新 ticket；成功、无原文、生成中、无记录均空
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public Optional<Ticket> beginRetry(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return Optional.empty();
        }
        repository.expireInterrupted(holderId, date, leaseSeconds);
        String token = UUID.randomUUID().toString();
        int claimed = repository.claimRetry(holderId, date, token);
        return claimed == 0 ? Optional.empty() : Optional.of(new Ticket(holderId, date, token));
    }

    /**
     * 只有当前仍为该 ticket 时才记录结局。
     *
     * @return 是否真正写入；旧 ticket 或已被更新 ticket 取代时返回 false
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public boolean record(Ticket ticket, GenerationAttempt attempt) {
        if (ticket == null || attempt == null) {
            return false;
        }
        int updated = repository.complete(ticket.holderId(), ticket.date(), ticket.token(),
                attempt.outcome(), reasonFor(attempt));
        return updated > 0;
    }

    /** 最近一次尝试是否为真实失败；无记录或尚未结束时为 {@code false}。 */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public boolean canRetry(Long holderId, LocalDate date) {
        return last(holderId, date)
                .map(attempt -> GenerationOutcome.FAILED.value().equals(attempt.outcome()))
                .orElse(false);
    }

    /** 最近一次尝试；以数据库时钟原子回收过期任务，不回收其他实例未过期的租约。 */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public Optional<GenerationAttempt> last(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return Optional.empty();
        }
        repository.expireInterrupted(holderId, date, leaseSeconds);
        return repository.findByHolderIdAndReportDateAndDisabledFalse(holderId, date)
                .map(ReportAttemptService::view);
    }

    private static GenerationAttempt view(AIReportAttempt attempt) {
        return new GenerationAttempt(
                attempt.getOutcome(),
                attempt.getFailureReason(),
                attempt.getCompletedAt() == null ? attempt.getAttemptedAt() : attempt.getCompletedAt());
    }

    /** 失败原因才落库；成功与无原文不留下可能被误读的原因文本。 */
    private static String reasonFor(GenerationAttempt attempt) {
        if (!GenerationOutcome.FAILED.value().equals(attempt.outcome())) {
            return null;
        }
        return truncate(attempt.reason());
    }

    private static String truncate(String reason) {
        if (reason == null || reason.isBlank()) {
            return "报告生成失败";
        }
        return reason.length() <= MAX_REASON_LENGTH ? reason : reason.substring(0, MAX_REASON_LENGTH);
    }

    /** 一次持久化尝试的身份；令牌随行保存，用于条件完成。 */
    public record Ticket(Long holderId, LocalDate date, String token) {
    }
}
