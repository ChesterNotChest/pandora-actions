package com.pandora.server.requests;

import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.Task;

/**
 * 任务关联写入前的最小权限/状态快照。
 *
 * <p>关联人替换的预检不能加载 {@link com.pandora.server.schema.Task} 实体到 JPA
 * 一级缓存：等用户锁期间任务可能被关闭，锁后 {@code findById...ForUpdate} 会复用
 * 旧实体。预检用本投影；锁后再次以带行锁的同一投影读取当前状态。
 */
public record TaskAccessSnapshot(long id, long creatorId, Integer departmentId,
                                 long responsibleUserId, TaskStatus status) {
}
