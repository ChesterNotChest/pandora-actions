package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonIgnore;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;

import java.time.Instant;
import java.util.Collections;
import java.util.Map;

/**
 * 系统日志查询响应条目。
 *
 * <p>字段是服务端安全白名单：稳定记录 id、发生时刻、操作者快照、动作、目标与按需
 * 关联、成功标志、失败安全码/原因、操作前/操作后 JSON 快照与各自的截断标志。
 *
 * <p>{@code afterJson} 为 {@code null} 表示触发式操作（成功记录没有可观察的新业务
 * 状态）；失败记录的 {@code afterJson} 同样为空，由 {@code success=false} 表示失败，
 * 不按触发式操作展示。
 */
public record AuditLogItem(
        Long id,
        Instant occurredAt,
        long actorUserId,
        String actorName,
        String actorPosition,
        AuditAction action,
        AuditTargetType targetType,
        Long targetId,
        AuditRelatedType relatedType,
        Long relatedId,
        boolean success,
        String errorCode,
        String errorReason,
        Map<String, Object> beforeJson,
        Map<String, Object> afterJson,
        boolean beforeTruncated,
        boolean afterTruncated) {

    public AuditLogItem {
        beforeJson = beforeJson == null
                ? Collections.emptyMap()
                : Collections.unmodifiableMap(beforeJson);
        afterJson = afterJson == null || afterJson.isEmpty()
                ? null
                : Collections.unmodifiableMap(afterJson);
    }

    /** 成功且没有操作后快照：触发式操作。 */
    @JsonIgnore
    public boolean isTrigger() {
        return success && afterJson == null;
    }
}
