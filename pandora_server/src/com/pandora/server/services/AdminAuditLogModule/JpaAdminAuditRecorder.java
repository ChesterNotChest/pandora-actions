package com.pandora.server.services.AdminAuditLogModule;

import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.AuditFailureService;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.TaskHistoryModule.TaskRestoreContext;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;


import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.ConcurrencyFailureException;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 系统日志的数据库追加实现。
 *
 * <p>成功追加使用当前业务事务并在返回前 flush，使约束/连接失败立即冒泡并回滚
 * 业务。失败追加不在 catch 里直接落库：先登记事务完成回调，只有原事务确认回滚后，
 * 才由 {@link AuditFailureService} 用 REQUIRES_NEW 独立事务写入。失败审计自身异常
 * 只写诊断日志，原始业务错误原样返回。
 *
 * <p>同一事务内只登记一次失败意图，避免复合写入的嵌套 catch 产生双终态。
 */
@Component
public class JpaAdminAuditRecorder implements AdminAuditRecorder {

    private static final Logger log = LoggerFactory.getLogger(JpaAdminAuditRecorder.class);

    /** 事务级去重键：一次业务事务最多一条失败审计。 */
    private static final Object FAILURE_KEY = new Object();

    private final AuditAppender appender;
    private final AuditFailureService failureWriter;
    @org.springframework.beans.factory.annotation.Autowired
    private TaskVersionRecorder versions;

    public JpaAdminAuditRecorder(AuditAppender appender, AuditFailureService failureWriter) {
        this.appender = appender;
        this.failureWriter = failureWriter;
    }

    @Override
    public void record(long actorId, AuditAction action, AuditTargetType targetType,
                       Long targetId, AuditRelatedType relatedType, Long relatedId,
                       AuditSnapshot before, AuditSnapshot after) {
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new org.springframework.transaction.IllegalTransactionStateException("Audit recording requires an existing transaction");
        }
        if (TaskRestoreContext.active() && targetType == AuditTargetType.TASK && action != AuditAction.TASK_RESTORE) return;
        appender.appendSuccess(actorId, action, targetType, targetId,
                relatedType, relatedId, before, after);
        if (versions != null && targetType == AuditTargetType.TASK && targetId != null && action != AuditAction.TASK_RESTORE) {
            versions.record(actorId, action, targetId, null);
        }
    }

    @Override
    public void failure(AuditEvent event, RuntimeException cause) {
        if (TaskRestoreContext.active() && event != null && event.targetType() == AuditTargetType.TASK) return;
        if (event == null || cause == null) {
            return;
        }
        String code = errorCode(cause);
        if ("UNAUTHENTICATED".equals(code)) {
            // 未认证/凭据失效不是“已认证业务写失败”，也不得伪造操作者。
            return;
        }
        AuditEvent failed = event.withError(code, errorReason(code));
        try {
            if (TransactionSynchronizationManager.isSynchronizationActive()) {
                if (TransactionSynchronizationManager.hasResource(FAILURE_KEY)) {
                    return;
                }
                TransactionSynchronizationManager.bindResource(FAILURE_KEY, Boolean.TRUE);
                TransactionSynchronizationManager.registerSynchronization(
                        new TransactionSynchronization() {
                            @Override
                            public void afterCompletion(int status) {
                                TransactionSynchronizationManager
                                        .unbindResourceIfPossible(FAILURE_KEY);
                                if (status != TransactionSynchronization.STATUS_COMMITTED) {
                                    writeSafely(failed);
                                }
                            }
                        });
                return;
            }
            if (!TransactionSynchronizationManager.isActualTransactionActive()) {
                // 直接构造服务实例的测试/非事务调用：没有待回滚事务，可以立即独立写入。
                writeSafely(failed);
                return;
            }
            // 事务存在但同步被禁用：无法保证“回滚后写入”，宁可不写审计，也不在
            // 即将回滚的事务里留下错误终态。
            log.warn("失败审计未登记：事务同步未启用, action={}", event.action());
        } catch (RuntimeException auditFailure) {
            log.error("失败审计登记异常, action={}, code={}", event.action(), code, auditFailure);
        }
    }

    private void writeSafely(AuditEvent event) {
        try {
            failureWriter.write(event);
        } catch (RuntimeException auditFailure) {
            // 审计系统自身故障不能覆盖原始 400/403/409/500。
            log.error("失败审计写入异常, action={}, code={}",
                    event.action(), event.errorCode(), auditFailure);
        }
    }

    /**
     * 把业务异常映射为稳定安全码。
     *
     * <p>不把异常类名、SQL、堆栈或 message 放进 error_code/error_reason；未知异常
     * 一律收敛到 INTERNAL_ERROR。
     */
    static String errorCode(RuntimeException cause) {
        if (cause instanceof BusinessException business) {
            return normalize(business.code());
        }
        if (cause instanceof ApiException api) {
            return normalize(api.getCode().name());
        }
        if (cause instanceof ConcurrencyFailureException) {
            return "STATE_CONFLICT";
        }
        if (cause instanceof IllegalArgumentException) {
            return "VALIDATION_FAILED";
        }
        return "INTERNAL_ERROR";
    }

    private static String normalize(String code) {
        if (code == null) {
            return "INTERNAL_ERROR";
        }
        return switch (code) {
            case "FORBIDDEN", "VALIDATION_FAILED", "STATE_CONFLICT", "NOT_FOUND",
                 "RATE_LIMITED", "AI_UPSTREAM_FAILED", "INTERNAL_ERROR", "UNAUTHENTICATED" -> code;
            default -> "INTERNAL_ERROR";
        };
    }

    private static String errorReason(String code) {
        return switch (code) {
            case "FORBIDDEN" -> "无权限执行此操作";
            case "VALIDATION_FAILED" -> "请求参数校验失败";
            case "STATE_CONFLICT" -> "当前状态不允许此操作";
            case "NOT_FOUND" -> "请求的资源不存在";
            case "RATE_LIMITED" -> "请求过于频繁";
            case "AI_UPSTREAM_FAILED" -> "上游服务不可用";
            default -> "服务内部错误";
        };
    }
}
