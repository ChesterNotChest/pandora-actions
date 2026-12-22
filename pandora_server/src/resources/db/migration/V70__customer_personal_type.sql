-- 客户类型旧值 ORDINARY 单向硬迁移为 PERSONAL；不保留兼容映射或回退路径。
-- 显式写回 updated_at=updated_at，避免 ON UPDATE CURRENT_TIMESTAMP 改写时间戳。
ALTER TABLE customer DROP CHECK ck_customer_type;

UPDATE customer
SET customer_type = 'PERSONAL', updated_at = updated_at
WHERE customer_type = 'ORDINARY';

ALTER TABLE customer
    ADD CONSTRAINT ck_customer_type CHECK (customer_type IN ('ENTERPRISE', 'PERSONAL'));

ALTER TABLE customer
    MODIFY COLUMN customer_type VARCHAR(16) NOT NULL COMMENT 'ENTERPRISE / PERSONAL';
