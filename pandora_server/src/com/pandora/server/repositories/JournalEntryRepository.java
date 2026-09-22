package com.pandora.server.repositories;

import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.RecordStatus;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;

/**
 * 日志条的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。
 *
 * <p>「删除日志条」在链路上是模型的批量修改参数之一，落到实现即置
 * {@code record_status} 为 DISABLED。
 */
public interface JournalEntryRepository extends LogicalRepository<JournalEntry, Long> {

    List<JournalEntry> findByJournalIdAndRecordStatus(Long journalId, RecordStatus recordStatus);

    List<JournalEntry> findByTaskIdAndRecordStatus(Long taskId, RecordStatus recordStatus);

    List<JournalEntry> findByTaskIdInAndRecordStatus(Collection<Long> taskIds, RecordStatus recordStatus);

    List<JournalEntry> findByJournalIdInAndRecordStatus(Collection<Long> journalIds, RecordStatus recordStatus);

    /** 「我的」页面的贡献热力图：按创建时间落在某区间内的日志条。 */
    List<JournalEntry> findByCreatedAtBetweenAndRecordStatus(LocalDateTime from, LocalDateTime to,
                                                            RecordStatus recordStatus);

    long countByRecordStatus(RecordStatus recordStatus);
}
