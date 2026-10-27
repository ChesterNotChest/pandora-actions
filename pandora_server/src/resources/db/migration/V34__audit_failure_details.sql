-- V34：系统日志从“仅成功最小字段”扩展为成功/失败统一记录。
-- 不修改已应用的 V32；这里只追加列、约束与索引。
ALTER TABLE business_audit_log
    ADD COLUMN success BOOLEAN NOT NULL DEFAULT TRUE AFTER related_id,
    ADD COLUMN error_code VARCHAR(64) NULL AFTER success,
    ADD COLUMN error_reason VARCHAR(255) NULL AFTER error_code,
    ADD COLUMN details TEXT NULL AFTER error_reason,
    ADD COLUMN details_truncated BOOLEAN NOT NULL DEFAULT FALSE AFTER details;

-- 原有约束只允许 GOAL_HOME 空目标；失败审计允许创建尚未产生真实 id 时为空。
ALTER TABLE business_audit_log
    DROP CHECK ck_business_audit_target_required;

ALTER TABLE business_audit_log
    ADD CONSTRAINT ck_business_audit_target_positive
        CHECK (target_id IS NULL OR target_id > 0),
    ADD CONSTRAINT ck_business_audit_target_present
        CHECK (success = FALSE OR target_type = 'GOAL_HOME' OR target_id IS NOT NULL);

CREATE INDEX ix_business_audit_result ON business_audit_log (success, occurred_at);
