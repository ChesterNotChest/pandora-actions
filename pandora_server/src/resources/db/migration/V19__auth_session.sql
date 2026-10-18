-- ═══════════════════════════════════════════════════════════════
-- V19 认证会话表
--
-- 依据：openspec/specs/backend--user/spec.md
--       「会话凭据有绝对有效期且退出后在服务端撤销」
--
-- 只存令牌摘要，不存令牌原文：数据库被读走也不能直接拿来访问接口。
-- 退出把 revoked 置 1 而不删除记录，重复退出不会把凭据退活；绝对到期
-- 时刻在签发时固定，之后不延长。channel 记录签发通道，管理端通道在每次
-- 请求时按用户当前职位复核准入。
--
-- 不建物理外键：沿用跨模块引用只存标识的约定；user_id 在应用层校验。
-- 已执行过的迁移脚本永不修改，结构变更一律以新增脚本表达。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE auth_session
(
    token_digest VARCHAR(64) NOT NULL COMMENT '令牌 SHA-256 摘要',
    user_id      BIGINT      NOT NULL COMMENT 'app_user.user_id',
    channel      VARCHAR(16) NOT NULL COMMENT 'FIELD / ADMIN',
    issued_at    DATETIME    NOT NULL COMMENT '签发时刻',
    expires_at   DATETIME    NOT NULL COMMENT '绝对到期时刻',
    revoked      BOOLEAN     NOT NULL DEFAULT FALSE COMMENT '单向撤销标记',
    PRIMARY KEY (token_digest),
    KEY idx_auth_session_user (user_id),
    KEY idx_auth_session_expiry (expires_at)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '认证会话';
