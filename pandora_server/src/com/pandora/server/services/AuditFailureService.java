package com.pandora.server.services;

import com.pandora.server.services.AdminAuditLogModule.AuditAppender;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;

import com.pandora.server.schema.BusinessAuditLog;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import com.pandora.server.services.AdminAuditLogModule.JpaAdminAuditRecorder;

/**
 * 失败审计的独立事务入口。
 *
 * <p>调用时机必须晚于原业务事务的回滚：{@link JpaAdminAuditRecorder} 通过事务
 * 同步回调在 afterCompletion 阶段进入这里。这里再开 REQUIRES_NEW，确保失败审计
 * 与已回滚的业务事务彻底隔离；本方法抛出的异常由调用方吞掉并写诊断日志，不改变
 * 客户端收到的原始 400/403/409/500。
 */
@Component
public class AuditFailureService {

    private final AuditAppender appender;

    public AuditFailureService(AuditAppender appender) {
        this.appender = appender;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public BusinessAuditLog write(AuditEvent event) {
        return appender.appendFailure(event);
    }
}
