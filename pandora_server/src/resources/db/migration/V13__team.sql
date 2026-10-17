-- ═══════════════════════════════════════════════════════════════
-- V8 团队表（team）
--
-- 依据：`openspec/specs/backend--team/spec.md`、需求文档表 3-5。
-- 说明：
--   · 团队归属由本表的显式部门关联表达，不设部门字段以外的推导入口
--   · dept_id 非空：团队归属一个部门；创建后不得改属（服务层拒绝）
--   · 不设创建者字段：团队修改的 crt 判据取负责人 id
--   · 表间以逻辑外键表达，不落物理外键约束
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS team (
    team_id    INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    team_name  VARCHAR(64)  NOT NULL COMMENT '团队名',
    dept_id    INT UNSIGNED NOT NULL COMMENT '逻辑外键→department.dept_id；团队所属部门',
    leader_id  INT UNSIGNED NULL COMMENT '逻辑外键→app_user.user_id；团队负责人',
    status     ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED' COMMENT '逻辑删除标志',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (team_id),
    KEY idx_team_dept (dept_id),
    KEY idx_team_leader (leader_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '团队表';
