package com.pandora.server.services;

import com.pandora.server.repositories.AIReportAttemptRepository;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.schema.AIReportAttempt;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

/**
 * 每个「持有者 + 日期」最近一次生成尝试的持久化门面。
 *
 * <p>尝试与成功报告分开保存，因此旧成功内容可以继续读取，最近一次失败也不会因
 * 服务重启或请求落到另一实例而消失。开始时先写 {@code IN_PROGRESS} 和随机令牌，
 * 完成时只更新仍持有该令牌的行；较早尝试晚到时不能覆盖后来开始的尝试状态。
 */
@Component
public class ReportAttemptLog {

    private static final int MAX_REASON_LENGTH = 500;

    private final AIReportAttemptRepository repository;

    public ReportAttemptLog(AIReportAttemptRepository repository) {
        this.repository = repository;
    }

    /** 先持久化 IN_PROGRESS；返回令牌供完成写入做条件更新。 */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public String begin(Long holderId, LocalDate date) {
        String token = UUID.randomUUID().toString();
        repository.begin(holderId, date, token);
        return token;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void succeeded(Long holderId, LocalDate date, String token) {
        repository.complete(holderId, date, token, "SUCCEEDED", null);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void failed(Long holderId, LocalDate date, String token, String reason) {
        repository.complete(holderId, date, token, "FAILED", truncate(reason));
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void noContent(Long holderId, LocalDate date, String token) {
        repository.complete(holderId, date, token, "NO_CONTENT", null);
    }

    @Transactional(readOnly = true)
    public Optional<GenerationAttempt> last(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return Optional.empty();
        }
        return repository.findByHolderIdAndReportDateAndDisabledFalse(holderId, date)
                .map(ReportAttemptLog::view);
    }

    private static GenerationAttempt view(AIReportAttempt attempt) {
        return new GenerationAttempt(
                attempt.getOutcome(),
                attempt.getFailureReason(),
                attempt.getCompletedAt() == null ? attempt.getAttemptedAt() : attempt.getCompletedAt());
    }

    private static String truncate(String reason) {
        if (reason == null || reason.isBlank()) {
            return "报告生成失败";
        }
        return reason.length() <= MAX_REASON_LENGTH ? reason : reason.substring(0, MAX_REASON_LENGTH);
    }
}
