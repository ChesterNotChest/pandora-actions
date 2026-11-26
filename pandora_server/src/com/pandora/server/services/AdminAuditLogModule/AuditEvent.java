package com.pandora.server.services.AdminAuditLogModule;

import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;

/**
 * 一次业务写操作的失败审计意图。
 *
 * <p>只在失败路径构造：动作码、操作者、目标/关联与操作前快照都来自服务层已经
 * 知道的写入语义。创建失败时目标标识保持 {@code null}，即使业务层已经生成过
 * 自增 id 也不回填 —— 该 id 会随事务回滚，不能出现在审计里冒充真实目标。
 *
 * <p>失败操作没有完成，因此 {@code after} 固定为空对象；管理端据此把失败记录与
 * “触发式操作”区分开（只有成功且 after 为空的记录才标记为触发式）。
 *
 * <p>错误码和安全原因由记录器在捕获异常后统一映射，避免业务层把异常文本、
 * SQL 或堆栈写进审计；错误审计自身失败时只写诊断日志，不覆盖原错误。
 */
public record AuditEvent(
        long actorId,
        AuditAction action,
        AuditTargetType targetType,
        Long targetId,
        AuditRelatedType relatedType,
        Long relatedId,
        AuditSnapshot before,
        String errorCode,
        String errorReason
) {

    public AuditEvent {
        before = before == null ? AuditSnapshot.empty() : before;
    }

    /** 单目标、无关联的失败意图。 */
    public static AuditEvent failure(long actorId, AuditAction action, Long targetId,
                                     AuditSnapshot before) {
        return new AuditEvent(actorId, action, action.defaultTargetType(), targetId,
                null, null, before, null, null);
    }

    /** 带显式目标/关联类型的失败意图；标签关系与评论使用。 */
    public static AuditEvent failure(long actorId, AuditAction action,
                                     AuditTargetType targetType, Long targetId,
                                     AuditRelatedType relatedType, Long relatedId,
                                     AuditSnapshot before) {
        return new AuditEvent(actorId, action, targetType, targetId, relatedType, relatedId,
                before, null, null);
    }

    /** 仅在授权并读取真实旧状态后补充；不得传入请求中的尝试值。 */
    public AuditEvent withBefore(AuditSnapshot snapshot) {
        return new AuditEvent(actorId, action, targetType, targetId, relatedType, relatedId,
                snapshot, errorCode, errorReason);
    }

    /** 捕获异常后补齐稳定安全码与原因。 */
    public AuditEvent withError(String code, String reason) {
        return new AuditEvent(actorId, action, targetType, targetId, relatedType, relatedId,
                before, code, reason);
    }
}
