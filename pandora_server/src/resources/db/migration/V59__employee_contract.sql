-- ═══════════════════════════════════════════════════════════════
-- V59 劳动合同（add-employee-contract-a-backend / design D1）
--
-- 只追加 employee_contract 与 ectr 权限矩阵；不改既有表、不回填旧用户。
-- 合同事实日期用 DATE，停用时刻用 DATETIME(3)（UTC 毫秒）；不落派生状态。
-- 附件 Key 非空且唯一；停用只写一次 disabled_at，记录不物理删除。
-- 权限矩阵：仅 ADMIN 为 mng；FOUNDER/DEPARTMENT_HEAD/TEAM_LEAD/EMPLOYEE 均 stp。
-- 既有 cust / memb 行一条不碰。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE employee_contract
(
    contract_id           BIGINT       NOT NULL AUTO_INCREMENT,
    user_id               BIGINT       NOT NULL COMMENT '员工标识',
    attachment_object_key VARCHAR(255) NOT NULL COMMENT '本环境私有 OSS 对象 Key，非空唯一',
    contract_no           VARCHAR(64)  NOT NULL COMMENT '合同编号，最多 64 码点，不假设跨员工唯一',
    term_type             VARCHAR(16)  NOT NULL COMMENT 'FIXED / INDEFINITE',
    signed_on             DATE         NOT NULL COMMENT '签订日期，不作生效门槛',
    starts_on             DATE         NOT NULL COMMENT '开始日期',
    ends_on               DATE         NULL COMMENT '结束日期；无固定期限为空',
    disabled_at           DATETIME(3)  NULL COMMENT '首次停用时刻；NULL 表示未停用，不可逆',
    created_at            DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    updated_at            DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                          ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻',
    PRIMARY KEY (contract_id),
    UNIQUE KEY uk_employee_contract_object_key (attachment_object_key),
    KEY idx_employee_contract_user_period (user_id, disabled_at, starts_on, ends_on, contract_id),
    CONSTRAINT fk_employee_contract_user
        FOREIGN KEY (user_id) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_employee_contract_term CHECK (
        (term_type = 'FIXED' AND ends_on IS NOT NULL AND ends_on >= starts_on)
        OR (term_type = 'INDEFINITE' AND ends_on IS NULL)
    )
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '员工劳动合同';

INSERT INTO role_permission
    (role_name, permission_entity_name, operation_name, resource_name, disabled)
VALUES
    ('ADMIN', 'mng:view:ectr', 'view', 'ectr', FALSE),
    ('ADMIN', 'mng:edit:ectr', 'edit', 'ectr', FALSE),
    ('FOUNDER', 'stp:view:ectr', 'view', 'ectr', FALSE),
    ('FOUNDER', 'stp:edit:ectr', 'edit', 'ectr', FALSE),
    ('DEPARTMENT_HEAD', 'stp:view:ectr', 'view', 'ectr', FALSE),
    ('DEPARTMENT_HEAD', 'stp:edit:ectr', 'edit', 'ectr', FALSE),
    ('TEAM_LEAD', 'stp:view:ectr', 'view', 'ectr', FALSE),
    ('TEAM_LEAD', 'stp:edit:ectr', 'edit', 'ectr', FALSE),
    ('EMPLOYEE', 'stp:view:ectr', 'view', 'ectr', FALSE),
    ('EMPLOYEE', 'stp:edit:ectr', 'edit', 'ectr', FALSE);
