package com.pandora.server.repositories;

import com.pandora.server.schema.Journal;
import com.pandora.server.schema.RecordStatus;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

/** 日志的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。 */
public interface JournalRepository extends LogicalRepository<Journal, Long> {

    /** 「人 + 日期」是唯一维度，故这里返回 Optional 而不是 List。 */
    Optional<Journal> findByUserIdAndLogDate(Long userId, LocalDate logDate);

    List<Journal> findByUserIdAndRecordStatusOrderByLogDateDesc(Long userId, RecordStatus recordStatus);

    List<Journal> findByUserIdInAndRecordStatusOrderByLogDateDesc(Collection<Long> userIds,
                                                                 RecordStatus recordStatus);

    List<Journal> findByLogDateAndRecordStatus(LocalDate logDate, RecordStatus recordStatus);

    long countByLogDateAndRecordStatus(LocalDate logDate, RecordStatus recordStatus);
}
