package com.pandora.server.repositories;

import com.pandora.server.schema.AiReport;
import com.pandora.server.schema.RecordStatus;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

/** AI 报告的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。 */
public interface AiReportRepository extends LogicalRepository<AiReport, Long> {

    /** 「用户 + 日期」是唯一维度，故返回 Optional：当天有则编辑，无则新建。 */
    Optional<AiReport> findByUserIdAndReportDate(Long userId, LocalDate reportDate);

    List<AiReport> findByUserIdAndRecordStatusOrderByReportDateDesc(Long userId, RecordStatus recordStatus);

    List<AiReport> findByUserIdInAndRecordStatusOrderByReportDateDesc(Collection<Long> userIds,
                                                                     RecordStatus recordStatus);

    Optional<AiReport> findFirstByUserIdAndRecordStatusOrderByReportDateDesc(Long userId,
                                                                            RecordStatus recordStatus);
}
