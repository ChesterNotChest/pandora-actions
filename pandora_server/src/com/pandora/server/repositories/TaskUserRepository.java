package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.TaskUser;

import java.util.Collection;
import java.util.List;

/**
 * 「任务 — 用户」关联的数据访问。
 *
 * <p>本表是权限判定中「经「任务—用户关系」关联」的依据：{@code hie} 与
 * {@code slf} 都包含经本表产生关联的人，而 {@code crt}（仅创建者）不含。
 */
public interface TaskUserRepository extends LogicalRepository<TaskUser, TaskUser.Key> {

    List<TaskUser> findByUserIdAndRecordStatus(Long userId, RecordStatus recordStatus);

    List<TaskUser> findByTaskIdAndRecordStatus(Long taskId, RecordStatus recordStatus);

    List<TaskUser> findByTaskIdInAndRecordStatus(Collection<Long> taskIds, RecordStatus recordStatus);

    List<TaskUser> findByUserIdInAndRecordStatus(Collection<Long> userIds, RecordStatus recordStatus);
}
