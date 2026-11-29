-- V55 头像引用切换到 OSS 对象 Key。
--
-- 旧 avatar_path 及其测试数据直接退役，不复制、不重命名、不回填。
-- 新列可空：从未上传头像的用户为 NULL；新上传由服务端生成受控 Key。
-- 该变更与旧二进制不兼容，发布时必须使用匹配本 schema 的二进制。
ALTER TABLE app_user
    DROP COLUMN avatar_path,
    ADD COLUMN avatar_object_key VARCHAR(255) NULL AFTER mbti;
