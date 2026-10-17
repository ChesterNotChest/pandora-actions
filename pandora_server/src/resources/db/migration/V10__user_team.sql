-- ═══════════════════════════════════════════════════════════════
-- V10 用户-团队关系表（user_team）
--
-- ⚠️ 归属说明：本表属 `backend--user-team` 模块。
--    `backend--user-department` 的「移除部门关系不得破坏团队归属一致性」
--    需要成员一侧的事实，故本变更先建表并只提供只读查询能力。
--    本脚本不实现团队成员关系的维护接口。
--    迁移编号归属与合并处理见 QUESTIONS.md。
--
-- 依据：`openspec/specs/backend--user-team/spec.md`、需求文档表 3-6。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS user_team (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    user_id    INT UNSIGNED NOT NULL COMMENT '逻辑外键→app_user.user_id',
    team_id    INT UNSIGNED NOT NULL COMMENT '逻辑外键→team.team_id',
    status     ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED' COMMENT '逻辑删除标志；退出团队置 DISABLED',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uk_user_team (user_id, team_id),
    KEY idx_user_team_team (team_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '用户-团队关系表';
