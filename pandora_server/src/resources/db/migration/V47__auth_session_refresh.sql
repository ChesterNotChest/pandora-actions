-- V47 员工端长期刷新凭据
--
-- 依据：openspec/specs/backend--user/spec.md
--       「会话凭据有绝对有效期且退出后在服务端撤销」
--
-- 背景：员工端登录后不应因 APP 长时间关闭或访问凭据到期而被迫重新登录。
-- 访问凭据仍保持绝对到期；员工端另发一枚不随时间到期的刷新凭据，访问凭据
-- 到期后用它换取新的访问凭据。
--
-- 安全边界：
--   · 只保存刷新凭据的 SHA-256 摘要，原文只在登录/刷新响应中交付一次。
--   · 刷新凭据只在显式退出、改密、重置、停用等撤销时失效；撤销时同一摘要
--     下的全部访问记录一并撤销，避免只退出短期凭据而让长期会话继续刷新。
--   · 改造前的历史会话 refresh_digest 为空，不能刷新；过期后仍按未认证处理，
--     不会因本迁移被重新激活。
--
-- 已执行过的迁移脚本永不修改，结构变更一律以新增脚本表达。

ALTER TABLE auth_session
    ADD COLUMN refresh_digest VARCHAR(64) NULL
        COMMENT '长期刷新凭据 SHA-256 摘要；仅员工端新会话写入'
        AFTER token_digest,
    ADD KEY idx_auth_session_refresh (refresh_digest);
