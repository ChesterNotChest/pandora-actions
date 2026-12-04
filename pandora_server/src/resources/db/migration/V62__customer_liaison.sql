-- V62 客户对接记录（add-customer-liaison-records / design D-A1）。
--
-- 持久化事实：技术主键、客户、书写人、业务对接时刻与完整正文。
-- 不保存作者姓名快照、附件、历史、通知或创建/更新/删除时间；客户或作者
-- 即使停用，记录仍保留，故外键使用 RESTRICT，不做级联删除。
--
-- liaison_at 与 customer.id 当前分别为 DATETIME(3)/BIGINT；author_user_id 与
-- app_user.user_id 同为 BIGINT。未来 UUID 计划落地时由该计划统一迁移，本变更
-- 不提前改类型、不绑定其版本号。

CREATE TABLE liaison
(
    id             BIGINT      NOT NULL AUTO_INCREMENT,
    customer_id    BIGINT      NOT NULL COMMENT '客户标识',
    author_user_id BIGINT      NOT NULL COMMENT '书写人用户标识',
    liaison_at     DATETIME(3) NOT NULL COMMENT 'UTC 业务对接时刻',
    content        TEXT        NOT NULL COMMENT '完整正文；trim 后 1–4000 个 Unicode 码点',
    PRIMARY KEY (id),
    -- 稳定分页：同一客户按 liaison_at DESC, id DESC。
    KEY idx_liaison_customer_time (customer_id, liaison_at, id),
    -- 作者外键支撑索引；姓名在读取时投影，不在本表快照。
    KEY idx_liaison_author (author_user_id),
    CONSTRAINT fk_liaison_customer
        FOREIGN KEY (customer_id) REFERENCES customer (id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_liaison_author
        FOREIGN KEY (author_user_id) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_liaison_content CHECK (CHAR_LENGTH(content) BETWEEN 1 AND 4000)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = '客户对接记录';
