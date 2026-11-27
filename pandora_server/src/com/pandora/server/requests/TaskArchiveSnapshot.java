package com.pandora.server.requests;

import com.pandora.server.schema.TaskStatus;

import java.time.Instant;
import com.pandora.server.schema.Task;

/**
 * 管理员归档任务的只读投影。仓储从 task + 已删除部门直接构造，绝不返回可写 Task 实体。
 */
public record TaskArchiveSnapshot(
        long id,
        String name,
        String detail,
        TaskStatus status,
        long creatorId,
        Integer departmentId,
        long responsibleUserId,
        Instant startTime,
        Instant endTime,
        Instant completedTime,
        Instant createdTime,
        boolean allDay
) {
}
