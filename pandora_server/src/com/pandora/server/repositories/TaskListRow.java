package com.pandora.server.repositories;

import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import java.time.LocalDateTime;

/** 集合查询专用投影；不加载摘要之外的实体列。 */
public record TaskListRow(
        Long id,
        String name,
        TaskStatus status,
        Long creatorId,
        LocalDateTime startTime,
        LocalDateTime endTime,
        LocalDateTime createdTime
) {
    public static TaskListRow of(Task value) {
        return new TaskListRow(
                value.getId(),
                value.getName(),
                value.getStatus(),
                value.getCreatorId(),
                value.getStartTime(),
                value.getEndTime(),
                value.getCreatedTime());
    }
}
