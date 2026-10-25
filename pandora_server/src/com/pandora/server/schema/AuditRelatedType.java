package com.pandora.server.schema;

/**
 * 系统日志中的关联类型。
 *
 * <p>只表达“这次变更还牵涉哪一个既有业务对象”的标识，不保存名称或正文。
 */
public enum AuditRelatedType {
    USER,
    TAG,
    TASK,
    JOURNAL
}
