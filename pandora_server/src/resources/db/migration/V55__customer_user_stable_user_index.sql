-- V55：客户授权的 user_id 外键需要稳定支撑索引。
--
-- 背景：customer_user 原来的查询索引 (user_id, disabled_at, customer_id) 同时被
-- InnoDB 选作 fk_customer_user_user 的支撑索引。撤销授权只改 disabled_at，但该列
-- 在索引键中；更新索引记录时 InnoDB 会重新检查 user_id 外键，对 app_user 父行请求
-- 共享锁。任务绑定协议先锁 actor 用户行（用户 → 部门 → task → customer），此后
-- CustomerUserService 撤销再取 app_user 共享锁就会与绑定事务形成隐式倒序等待，
-- 使撤销无法先提交。
--
-- 修复：新增一个不随 disabled_at 变动的稳定 (user_id) 索引，并让它排在原复合查询
-- 索引之前；原复合索引保留，用于“本人有效客户集合”的 user_id + disabled_at 过滤。
-- 外键、唯一键、查询索引与锁序协议均不删除、不放宽。

ALTER TABLE customer_user
    ADD KEY idx_customer_user_user (user_id);

-- 重建同名列，使稳定索引在 InnoDB 的索引顺序中位于复合查询索引之前。
ALTER TABLE customer_user
    DROP KEY idx_customer_user_user_status;

ALTER TABLE customer_user
    ADD KEY idx_customer_user_user_status (user_id, disabled_at, customer_id);
