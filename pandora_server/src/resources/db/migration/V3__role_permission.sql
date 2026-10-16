-- ═══════════════════════════════════════════════════════════════
-- V3 职位-权限关系表（role_permission）与其初始化数据
--
-- ⚠️ 归属说明：本表属 `backend--role-permission` 模块。
--    组织三模块的「放行与否来自职位—权限实体配置」这条合同要求这张表存在，
--    故本变更先建表并写入权威矩阵。本脚本不实现权限配置的维护接口。
--    迁移编号归属与合并处理见 QUESTIONS.md。
--
-- 字段与取值依据：需求文档表 3-13；矩阵数据依据需求文档表 3-14（5 职位 × 7 资源 × 2 操作 = 70 条）。
-- 权限实体三段式：前缀准则(mng/hie/slf/crt/stp) : 中缀操作(view/edit) : 后缀资源(user/task/dept/team/jrnl/airp/goal)。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS role_permission (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    role_name         ENUM('管理员','创始人','部门老总','团队长','员工') NOT NULL COMMENT '职位名；与 app_user.position_name 逻辑关联',
    permission_entity VARCHAR(64) NOT NULL COMMENT '权限实体串，形如 hie:view:task',
    status            ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED' COMMENT '逻辑删除标志',
    created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uk_role_permission (role_name, permission_entity)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '职位-权限关系表';

-- 权威矩阵初始化数据。同一「职位 × 资源 × 操作」只对应一个准则，由唯一键保证。
INSERT INTO role_permission (role_name, permission_entity) VALUES
-- 管理员：完全放行（AI 报告的增改除外，报告只能由系统生成）
('管理员', 'mng:view:task'), ('管理员', 'mng:edit:task'),
('管理员', 'mng:view:jrnl'), ('管理员', 'mng:edit:jrnl'),
('管理员', 'mng:view:user'), ('管理员', 'mng:edit:user'),
('管理员', 'mng:view:dept'), ('管理员', 'mng:edit:dept'),
('管理员', 'mng:view:team'), ('管理员', 'mng:edit:team'),
('管理员', 'mng:view:airp'), ('管理员', 'stp:edit:airp'),
('管理员', 'mng:view:goal'), ('管理员', 'mng:edit:goal'),
-- 创始人：任务增改完全放行，日志增改限自己，用户增改限自己
('创始人', 'hie:view:task'), ('创始人', 'mng:edit:task'),
('创始人', 'hie:view:jrnl'), ('创始人', 'slf:edit:jrnl'),
('创始人', 'mng:view:user'), ('创始人', 'slf:edit:user'),
('创始人', 'mng:view:dept'), ('创始人', 'mng:edit:dept'),
('创始人', 'mng:view:team'), ('创始人', 'mng:edit:team'),
('创始人', 'hie:view:airp'), ('创始人', 'stp:edit:airp'),
('创始人', 'mng:view:goal'), ('创始人', 'mng:edit:goal'),
-- 部门老总：部门增改按负责人判定；团队组织操作同时受本人负责部门范围约束
('部门老总', 'hie:view:task'), ('部门老总', 'hie:edit:task'),
('部门老总', 'hie:view:jrnl'), ('部门老总', 'slf:edit:jrnl'),
('部门老总', 'mng:view:user'), ('部门老总', 'slf:edit:user'),
('部门老总', 'mng:view:dept'), ('部门老总', 'crt:edit:dept'),
('部门老总', 'mng:view:team'), ('部门老总', 'mng:edit:team'),
('部门老总', 'slf:view:airp'), ('部门老总', 'stp:edit:airp'),
('部门老总', 'mng:view:goal'), ('部门老总', 'stp:edit:goal'),
-- 团队长：团队增改按负责人判定，且不含创建团队与任命负责人
('团队长', 'hie:view:task'), ('团队长', 'crt:edit:task'),
('团队长', 'hie:view:jrnl'), ('团队长', 'slf:edit:jrnl'),
('团队长', 'mng:view:user'), ('团队长', 'slf:edit:user'),
('团队长', 'mng:view:dept'), ('团队长', 'stp:edit:dept'),
('团队长', 'mng:view:team'), ('团队长', 'crt:edit:team'),
('团队长', 'slf:view:airp'), ('团队长', 'stp:edit:airp'),
('团队长', 'mng:view:goal'), ('团队长', 'stp:edit:goal'),
-- 员工：仅任务与日志的创建者/自己口径，组织关系一律拦截
('员工', 'hie:view:task'), ('员工', 'crt:edit:task'),
('员工', 'hie:view:jrnl'), ('员工', 'slf:edit:jrnl'),
('员工', 'mng:view:user'), ('员工', 'slf:edit:user'),
('员工', 'mng:view:dept'), ('员工', 'stp:edit:dept'),
('员工', 'mng:view:team'), ('员工', 'stp:edit:team'),
('员工', 'slf:view:airp'), ('员工', 'stp:edit:airp'),
('员工', 'mng:view:goal'), ('员工', 'stp:edit:goal');
