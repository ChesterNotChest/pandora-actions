package com.pandora.server.repositories;

import com.pandora.server.schema.JournalTask;
import com.pandora.server.schema.RecordStatus;

import java.util.Collection;
import java.util.List;

/**
 * 「日志 — 任务」引用关联的数据访问。<b>没有删除方法</b> ——
 * 见 {@link LogicalRepository}。
 *
 * <p>解除引用（编辑日志时把一项勾掉）落到实现即置 {@code record_status}
 * 为 DISABLED，记录仍在表里。
 */
public interface JournalTaskRepository extends LogicalRepository<JournalTask, JournalTask.Key> {

    List<JournalTask> findByJournalIdAndRecordStatus(Long journalId, RecordStatus recordStatus);

    List<JournalTask> findByTaskIdAndRecordStatus(Long taskId, RecordStatus recordStatus);

    List<JournalTask> findByTaskIdInAndRecordStatus(Collection<Long> taskIds, RecordStatus recordStatus);

    List<JournalTask> findByJournalIdInAndRecordStatus(Collection<Long> journalIds, RecordStatus recordStatus);
}
