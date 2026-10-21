-- ═══════════════════════════════════════════════════════════════
-- V17 任务—用户关系表
--
-- 编号随任务模块整组顺延，排在 dev 的既有迁移之后；内容不变。
--
-- 一行 = 一条「任务 — 关联人」关系；逻辑唯一键为 (task_id, user_id)。
--
-- 两列刻意不建：
--   · 创建时间 —— 本表不按创建时间排序或追溯起点，
--                 见 standard--backend-data-model-common
--   · 外键     —— 跨模块引用只存标识（沿用 V16__task.sql 的先例）；
--                 user_id 与共享用户事实同为 BIGINT
--
-- display_order 是「个人十大任务」的展示顺序：
--   · 1..10 表示入选及顺序，NULL 表示未入选
--   · 同一用户的非空顺序唯一 —— (user_id, display_order) 唯一索引；
--     InnoDB 把多个 NULL 视为互不相同，故「未入选」可以有任意多条
--   · 它不是任务优先级，也不是任务的字段；只存在这条关系行上
--
-- 移除关系一律置 disabled=1，重新关联时复活同一行：
--   「同一对标识只有一条关系」因此在物理上也成立。
--
-- ⚠️ 约定：已执行过的迁移脚本【永不修改】，结构变更一律以新增脚本表达。
--    见 openspec/specs/standard--backend-data-access/spec.md。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE task_user
(
    id            BIGINT     NOT NULL AUTO_INCREMENT,
    task_id       BIGINT     NOT NULL COMMENT '任务标识',
    user_id       BIGINT     NOT NULL COMMENT '关联人用户标识',
    display_order INT        NULL COMMENT '个人十大任务展示顺序 1..10；NULL 表示未入选',
    disabled      TINYINT(1) NOT NULL DEFAULT 0 COMMENT '逻辑删除标记；本表不做物理删除',
    PRIMARY KEY (id),
    -- 逻辑唯一键：同一任务与同一用户只有一条关系。
    UNIQUE KEY uk_task_user_pair (task_id, user_id),
    -- 同一用户的非空展示顺序不得重复；NULL 不受此约束。
    UNIQUE KEY uk_task_user_display_order (user_id, display_order),
    -- 按任务的关联人读取，以及按用户的双向查询。
    KEY idx_task_user_user (user_id),
    -- 取值约束作为第二道防线：服务层已按统一错误族拒绝越界取值，
    -- 这里再挡一次，避免绕过服务层的写入留下无法解释的顺序值。
    -- 注：MySQL 8.0.16 以下会解析并忽略 CHECK，不报错。
    CONSTRAINT ck_task_user_display_order
        CHECK (display_order IS NULL OR (display_order BETWEEN 1 AND 10))
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '任务—用户关系';
