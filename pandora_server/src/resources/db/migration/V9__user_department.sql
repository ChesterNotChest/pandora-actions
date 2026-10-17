-- ═══════════════════════════════════════════════════════════════
-- V9 用户-部门关系表（user_department）
--
-- 依据：`openspec/specs/backend--user-department/spec.md`、需求文档表 3-4。
-- 说明：
--   · 用户与部门为多对多；同一对 (user_id, dept_id) 不产生重复关系
--   · 解除归属置 DISABLED，不做物理删除
--   · 关联表以独立自增 id 作主键，业务唯一性由唯一键保证
--   · 表间以逻辑外键表达，不落物理外键约束
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS user_department (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    user_id    INT UNSIGNED NOT NULL COMMENT '逻辑外键→app_user.user_id',
    dept_id    INT UNSIGNED NOT NULL COMMENT '逻辑外键→department.dept_id',
    status     ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED' COMMENT '逻辑删除标志；解除归属置 DISABLED',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uk_user_department (user_id, dept_id),
    KEY idx_user_department_dept (dept_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '用户-部门关系表';
