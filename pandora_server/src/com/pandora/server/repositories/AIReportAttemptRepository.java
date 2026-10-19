package com.pandora.server.repositories;

import com.pandora.server.schema.AIReportAttempt;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.Optional;

/** 最近一次 AI 报告生成尝试的持久化入口。 */
public interface AIReportAttemptRepository extends Repository<AIReportAttempt, Long> {

    Optional<AIReportAttempt> findByHolderIdAndReportDateAndDisabledFalse(
            Long holderId, LocalDate reportDate);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "insert into ai_report_attempt "
            + "(holder_id, report_date, attempt_token, outcome, failure_reason, "
            + "attempted_at, completed_at, disabled) "
            + "values (:holderId, :reportDate, :token, 'IN_PROGRESS', null, now(6), null, false) "
            + "on duplicate key update attempt_token = values(attempt_token), "
            + "outcome = 'IN_PROGRESS', failure_reason = null, attempted_at = now(6), "
            + "completed_at = null, disabled = false", nativeQuery = true)
    int begin(@Param("holderId") Long holderId,
              @Param("reportDate") LocalDate reportDate,
              @Param("token") String token);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "update ai_report_attempt set outcome = :outcome, "
            + "failure_reason = :reason, completed_at = now(6) "
            + "where holder_id = :holderId and report_date = :reportDate "
            + "and attempt_token = :token and disabled = false", nativeQuery = true)
    int complete(@Param("holderId") Long holderId,
                 @Param("reportDate") LocalDate reportDate,
                 @Param("token") String token,
                 @Param("outcome") String outcome,
                 @Param("reason") String reason);
}
