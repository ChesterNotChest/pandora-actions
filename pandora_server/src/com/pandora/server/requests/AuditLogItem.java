package com.pandora.server.requests;

import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;

import java.time.Instant;
import java.util.List;

/**
 * 系统日志查询响应条目。
 *
 * <p>字段是服务端安全白名单：稳定记录 id、发生时刻、操作者快照、动作、目标与按需
 * 关联、成功标志、失败安全码/原因、结构化详情与截断标志。不包含名称、正文、密码、
 * 请求体、差异或自由文本元数据。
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
        List<AuditDetail> details,
        boolean detailsTruncated) {

    public AuditLogItem {
        details = details == null ? List.of() : List.copyOf(details);
    }
}
