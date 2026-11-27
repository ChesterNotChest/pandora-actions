package com.pandora.server.services.AdminAuditLogModule;

import com.pandora.server.services.shared.BusinessTime;

import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import org.springframework.stereotype.Component;
import com.pandora.server.services.AuditFailureService;

/**
 * 审计行的统一构造入口。
 *
 * <p>成功和失败共用同一套字段校验与 actor 快照读取；事务边界由调用方决定：成功
 * 路径传入业务事务，失败路径由 {@link AuditFailureService} 用独立事务调用。本类
 * 不查询业务目标、不补名称、不读取请求体。
 *
 * <p>操作前/操作后快照在此统一编码。空的 after 快照按触发式操作落为 NULL；
 * 空的 before 快照仍保存为 `{}`，使“创建操作没有前态”与“字段缺失”可区分。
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
                                          AuditSnapshot before, AuditSnapshot after) {
        return append(actorId, action, targetType, targetId, relatedType, relatedId,
                before, after, true, null, null);
    }

    /** 失败审计：由独立事务调用，错误码/原因必须已经映射为安全文案。 */
    public BusinessAuditLog appendFailure(AuditEvent event) {
        return append(event.actorId(), event.action(), event.targetType(), event.targetId(),
                event.relatedType(), event.relatedId(), event.before(), null,
                false, eventErrorCode(event), eventErrorReason(event));
    }

    private BusinessAuditLog append(long actorId, AuditAction action,
                                    AuditTargetType targetType, Long targetId,
                                    AuditRelatedType relatedType, Long relatedId,
                                    AuditSnapshot before, AuditSnapshot after,
                                    boolean success, String errorCode, String errorReason) {
        validate(action, targetType, targetId, relatedType, relatedId, success);
        if (!success && (errorCode == null || errorReason == null)) {
            throw new IllegalArgumentException("失败审计必须带安全错误码与原因");
        }
        AuditActorFactsPort.Snapshot actor = actors.find(actorId)
                .orElseThrow(() -> new IllegalStateException("审计操作者不存在: " + actorId));
        AuditSnapshotCodec.Encoded beforeEncoded =
                AuditSnapshotCodec.encode(before == null ? AuditSnapshot.empty() : before);
        AuditSnapshotCodec.Encoded afterEncoded = after == null || after.isEmpty()
                ? null
                : AuditSnapshotCodec.encode(after);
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
                beforeEncoded.json(),
                afterEncoded == null ? null : afterEncoded.json(),
                beforeEncoded.truncated(),
                afterEncoded != null && afterEncoded.truncated());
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
