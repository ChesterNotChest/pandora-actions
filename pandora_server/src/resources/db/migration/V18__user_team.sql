-- ═══════════════════════════════════════════════════════════════
-- V18 用户—团队关系表
--
-- 编号随任务模块整组顺延，排在 dev 的既有迁移之后；内容不变。
--
-- 一行 = 一条「用户 — 团队」成员归属；逻辑唯一键为 (user_id, team_id)。
--
-- 刻意不建的列与 V17 相同：
--   · 创建时间 —— 本表不按创建时间排序或追溯起点
--   · 外键     —— 跨模块引用只存标识
--
-- 列类型与两端模块一致：user_id 取共享用户标识 BIGINT；
-- team_id 取团队表的 INT UNSIGNED。两端都不复制姓名、团队名或负责人。
--
-- 团队所属部门与负责人不由本表表达：前者取自团队实体的显式关联，
-- 后者取自团队记录的负责人字段。成员关系不替代负责人字段（backend--team）。
--
-- 移除成员关系一律置 disabled=1，重新加入时复活同一行；
-- 用户或团队实体本身不因移除成员关系而被删除。
--
-- ⚠️ 约定：已执行过的迁移脚本【永不修改】，结构变更一律以新增脚本表达。
--    见 openspec/specs/standard--backend-data-access/spec.md。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE user_team
(
    id       BIGINT       NOT NULL AUTO_INCREMENT,
    user_id  BIGINT       NOT NULL COMMENT '共享用户标识',
    team_id  INT UNSIGNED NOT NULL COMMENT '团队标识',
    disabled TINYINT(1)   NOT NULL DEFAULT 0 COMMENT '逻辑删除标记；本表不做物理删除',
    PRIMARY KEY (id),
    -- 逻辑唯一键：同一用户与同一团队只有一条成员关系。
    UNIQUE KEY uk_user_team_pair (user_id, team_id),
    -- 按团队读取成员，以及按用户读取所属团队。
    KEY idx_user_team_team (team_id)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '用户—团队关系';
