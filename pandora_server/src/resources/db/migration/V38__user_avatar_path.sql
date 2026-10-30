-- V38 用户头像：只保存服务端生成的 storage 相对路径。
--
-- 存量用户没有头像，列必须可空；不能用空串、默认图片 URL 或外部素材占位。
-- 路径形如 avatars/{userId}/{uuid}.png，由服务端生成；客户端上传请求不接收路径。
ALTER TABLE app_user
    ADD COLUMN avatar_path VARCHAR(255) NULL AFTER mbti;
