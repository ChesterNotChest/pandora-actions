-- V61 客户当前会员关系（refactor-customer-current-benefits / design D1/D7）。
--
-- BREAKING：旧 customer_membership 是合同/资格历史，按用户确认的“假数据可弃、
-- 只前向迁移”直接丢弃并重建为四列当前关系；不建备份、映射或兼容读取。
-- 同时删除 customer_user.can_view_contract，清退旧合同审计目标/动作与非法手机号。
-- 不修改 V1–V60，也不触碰 employee_contract 劳动合同。

-- 1. 清退旧合同审计假数据；随后重建目标类型 CHECK，不再接受 CUSTOMER_MEMBERSHIP。
DELETE FROM business_audit_log
WHERE target_type = 'CUSTOMER_MEMBERSHIP'
   OR action_code IN ('CUSTOMER_MEMBERSHIP_CREATE', 'CUSTOMER_MEMBERSHIP_UPDATE');

ALTER TABLE business_audit_log
    DROP CHECK ck_business_audit_target_type,
    ADD CONSTRAINT ck_business_audit_target_type CHECK (target_type IN
        ('USER','DEPARTMENT','TEAM','GOAL','GOAL_HOME','TASK','JOURNAL','TAG',
         'COMMENT','CUSTOMER','MEMBERSHIP','CUSTOMER_USER','EMPLOYEE_CONTRACT'));

-- 2. 丢弃旧合同/资格关系，重建严格四列的当前多对多关系。
DROP TABLE customer_membership;

CREATE TABLE customer_membership
(
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    customer_id   BIGINT      NOT NULL COMMENT '客户标识',
    membership_id BIGINT      NOT NULL COMMENT '会员定义标识',
    updated_at    DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                  ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近加入/变更时刻',
    PRIMARY KEY (id),
    UNIQUE KEY uk_customer_membership_pair (customer_id, membership_id),
    KEY idx_customer_membership_customer_updated (customer_id, updated_at, id),
    CONSTRAINT fk_customer_membership_customer
        FOREIGN KEY (customer_id) REFERENCES customer (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_customer_membership_membership
        FOREIGN KEY (membership_id) REFERENCES membership (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '客户当前会员关系';

-- 3. 授权从五项降为四项；disabled_at 与原撤销/重授语义保留。
ALTER TABLE customer_user
    DROP COLUMN can_view_contract;

-- 4. 按人员手机号规则归一化客户电话；旧格式假数据直接清空，不做兼容读取。
UPDATE customer
SET contact_phone = CASE
        WHEN TRIM(contact_phone) REGEXP '^1[3-9][0-9]{9}$' THEN TRIM(contact_phone)
        ELSE NULL
    END
WHERE contact_phone IS NOT NULL;
