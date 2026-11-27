package com.pandora.server.repositories.TaskUserRepository;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;

import com.pandora.server.repositories.TaskRepository.TaskRepository;

import com.pandora.server.schema.TaskPin;
import org.springframework.data.repository.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/** 个人任务置顶。置顶仅是本人偏好，不改变任务、关联或审核事实。 */
public interface TaskPinRepository extends Repository<TaskPin, Long> {

    /**
     * 个人列表排序：本人有效置顶先于未置顶，组内保持任务既有四键。
     * 只由显式 personalOrder 的普通本人列表使用；目标人员与 associatedOnly 不启用。
     */
    String PERSONAL_ORDER_BY = "ORDER BY CASE WHEN :personalOrder = true AND EXISTS "
            + "(SELECT p.id FROM TaskPin p WHERE p.userId = :pinActorId"
            + " AND p.taskId = t.id AND p.disabled = false) THEN 0 ELSE 1 END ASC, "
            + TaskRepository.ORDER_KEYS;

    TaskPin save(TaskPin pin);

    Optional<TaskPin> findByUserIdAndTaskId(Long userId, Long taskId);

    List<TaskPin> findByUserIdAndTaskIdInAndDisabledFalse(Long userId, Collection<Long> taskIds);
}
