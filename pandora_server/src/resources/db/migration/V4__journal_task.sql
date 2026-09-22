-- ═══════════════════════════════════════════════════════════════
-- V4 日志与任务的引用关联
--
-- 依据：openspec/specs/journal 的「可以关联任务」——
--   日志 SHALL 支持通过引用任务的方式把任务快速加入当天日志。
--   Scenario「引用任务」：用户在日志中引用一个已有任务 →
--   该任务被加入当天日志，且【仍与原任务保持关联】。
--
-- 【这张表补的是哪一段】
--   V2 起，日志与任务之间只有一条路：日志条挂在任务下。那是拆解的
--   【结果】—— 大模型从日志原文里读出来的东西。而「引用（@）」是用户的
--   【动作】：勾一项已有任务，把它拉进今天这条日志。两者不是一回事 ——
--   用户勾了、模型没为它产出日志条，那条路就走不通，任务会从日志里消失。
--   故引用必须独立落库，不能由日志条反推。
--
-- 【与 journal_entry 的分工】
--   journal_task   记「用户把哪些任务拉进了这条日志」（引用）
--   journal_entry  记「这条日志被拆成了哪些条、每条挂在哪个任务下」（拆解）
--   前者是后者的上下文之一，见 ai-insight 的「拆解时自动提供上下文」。
--
-- 【多对多】
--   一条日志可引用多项任务，一项任务可被多条日志引用。主键即两列的组合。
--
-- 【关联表也带逻辑删除标记】
--   理由同 V2 的 user_department：编辑时把一项勾掉就是「解除这条引用」，
--   而全系统只做逻辑删除是一条无例外的约束 —— 与其为关联表开一个例外，
--   不如让它保持一致：勾掉置 DISABLED，重新勾上置回 ACTIVE，记录仍在。
--
-- 【不设外键】
--   与 V2 的所有表一致：约束写在这里，不写 FOREIGN KEY。同库同进程，
--   引用完整性由服务端的一次事务保证。
--
-- ⚠️ 本脚本只增不改：V1/V2/V3 一行未动。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE journal_task (
    journal_id    BIGINT      NOT NULL,
    task_id       BIGINT      NOT NULL,
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (journal_id, task_id),
    KEY idx_journal_task_task (task_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
