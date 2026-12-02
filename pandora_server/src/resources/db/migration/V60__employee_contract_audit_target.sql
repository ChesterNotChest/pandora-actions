-- V60 劳动合同操作审计目标类型（add-employee-contract-a-backend / D5）。
--
-- V57 的 CHECK 尚未包含 EMPLOYEE_CONTRACT；创建/停用成功审计会写该目标类型。
-- 只扩展枚举约束，不回填、不修改旧记录，也不改变既有 CUSTOMER 等目标语义。
ALTER TABLE business_audit_log
    DROP CHECK ck_business_audit_target_type,
    ADD CONSTRAINT ck_business_audit_target_type CHECK (target_type IN
        ('USER','DEPARTMENT','TEAM','GOAL','GOAL_HOME','TASK','JOURNAL','TAG',
         'COMMENT','CUSTOMER','MEMBERSHIP','CUSTOMER_MEMBERSHIP','CUSTOMER_USER',
         'EMPLOYEE_CONTRACT'));
