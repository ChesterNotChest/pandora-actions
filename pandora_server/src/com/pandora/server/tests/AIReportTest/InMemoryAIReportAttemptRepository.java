package com.pandora.server.tests.AIReportTest;

import com.pandora.server.tests.shared.EntityIds;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.AIReportRepository.AIReportAttemptRepository;
import com.pandora.server.schema.AIReportAttempt;

import java.time.LocalDate;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

/** 最近报告生成尝试仓储的内存替身。 */
public class InMemoryAIReportAttemptRepository implements AIReportAttemptRepository {

    private final Map<String, AIReportAttempt> byKey = new LinkedHashMap<>();
    private final AtomicLong sequence = new AtomicLong();

    @Override
    public synchronized Optional<AIReportAttempt> findByHolderIdAndReportDateAndDisabledFalse(
            Long holderId, LocalDate reportDate) {
        AIReportAttempt attempt = byKey.get(key(holderId, reportDate));
        return attempt == null || attempt.isDisabled() ? Optional.empty() : Optional.of(attempt);
    }

    @Override
    public synchronized int expireInterrupted(Long holderId, LocalDate reportDate, long leaseSeconds) {
        AIReportAttempt attempt = byKey.get(key(holderId, reportDate));
        if (attempt == null || attempt.isDisabled() || !"IN_PROGRESS".equals(attempt.getOutcome())
                || attempt.getAttemptedAt().isAfter(Instant.now().minusSeconds(leaseSeconds))) {
            return 0;
        }
        EntityIds.assign(attempt, "attemptToken", java.util.UUID.randomUUID().toString());
        EntityIds.assign(attempt, "outcome", "FAILED");
        EntityIds.assign(attempt, "failureReason", "报告生成中断或超时，请重试");
        EntityIds.assign(attempt, "completedAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        return 1;
    }

    @Override
    public synchronized int begin(Long holderId, LocalDate reportDate, String token) {
        AIReportAttempt attempt = byKey.computeIfAbsent(key(holderId, reportDate), ignored -> {
            AIReportAttempt created = new AIReportAttempt(holderId, reportDate, token);
            EntityIds.assign(created, "id", sequence.incrementAndGet());
            EntityIds.assign(created, "holderId", holderId);
            EntityIds.assign(created, "reportDate", reportDate);
            return created;
        });
        EntityIds.assign(attempt, "attemptToken", token);
        EntityIds.assign(attempt, "outcome", "IN_PROGRESS");
        EntityIds.assign(attempt, "failureReason", null);
        EntityIds.assign(attempt, "attemptedAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        EntityIds.assign(attempt, "completedAt", null);
        EntityIds.assign(attempt, "disabled", false);
        return 1;
    }

    @Override
    public synchronized int claimRetry(Long holderId, LocalDate reportDate, String token) {
        AIReportAttempt attempt = byKey.get(key(holderId, reportDate));
        if (attempt == null || attempt.isDisabled() || !"FAILED".equals(attempt.getOutcome())) {
            return 0;
        }
        EntityIds.assign(attempt, "attemptToken", token);
        EntityIds.assign(attempt, "outcome", "IN_PROGRESS");
        EntityIds.assign(attempt, "failureReason", null);
        EntityIds.assign(attempt, "attemptedAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        EntityIds.assign(attempt, "completedAt", null);
        return 1;
    }

    @Override
    public synchronized int complete(Long holderId, LocalDate reportDate, String token,
                                     String outcome, String reason) {
        AIReportAttempt attempt = byKey.get(key(holderId, reportDate));
        if (attempt == null || !token.equals(attempt.getAttemptToken()) || attempt.isDisabled()) {
            return 0;
        }
        EntityIds.assign(attempt, "outcome", outcome);
        EntityIds.assign(attempt, "failureReason", reason);
        EntityIds.assign(attempt, "completedAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        return 1;
    }

    private static String key(Long holderId, LocalDate reportDate) {
        return holderId + "@" + reportDate;
    }
}
