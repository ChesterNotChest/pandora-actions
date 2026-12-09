-- V64 客户授权收回时间与统一物理删除（add-customer-authorization-expiry / D-C1、D-C5）。
--
-- customer_user 增加 revoke_at：预约收回时刻，NULL 表示长期有效；
-- 到期行由清理任务按窄条件物理删除，人工收回也直接物理删除。
-- 移除 disabled_at：不再保留人工撤销历史状态，不做旧库兼容。
-- 已人工收回的存量行（disabled_at IS NOT NULL）先物理删除，
-- 否则它们升级后 revoke_at 为 NULL，会被有效谓词误判为长期有效，
-- 让原本被拒绝的员工重新获得访问。旧有效行不受影响。
ALTER TABLE customer_user
    ADD COLUMN revoke_at DATETIME(3) NULL
        COMMENT '预约收回时刻；NULL 表示长期有效' AFTER updated_at,
    ADD INDEX idx_customer_user_revoke (revoke_at, id),
    DROP INDEX idx_customer_user_user_status;

DELETE FROM customer_user
WHERE disabled_at IS NOT NULL;

ALTER TABLE customer_user
    DROP COLUMN disabled_at;
