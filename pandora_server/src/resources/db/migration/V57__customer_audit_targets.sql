-- V57：客户/会员审计动作需要新的目标类型；只扩展系统日志枚举，不修改旧记录。
ALTER TABLE business_audit_log
    MODIFY target_type VARCHAR(32) NOT NULL,
    DROP CHECK ck_business_audit_target_type,
    ADD CONSTRAINT ck_business_audit_target_type CHECK (target_type IN
        ('USER','DEPARTMENT','TEAM','GOAL','GOAL_HOME','TASK','JOURNAL','TAG','COMMENT',
         'CUSTOMER','MEMBERSHIP','CUSTOMER_MEMBERSHIP','CUSTOMER_USER'));
