ALTER TABLE customer ADD COLUMN source_order_at DATETIME(3) NULL;

ALTER TABLE business_audit_log DROP CHECK ck_business_audit_target_present;

ALTER TABLE business_audit_log ADD CONSTRAINT ck_business_audit_target_present
    CHECK (success = FALSE OR target_type = 'GOAL_HOME' OR target_id IS NOT NULL
        OR (action_code = 'CUSTOMER_IMPORT' AND target_type = 'CUSTOMER'));
