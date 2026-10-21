-- V26 为 task_user 补齐两端物理外键。
--
-- 依据：backend--task-user 的「任务用户关系键与查询」要求写入时两端分别对应
-- 已存在的任务与用户；该规格「边界与依赖」明确物理主外键由后续实现落实。
-- V17 建表时只存标识，V25 仍未补约束；本脚本只追加结构，不改写历史迁移，
-- 不改变任务/用户的逻辑删除与业务写入行为。
--
-- 先核查孤立关系，再建约束：
--   · 任一端在对应主表中不存在时，迁移必须以明确错误失败；
--   · 存量行原样保留，禁止自动删除、置空或改写孤立数据；
--   · 不接受“先删孤儿再建外键”的清理方式。
--
-- 哨兵用会话级临时表 + CHECK：CHECK 失败时 MySQL 报出约束名
-- ck_task_user_orphan_task / ck_task_user_orphan_user，足以定位是哪一端；
-- 临时表随迁移连接结束消失，不会留下需要清理的对象。
--
-- 删除与更新行为为 RESTRICT（与默认 NO ACTION 等价）：任务或用户被物理
-- 引用时拒绝硬删，不自动级联删除关系。任务与用户实体仍按各自合同逻辑删除。
--
-- 索引沿用 V17：uk_task_user_pair(task_id, user_id) 的最左列可支撑 task_id
-- 外键，idx_task_user_user(user_id) 可支撑 user_id 外键。

CREATE TEMPORARY TABLE task_user_fk_precheck_task
(
    orphan_rows BIGINT NOT NULL,
    CONSTRAINT ck_task_user_orphan_task CHECK (orphan_rows = 0)
);

INSERT INTO task_user_fk_precheck_task (orphan_rows)
SELECT COUNT(*)
FROM task_user tu
         LEFT JOIN task t ON t.id = tu.task_id
WHERE t.id IS NULL;

DROP TEMPORARY TABLE task_user_fk_precheck_task;

CREATE TEMPORARY TABLE task_user_fk_precheck_user
(
    orphan_rows BIGINT NOT NULL,
    CONSTRAINT ck_task_user_orphan_user CHECK (orphan_rows = 0)
);

INSERT INTO task_user_fk_precheck_user (orphan_rows)
SELECT COUNT(*)
FROM task_user tu
         LEFT JOIN app_user u ON u.user_id = tu.user_id
WHERE u.user_id IS NULL;

DROP TEMPORARY TABLE task_user_fk_precheck_user;

ALTER TABLE task_user
    ADD CONSTRAINT fk_task_user_task
        FOREIGN KEY (task_id) REFERENCES task (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    ADD CONSTRAINT fk_task_user_user
        FOREIGN KEY (user_id) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT;
