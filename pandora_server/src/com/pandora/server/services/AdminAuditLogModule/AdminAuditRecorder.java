package com.pandora.server.services.AdminAuditLogModule;

import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;

/**
 * 强类型审计追加接缝。
 *
 * <p>成功入口只接收固定动作码、目标/关联标识，以及操作前/操作后两份 JSON 快照；
 * 不接收请求体、正文或任意元数据。实现必须与业务写入处于同一事务，追加失败时让
 * 业务回滚。
 *
 * <p>失败入口接收一个已经描述清楚动作、目标与操作前快照的 {@link AuditEvent}，
 * 由实现负责在原业务事务回滚后以独立事务追加；失败审计自身失败只能写诊断日志，
 * 不能覆盖原错误。{@link #NOOP} 只用于既有直接构造服务实例的测试兼容；Spring
 * 生产装配始终注入 {@link JpaAdminAuditRecorder}，不存在生产静默跳过。
 */
public interface AdminAuditRecorder {

    /** 测试兼容占位；生产 bean 不使用。 */
    AdminAuditRecorder NOOP = new AdminAuditRecorder() {
        @Override
        public void record(long actorId, AuditAction action, AuditTargetType targetType,
                           Long targetId, AuditRelatedType relatedType, Long relatedId,
                           AuditSnapshot before, AuditSnapshot after) {
            // 测试替身：不落库。
        }

        @Override
        public void failure(AuditEvent event, RuntimeException cause) {
            // 测试替身：不落库。
        }
    };

    /**
     * 追加一条成功审计。
     *
     * @param actorId     认证操作者标识
     * @param action      固定动作码
     * @param targetType  目标类型；须由动作允许
     * @param targetId    目标标识；除目标首页配置外成功路径必须为正数
     * @param relatedType 关联类型；须与动作声明一致
     * @param relatedId   关联标识；与关联类型成对
     * @param before      操作前快照；创建操作为空对象
     * @param after       操作后快照；触发式操作（无新业务状态）为空对象
     */
    void record(long actorId, AuditAction action, AuditTargetType targetType, Long targetId,
                AuditRelatedType relatedType, Long relatedId,
                AuditSnapshot before, AuditSnapshot after);

    /**
     * 记录一次已认证业务写失败。
     *
     * <p>必须在原业务事务回滚后追加；不能写在即将回滚的同一事务里。实现不得
     * 因失败审计自身异常而改变 {@code cause} 对应的原始错误。
     */
    void failure(AuditEvent event, RuntimeException cause);

    /** 单目标、无关联、同时带前后快照的成功入口。 */
    default void record(long actorId, AuditAction action, Long targetId,
                        AuditSnapshot before, AuditSnapshot after) {
        record(actorId, action, action.defaultTargetType(), targetId, null, null, before, after);
    }

    /** 单目标、无关联、只有操作后快照的成功入口；操作前按空对象处理。 */
    default void record(long actorId, AuditAction action, Long targetId, AuditSnapshot after) {
        record(actorId, action, action.defaultTargetType(), targetId, null, null,
                AuditSnapshot.empty(), after);
    }

    /** 单目标、有关联、同时带前后快照的成功入口。 */
    default void record(long actorId, AuditAction action, Long targetId,
                        AuditRelatedType relatedType, Long relatedId,
                        AuditSnapshot before, AuditSnapshot after) {
        record(actorId, action, action.defaultTargetType(), targetId,
                relatedType, relatedId, before, after);
    }
}
