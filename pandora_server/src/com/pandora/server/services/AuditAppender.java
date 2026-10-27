package com.pandora.server.services;

import com.pandora.server.ports.AuditActorFactsPort;
import com.pandora.server.repositories.BusinessAuditLogRepository;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import org.springframework.stereotype.Component;

/**
 * 审计行的统一构造入口。
 *
 * <p>成功和失败共用同一套字段校验与 actor 快照读取；事务边界由调用方决定：成功
 * 路径传入业务事务，失败路径由 {@link AuditFailureWriter} 用独立事务调用。本类
 * 不查询业务目标、不补名称、不读取请求体。</p>
 */
@Component
public class AuditAppender {

    private final BusinessAuditLogRepository logs;
    private final AuditActorFactsPort actors;
    private final BusinessTime time;

    public AuditAppender(BusinessAuditLogRepository logs,
                         AuditActorFactsPort actors,
                         BusinessTime time) {
        this.logs = logs;
        this.actors = actors;
        this.time = time;
    }

    /** 成功审计：与业务写入同事务，追加失败立即冒泡。 */
    public BusinessAuditLog appendSuccess(long actorId, AuditAction action,
                                          AuditTargetType targetType, Long targetId,
                                          AuditRelatedType relatedType, Long relatedId,
                                          AuditDetails details) {
        return append(actorId, action, targetType, targetId, relatedType, relatedId,
                details, true, null, null);
    }

    /** 失败审计：由独立事务调用，错误码/原因必须已经映射为安全文案。 */
    public BusinessAuditLog appendFailure(AuditEvent event) {
        return append(event.actorId(), event.action(), event.targetType(), event.targetId(),
                event.relatedType(), event.relatedId(), event.details(),
                false, eventErrorCode(event), eventErrorReason(event));
    }

    private BusinessAuditLog append(long actorId, AuditAction action,
                                    AuditTargetType targetType, Long targetId,
                                    AuditRelatedType relatedType, Long relatedId,
                                    AuditDetails details, boolean success,
                                    String errorCode, String errorReason) {
        validate(action, targetType, targetId, relatedType, relatedId, success);
        if (!success && (errorCode == null || errorReason == null)) {
            throw new IllegalArgumentException("失败审计必须带安全错误码与原因");
        }
        AuditActorFactsPort.Snapshot actor = actors.find(actorId)
                .orElseThrow(() -> new IllegalStateException("审计操作者不存在: " + actorId));
        AuditDetails safe = details == null ? AuditDetails.empty() : details;
        AuditDetails withBaseline = safe.withBaseline(targetType, relatedType);
        // 成功路径的未知键让业务回滚；失败路径只保留动作白名单并标记截断。
        AuditDetails enforced = AuditDetailPolicy.enforce(action, withBaseline, success);
        AuditDetailsCodec.Encoded encoded = AuditDetailsCodec.encode(enforced);
        BusinessAuditLog entry = new BusinessAuditLog(
                BusinessTime.truncateToMillis(time.now()),
                actorId,
                actor.name(),
                actor.position(),
                action,
                targetType,
                targetId,
                relatedType,
                relatedId,
                success,
                errorCode,
                errorReason,
                encoded.json(),
                encoded.truncated());
        return logs.save(entry);
    }

    private static void validate(AuditAction action,
                                 AuditTargetType targetType,
                                 Long targetId,
                                 AuditRelatedType relatedType,
                                 Long relatedId,
                                 boolean success) {
        if (action == null || targetType == null) {
            throw new IllegalArgumentException("审计动作与目标类型不能为空");
        }
        if (!action.targetTypes().contains(targetType)) {
            throw new IllegalArgumentException("动作 " + action + " 不接受目标类型 " + targetType);
        }
        if (targetId != null && targetId <= 0) {
            throw new IllegalArgumentException("审计目标标识必须为正数");
        }
        if (success && action.targetRequired() && targetId == null
                && targetType != AuditTargetType.GOAL_HOME) {
            throw new IllegalArgumentException("动作 " + action + " 必须带正数目标标识");
        }
        boolean relatedExpected = !action.relatedTypes().isEmpty();
        if (success && relatedExpected != (relatedType != null)) {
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

    /** 失败意图本身不携带文案；这里只允许安全码进入落库字段。 */
    private static String eventErrorCode(AuditEvent event) {
        return event.errorCode();
    }

    private static String eventErrorReason(AuditEvent event) {
        return event.errorReason();
    }
}
