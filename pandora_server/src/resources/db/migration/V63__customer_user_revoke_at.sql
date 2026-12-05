-- V62 客户授权收回时间（add-customer-authorization-expiry / D-C8）。
--
-- customer_user 增加 revoke_at：预约收回时刻，NULL 表示长期有效；
-- 到期行由清理任务按窄条件物理删除。保留 disabled_at 原语义，
-- 存量行不回填、不备份、不做旧库兼容。
ALTER TABLE customer_user
    ADD COLUMN revoke_at DATETIME(3) NULL
        COMMENT '预约收回时刻；NULL 表示长期有效' AFTER disabled_at,
    ADD INDEX idx_customer_user_revoke (revoke_at, id);
