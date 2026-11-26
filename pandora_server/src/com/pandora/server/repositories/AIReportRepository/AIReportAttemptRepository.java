package com.pandora.server.repositories.AIReportRepository;

import com.pandora.server.repositories.*;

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

    /** 数据库时钟裁定租约过期；撤换令牌，使失联实例晚到的回调不能复活旧尝试。 */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "update ai_report_attempt set outcome = 'FAILED', "
            + "failure_reason = '报告生成中断或超时，请重试', completed_at = now(3), "
            + "attempt_token = UUID() "
            + "where holder_id = :holderId and report_date = :reportDate "
            + "and outcome = 'IN_PROGRESS' and disabled = false "
            + "and attempted_at <= timestampadd(SECOND, (0 - :leaseSeconds), now(3))", nativeQuery = true)
    int expireInterrupted(@Param("holderId") Long holderId,
                          @Param("reportDate") LocalDate reportDate,
                          @Param("leaseSeconds") long leaseSeconds);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "insert into ai_report_attempt "
            + "(holder_id, report_date, attempt_token, outcome, failure_reason, "
            + "attempted_at, completed_at, disabled) "
            + "values (:holderId, :reportDate, :token, 'IN_PROGRESS', null, now(3), null, false) "
            + "on duplicate key update attempt_token = values(attempt_token), "
            + "outcome = 'IN_PROGRESS', failure_reason = null, attempted_at = now(3), "
            + "completed_at = null, disabled = false", nativeQuery = true)
    int begin(@Param("holderId") Long holderId,
              @Param("reportDate") LocalDate reportDate,
              @Param("token") String token);

    /**
     * 仅当最近一次尝试确为 {@code FAILED} 时，原子地登记一次新的
     * {@code IN_PROGRESS} 并换发令牌。
     *
     * <p>资格判定与写入在同一条 UPDATE 里完成：并发重试只有一个请求能命中
     * {@code outcome = 'FAILED'}，另一个影响 0 行。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "update ai_report_attempt set attempt_token = :token, "
            + "outcome = 'IN_PROGRESS', failure_reason = null, attempted_at = now(3), "
            + "completed_at = null "
            + "where holder_id = :holderId and report_date = :reportDate "
            + "and outcome = 'FAILED' and disabled = false", nativeQuery = true)
    int claimRetry(@Param("holderId") Long holderId,
                   @Param("reportDate") LocalDate reportDate,
                   @Param("token") String token);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "update ai_report_attempt set outcome = :outcome, "
            + "failure_reason = :reason, completed_at = now(3) "
            + "where holder_id = :holderId and report_date = :reportDate "
            + "and attempt_token = :token and disabled = false", nativeQuery = true)
    int complete(@Param("holderId") Long holderId,
                 @Param("reportDate") LocalDate reportDate,
                 @Param("token") String token,
                 @Param("outcome") String outcome,
                 @Param("reason") String reason);
}
