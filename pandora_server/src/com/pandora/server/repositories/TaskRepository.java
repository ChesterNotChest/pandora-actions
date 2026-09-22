package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;

/**
 * 任务的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。
 *
 * <p>本接口刻意<b>不继承</b> {@code JpaSpecificationExecutor}：后者带
 * {@code delete(Specification)} 与 {@code deleteAll(Specification)}，
 * 继承它等于把物理删除能力放回数据访问层，与本项目的核心约束冲突。
 * 需要组合条件时在此显式声明方法。
 */
public interface TaskRepository extends LogicalRepository<Task, Long> {

    List<Task> findByRecordStatusOrderByIdDesc(RecordStatus recordStatus);

    List<Task> findByCreatorIdAndRecordStatus(Long creatorId, RecordStatus recordStatus);

    List<Task> findByCreatorIdInAndRecordStatus(Collection<Long> creatorIds, RecordStatus recordStatus);

    /** 「视图」用：落在某段时间内的任务。按开始时间取。 */
    List<Task> findByStartTimeBetweenAndRecordStatus(LocalDateTime from, LocalDateTime to,
                                                     RecordStatus recordStatus);

    List<Task> findByRecordStatusAndStatus(RecordStatus recordStatus, TaskStatus status);

    long countByRecordStatus(RecordStatus recordStatus);

    long countByRecordStatusAndStatus(RecordStatus recordStatus, TaskStatus status);
}
