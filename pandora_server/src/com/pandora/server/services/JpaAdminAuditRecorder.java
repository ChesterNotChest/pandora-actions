package com.pandora.server.services;

import com.pandora.server.ports.AuditActorFactsPort;
import com.pandora.server.repositories.BusinessAuditLogRepository;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * 系统日志的数据库追加实现。
 *
 * <p>必须在业务写事务内调用；追加使用当前事务并在返回前 flush，使约束/连接失败
 * 立即冒泡并回滚业务，而不是等到业务响应发出后才失败。本实现只做追加，
 * 不提供查询、修改或删除。
 */
@Component
public class JpaAdminAuditRecorder implements AdminAuditRecorder {

    private final BusinessAuditLogRepository logs;
    private final AuditActorFactsPort actors;
    private final BusinessTime time;

    public JpaAdminAuditRecorder(BusinessAuditLogRepository logs,
                                 AuditActorFactsPort actors,
                                 BusinessTime time) {
        this.logs = logs;
        this.actors = actors;
        this.time = time;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void record(long actorId,
                       AuditAction action,
                       AuditTargetType targetType,
                       Long targetId,
                       AuditRelatedType relatedType,
                       Long relatedId) {
        validate(action, targetType, targetId, relatedType, relatedId);
        AuditActorFactsPort.Snapshot actor = actors.find(actorId)
                .orElseThrow(() -> new IllegalStateException("审计操作者不存在: " + actorId));
        BusinessAuditLog entry = new BusinessAuditLog(
                BusinessTime.truncateToMillis(time.now()),
                actorId,
                actor.name(),
                actor.position(),
                action,
                targetType,
                targetId,
                relatedType,
                relatedId);
        logs.save(entry);
    }

    private static void validate(AuditAction action,
                                 AuditTargetType targetType,
                                 Long targetId,
                                 AuditRelatedType relatedType,
                                 Long relatedId) {
        if (action == null || targetType == null) {
            throw new IllegalArgumentException("审计动作与目标类型不能为空");
        }
        if (!action.targetTypes().contains(targetType)) {
            throw new IllegalArgumentException("动作 " + action + " 不接受目标类型 " + targetType);
        }
        if (action.targetRequired() && (targetId == null || targetId <= 0)) {
            throw new IllegalArgumentException("动作 " + action + " 必须带正数目标标识");
        }
        if (targetId != null && targetId <= 0) {
            throw new IllegalArgumentException("审计目标标识必须为正数");
        }
        boolean relatedExpected = !action.relatedTypes().isEmpty();
        if (relatedExpected != (relatedType != null)) {
            throw new IllegalArgumentException("动作 " + action + " 的关联类型与声明不一致");
        }
        if (relatedType != null && !action.relatedTypes().contains(relatedType)) {
            throw new IllegalArgumentException("动作 " + action + " 不接受关联类型 " + relatedType);
        }
        if ((relatedType == null) != (relatedId == null)) {
            throw new IllegalArgumentException("审计关联类型与关联标识必须成对");
        }
        if (relatedId != null && relatedId <= 0) {
            throw new IllegalArgumentException("审计关联标识必须为正数");
        }
    }
}
