-- 系统日志只追加表。字段是安全白名单：操作者快照、固定动作、目标/关联标识与时刻。
CREATE TABLE business_audit_log (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    occurred_at DATETIME(3) NOT NULL,
    actor_user_id BIGINT NOT NULL,
    actor_name VARCHAR(64) NOT NULL,
    actor_position VARCHAR(16) NOT NULL,
    action_code VARCHAR(64) NOT NULL,
    target_type VARCHAR(16) NOT NULL,
    target_id BIGINT NULL,
    related_type VARCHAR(16) NULL,
    related_id BIGINT NULL,
    CONSTRAINT ck_business_audit_target_type CHECK (target_type IN
        ('USER','DEPARTMENT','TEAM','GOAL','GOAL_HOME','TASK','JOURNAL','TAG','COMMENT')),
    CONSTRAINT ck_business_audit_related_type CHECK (related_type IS NULL OR related_type IN
        ('USER','TAG','TASK','JOURNAL')),
    CONSTRAINT ck_business_audit_target_required CHECK
        (target_type = 'GOAL_HOME' OR target_id IS NOT NULL),
    CONSTRAINT ck_business_audit_related_pair CHECK
        ((related_type IS NULL AND related_id IS NULL)
         OR (related_type IS NOT NULL AND related_id IS NOT NULL)),
    INDEX ix_business_audit_occurred (occurred_at, id),
    INDEX ix_business_audit_actor_name (actor_name),
    INDEX ix_business_audit_action (action_code, occurred_at),
    INDEX ix_business_audit_target (target_type, target_id)
) ENGINE=InnoDB;
