-- V65 客户会员字段并入客户表，独立会员目录/关系前向退役
-- （simplify-customer-membership-model / design D1）。
--
-- BREAKING：旧 membership / customer_membership 数据按用户确认直接丢弃，
-- 不迁移、不备份、不保留兼容读取；历史审计记录不删除。
-- customer 只新增四个字段；customer_user 只新增两个默认 false 的统计查看开关，
-- 既有四项授权和关系不重建。

ALTER TABLE customer
    ADD COLUMN membership_expires_on DATE NULL
        COMMENT '会员到期日；日历日，空表示非会员' AFTER notes,
    ADD COLUMN benefits_returned_amount DECIMAL(18,2) NULL
        COMMENT '权益已返金额；非负，最多 16 位整数和 2 位小数' AFTER membership_expires_on,
    ADD COLUMN activity_participation_count INT NOT NULL DEFAULT 0
        COMMENT '活动参与次数；非负整数' AFTER benefits_returned_amount,
    ADD COLUMN no_win_count INT NOT NULL DEFAULT 0
        COMMENT '未中奖次数；非负整数' AFTER activity_participation_count,
    ADD CONSTRAINT ck_customer_benefits_returned_amount
        CHECK (benefits_returned_amount IS NULL OR benefits_returned_amount >= 0),
    ADD CONSTRAINT ck_customer_activity_participation_count
        CHECK (activity_participation_count >= 0),
    ADD CONSTRAINT ck_customer_no_win_count
        CHECK (no_win_count >= 0);

ALTER TABLE customer_user
    ADD COLUMN can_view_activity_participation_count BOOLEAN NOT NULL DEFAULT FALSE
        COMMENT '查看活动参与次数' AFTER can_view_membership,
    ADD COLUMN can_view_no_win_count BOOLEAN NOT NULL DEFAULT FALSE
        COMMENT '查看未中奖次数' AFTER can_view_activity_participation_count;

-- 先删除引用 membership 的关系表，再删除会员定义表。
DROP TABLE customer_membership;
DROP TABLE membership;

DELETE FROM role_permission
WHERE resource_name = 'memb';
