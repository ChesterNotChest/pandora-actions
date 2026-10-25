package com.pandora.server.services;

import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;

/**
 * 强类型审计追加接缝。
 *
 * <p>参数只有操作者、固定动作码与目标/关联标识；不接收请求体、正文、字段差异
 * 或任意元数据。实现必须与业务写入处于同一事务，追加失败时让业务回滚。
 *
 * <p>{@link #NOOP} 只用于既有直接构造服务实例的测试兼容；Spring 生产装配始终
 * 注入 {@link JpaAdminAuditRecorder}，不存在生产静默跳过。
 */
public interface AdminAuditRecorder {

    /** 测试兼容占位；生产 bean 不使用。 */
    AdminAuditRecorder NOOP = (actorId, action, targetType, targetId, relatedType, relatedId) -> { };

    /**
     * 追加一条审计。
     *
     * @param actorId    认证操作者标识
     * @param action     固定动作码
     * @param targetType 目标类型；须由动作允许
     * @param targetId   目标标识；除目标首页配置外不得为空
     * @param relatedType 关联类型；须与动作声明一致
     * @param relatedId  关联标识；与关联类型成对
     */
    void record(long actorId,
                AuditAction action,
                AuditTargetType targetType,
                Long targetId,
                AuditRelatedType relatedType,
                Long relatedId);

    /** 单目标、无关联动作。 */
    default void record(long actorId, AuditAction action, Long targetId) {
        record(actorId, action, action.defaultTargetType(), targetId, null, null);
    }

    /** 单目标、有关联动作。 */
    default void record(long actorId, AuditAction action, Long targetId,
                        AuditRelatedType relatedType, Long relatedId) {
        record(actorId, action, action.defaultTargetType(), targetId, relatedType, relatedId);
    }
}
