-- ═══════════════════════════════════════════════════════════════
-- V22 登录名按原字符区分大小写
--
-- 依据：openspec/specs/backend--user/spec.md
--       「登录名按原字符区分大小写」
--
-- 只调整 app_user.username 一列的比较/唯一规则：
--   · utf8mb4_bin 区分大小写，Admin 与 admin 是两个账号；
--   · 不改表默认、库默认或其它列，内容搜索仍由 LOWER() 保持不区分大小写；
--   · 不自动改写既有登录名，保留落库时的原字符与大小写。
--
-- 已执行过的迁移脚本永不修改，故新增 V22，而不是改 V7。
-- V20/V21 由其它变更占用，本迁移从 V22 起。
-- ═══════════════════════════════════════════════════════════════

ALTER TABLE app_user
    MODIFY username VARCHAR(64)
        CHARACTER SET utf8mb4
        COLLATE utf8mb4_bin
        NOT NULL
        COMMENT '登录名；账号由管理员建立，无自助注册';
