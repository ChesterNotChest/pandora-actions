-- ═══════════════════════════════════════════════════════════════
-- V16 任务表
--
-- 编号排在 dev 的 V2 职位权限、V4 目标、V5 目标主页、V6 日志、
-- V7 用户与报告、V12～V15 组织模块之后：合并 dev 后原先的任务迁移编号
-- 与 dev 的 V7 冲突，整组任务迁移顺延，内容不变。
--
-- 刻意不建的三列（各有规格依据，见 backend--task）：
--   · 来源   —— 由「创建者是谁」与「当前用户是谁」两个事实派生，
--               落成列会导致同一条任务对上级与下级只能取到同一个值
--   · 进度   —— 进度以状态表达，不换算百分比
--   · 优先级 —— 优先级概念与字段已废除
--
-- creator_id 只存共享用户标识（BIGINT），刻意不加外键：
-- 跨模块引用只存标识，加外键会把任务模块锁死在用户模块的表名上
-- （跨模块边界见 design D1）。
--
-- completed_time 只在「进行中 → 已关闭」时写入。审核驳回不写它 ——
-- 驳回不是完成，混淆两者会让完成率的分子把驳回算成完成。
--
-- ⚠️ 约定：已执行过的迁移脚本【永不修改】，结构变更一律以新增脚本表达。
--    见 openspec/specs/standard--backend-data-access/spec.md。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE task
(
    id             BIGINT       NOT NULL AUTO_INCREMENT,
    name           VARCHAR(200) NOT NULL COMMENT '任务名称',
    detail         TEXT         NULL COMMENT '任务详情',
    creator_id     BIGINT       NOT NULL COMMENT '创建者用户标识',
    start_time     DATETIME     NOT NULL COMMENT '开始时间',
    end_time       DATETIME     NOT NULL COMMENT '结束时间（截止时间）',
    completed_time DATETIME     NULL COMMENT '完成时间：仅由「进行中 → 已关闭」写入',
    status         VARCHAR(16)  NOT NULL COMMENT '待审核 / 已驳回 / 进行中 / 已关闭',
    created_time   DATETIME     NOT NULL COMMENT '创建时间：服务端时钟写入，此后不再改变',
    disabled       TINYINT(1)   NOT NULL DEFAULT 0 COMMENT '逻辑删除标记；本表不做物理删除',
    PRIMARY KEY (id),
    -- 集合读取按 (status, end_time) 过滤与排序；创建者是权限判定的判定字段。
    KEY idx_task_creator (creator_id),
    KEY idx_task_status_end_time (status, end_time),
    -- 完成率按「结束时间落在该自然月」归属，故 end_time 单列索引也要有。
    KEY idx_task_end_time (end_time),
    -- 取值约束作为第二道防线：服务层已按统一错误族拒绝越界取值，
    -- 这里再挡一次，避免绕过服务层的写入留下无法解释的状态。
    -- 注：MySQL 8.0.16 以下会解析并忽略 CHECK，不报错。
    CONSTRAINT ck_task_status
        CHECK (status IN ('PENDING_REVIEW', 'REJECTED', 'IN_PROGRESS', 'CLOSED'))
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '任务';
