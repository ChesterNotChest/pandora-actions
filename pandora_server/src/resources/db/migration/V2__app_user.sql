-- ═══════════════════════════════════════════════════════════════
-- V2 用户表（app_user）
--
-- ⚠️ 归属说明：本表属 `backend--user` 模块。
--    组织三模块（部门、团队、用户—部门关系）的合同要求「负责人引用有效用户」
--    与「按职位判定权限」，没有用户表这些要求无法成立，故本变更先建表。
--    本脚本只建表，不实现用户模块的写入、登录与资料接口。
--    迁移编号归属与合并处理见 QUESTIONS.md。
--
-- 字段与取值依据：需求文档表 3-2；user 为 MySQL 保留字，故表名为 app_user。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS app_user (
    user_id       INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    username      VARCHAR(64)  NOT NULL COMMENT '登录名',
    password_hash VARCHAR(100) NOT NULL COMMENT '口令散列值（BCrypt），禁止明文',
    real_name     VARCHAR(64)  NOT NULL COMMENT '姓名',
    age           TINYINT UNSIGNED NULL COMMENT '年龄',
    position_name ENUM('管理员','创始人','部门老总','团队长','员工') NOT NULL COMMENT '职位名',
    phone         VARCHAR(32)  NULL COMMENT '电话号码；文本存储，保留区号与前导零',
    mbti          VARCHAR(4)   NULL COMMENT 'MBTI 类型',
    status        ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED' COMMENT '逻辑删除标志；离职置 DISABLED',
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id),
    UNIQUE KEY uk_user_username (username)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '用户表';
