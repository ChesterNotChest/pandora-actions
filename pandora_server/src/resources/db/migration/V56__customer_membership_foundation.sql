-- ═══════════════════════════════════════════════════════════════
-- V56 客户与会员数据基础（add-customer-a-backend / design D1）
--
-- 前置：dev 已占用 V53/V54 交接迁移；V55 分配给 PR #104 的头像对象键迁移。
-- 客户迁移统一使用 V56–V58，避免两个并行 PR 占用相同版本。
-- 本脚本只追加五张新表、真实外键（RESTRICT）与 cust/memb 权限矩阵，
-- 不改既有表、不回填、不清理历史。
--
-- 关系失效只写 disabled_at，不物理删除；客户与会员定义本身也没有删除能力。
-- 绝对时刻统一 DATETIME(3)（UTC 毫秒）；合同日期使用 DATE，保留日期语义。
--
-- 权限资源只追加 cust / memb。既有 75 格保持不变；将来的 ectr 增量应继续
-- 追加，任何补丁都不得用整表覆盖的方式抹掉其它资源。
-- ═══════════════════════════════════════════════════════════════

CREATE TABLE customer
(
    id            BIGINT       NOT NULL AUTO_INCREMENT,
    name          VARCHAR(128) NOT NULL COMMENT '客户名称；trim 后必填，最多 128 码点',
    customer_type VARCHAR(16)  NOT NULL COMMENT 'ENTERPRISE / ORDINARY',
    contact_name  VARCHAR(64)  NULL COMMENT '联系人，可选',
    contact_phone VARCHAR(32)  NULL COMMENT '客户电话，可选；不套用员工手机号限制',
    address       VARCHAR(512) NULL COMMENT '地址，可选',
    notes         TEXT         NULL COMMENT '备注，可选',
    created_at    DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    updated_at    DATETIME(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                  ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻',
    PRIMARY KEY (id),
    CONSTRAINT ck_customer_type CHECK (customer_type IN ('ENTERPRISE', 'ORDINARY'))
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '客户';

CREATE TABLE membership
(
    id                BIGINT      NOT NULL AUTO_INCREMENT,
    name              VARCHAR(64) NOT NULL COMMENT '会员名称；trim 后必填',
    benefits_content  TEXT        NOT NULL COMMENT '权益内容；最多 4000 码点',
    created_at        DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    updated_at        DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                      ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻',
    PRIMARY KEY (id)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '会员定义';

CREATE TABLE customer_membership
(
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    customer_id   BIGINT      NOT NULL COMMENT '客户标识',
    membership_id BIGINT      NOT NULL COMMENT '会员定义标识',
    contract_no   VARCHAR(64) NOT NULL COMMENT '合同编号；最多 64 码点',
    signed_on     DATE        NOT NULL COMMENT '签订日期',
    starts_on     DATE        NOT NULL COMMENT '资格开始日期',
    ends_on       DATE        NOT NULL COMMENT '资格结束日期',
    created_at    DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    updated_at    DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                  ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻',
    PRIMARY KEY (id),
    -- 历史稳定分页：同一客户按 startsOn DESC, id DESC 翻页。
    KEY idx_customer_membership_customer_period (customer_id, starts_on, id),
    CONSTRAINT fk_customer_membership_customer
        FOREIGN KEY (customer_id) REFERENCES customer (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_customer_membership_membership
        FOREIGN KEY (membership_id) REFERENCES membership (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_customer_membership_period CHECK (starts_on <= ends_on)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '客户会员签约记录';

CREATE TABLE customer_user
(
    id                          BIGINT      NOT NULL AUTO_INCREMENT,
    customer_id                 BIGINT      NOT NULL COMMENT '客户标识',
    user_id                     BIGINT      NOT NULL COMMENT '被授权用户标识',
    can_view_contact            BOOLEAN     NOT NULL DEFAULT FALSE COMMENT '查看联系人/电话',
    can_view_address            BOOLEAN     NOT NULL DEFAULT FALSE COMMENT '查看地址',
    can_view_notes              BOOLEAN     NOT NULL DEFAULT FALSE COMMENT '查看备注',
    can_view_membership          BOOLEAN     NOT NULL DEFAULT FALSE COMMENT '查看会员权益/资格日期',
    can_view_contract            BOOLEAN     NOT NULL DEFAULT FALSE COMMENT '查看合同编号/签订日期',
    granted_by                   BIGINT      NOT NULL COMMENT '最近授权人',
    created_at                   DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    updated_at                   DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                                 ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻',
    disabled_at                  DATETIME(3) NULL COMMENT '显式撤销时刻；NULL 表示当前有效',
    PRIMARY KEY (id),
    UNIQUE KEY uk_customer_user_pair (customer_id, user_id),
    -- 本人有效客户集合：user_id + disabled_at 过滤，customer_id 免回表。
    KEY idx_customer_user_user_status (user_id, disabled_at, customer_id),
    CONSTRAINT fk_customer_user_customer
        FOREIGN KEY (customer_id) REFERENCES customer (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_customer_user_user
        FOREIGN KEY (user_id) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_customer_user_granted_by
        FOREIGN KEY (granted_by) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '客户—用户显式授权';

CREATE TABLE customer_task
(
    id          BIGINT      NOT NULL AUTO_INCREMENT,
    customer_id BIGINT      NOT NULL COMMENT '客户标识',
    task_id     BIGINT      NOT NULL COMMENT '任务标识',
    bound_by    BIGINT      NOT NULL COMMENT '最近绑定人',
    bound_at    DATETIME(3) NOT NULL COMMENT 'UTC 最近绑定时刻',
    disabled_at DATETIME(3) NULL COMMENT '显式解绑时刻；NULL 表示当前有效',
    PRIMARY KEY (id),
    UNIQUE KEY uk_customer_task_pair (customer_id, task_id),
    -- 任务内客户集合：task_id + disabled_at 过滤，customer_id 免回表。
    KEY idx_customer_task_task_status (task_id, disabled_at, customer_id),
    CONSTRAINT fk_customer_task_customer
        FOREIGN KEY (customer_id) REFERENCES customer (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_customer_task_task
        FOREIGN KEY (task_id) REFERENCES task (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_customer_task_bound_by
        FOREIGN KEY (bound_by) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '任务—客户关系';

-- 客户与会员矩阵增量：创始人完全放行；其余职位客户只认本人有效客户关系
-- （slf），会员定义目录禁止（stp）。既有矩阵行一条不碰。
INSERT INTO role_permission
    (role_name, permission_entity_name, operation_name, resource_name, disabled)
VALUES
    ('FOUNDER', 'mng:view:cust', 'view', 'cust', FALSE),
    ('FOUNDER', 'mng:edit:cust', 'edit', 'cust', FALSE),
    ('ADMIN', 'slf:view:cust', 'view', 'cust', FALSE),
    ('DEPARTMENT_HEAD', 'slf:view:cust', 'view', 'cust', FALSE),
    ('TEAM_LEAD', 'slf:view:cust', 'view', 'cust', FALSE),
    ('EMPLOYEE', 'slf:view:cust', 'view', 'cust', FALSE),
    ('FOUNDER', 'mng:view:memb', 'view', 'memb', FALSE),
    ('FOUNDER', 'mng:edit:memb', 'edit', 'memb', FALSE);
