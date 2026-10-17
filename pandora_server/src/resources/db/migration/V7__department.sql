-- ═══════════════════════════════════════════════════════════════
-- V7 部门表（department）
--
-- 依据：`openspec/specs/backend--department/spec.md`、需求文档表 3-3。
-- 说明：
--   · 部门不自嵌套，组织层级由人员树形承担（见 backend--user）
--   · leader_id 可为空（创建部门时可暂不任命负责人）
--   · 不设创建者字段：部门老总的 crt:edit:dept 按负责人 id 判定
--   · 表间以逻辑外键表达，不落物理外键约束
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS department (
    dept_id    INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    dept_name  VARCHAR(64)  NOT NULL COMMENT '部门名',
    leader_id  INT UNSIGNED NULL COMMENT '逻辑外键→app_user.user_id；部门负责人',
    status     ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED' COMMENT '逻辑删除标志',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (dept_id),
    KEY idx_department_leader (leader_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '部门表';
