-- V63 客户授权收回时间与统一物理删除（add-customer-authorization-expiry / D-C1、D-C5）。
--
-- customer_user 增加 revoke_at：预约收回时刻，NULL 表示长期有效；
-- 到期行由清理任务按窄条件物理删除，人工收回也直接物理删除。
-- 移除 disabled_at：不再保留人工撤销历史状态，存量行不回填、
-- 不备份、不做旧库兼容；user_id 的稳定支撑索引（V58）保留，
-- 原 user_id + disabled_at 复合查询索引随之删除。
ALTER TABLE customer_user
    ADD COLUMN revoke_at DATETIME(3) NULL
        COMMENT '预约收回时刻；NULL 表示长期有效' AFTER updated_at,
    ADD INDEX idx_customer_user_revoke (revoke_at, id),
    DROP INDEX idx_customer_user_user_status,
    DROP COLUMN disabled_at;
