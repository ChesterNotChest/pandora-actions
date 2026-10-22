-- V30 扩展 app_user 的基础信息字段：加身份证号、邮箱、生日，去掉年龄。
--
-- 依据：本轮需求把人员资料的可登记字段定为「姓名、身份证号、邮箱、生日、
-- 职位、电话、MBTI」，年龄不再是独立字段（需要时由生日推算）。
--
-- 三个新字段全部可空：存量用户没有这些信息，迁移不得要求回填，
-- 也不得用哨兵值占位（空串、'1900-01-01' 之类都会变成假数据）。
--
-- 年龄列直接删除：它从未承担判定职责，只有画像与展示读取，
-- 读取侧改为按生日推算（见 InsightService），存量年龄值不做迁移。
--
-- 身份证号暂不建唯一约束：本轮需求只要求可登记且仅管理员可改，
-- 未提出「一号一人」的写入约束；存量与并发场景下的冲突口径见 QUESTIONS.md。
ALTER TABLE app_user
    ADD COLUMN id_card VARCHAR(18) NULL AFTER real_name,
    ADD COLUMN email VARCHAR(128) NULL AFTER phone,
    ADD COLUMN birthday DATE NULL AFTER email;

ALTER TABLE app_user DROP COLUMN age;
