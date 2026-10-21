-- 持久化每个用户、每个业务日期最近一次 AI 报告生成尝试。
-- 尝试与成功报告分表：失败时保留旧报告内容，同时能在重启和多实例间读取最近失败。
CREATE TABLE ai_report_attempt
(
    attempt_id     BIGINT       NOT NULL AUTO_INCREMENT,
    holder_id      BIGINT       NOT NULL COMMENT '被分析用户标识',
    report_date    DATE         NOT NULL COMMENT '报告业务日期',
    attempt_token  CHAR(36)     NOT NULL COMMENT '本次尝试令牌；防止较早尝试晚到覆盖较新状态',
    outcome        VARCHAR(16)  NOT NULL COMMENT 'IN_PROGRESS / SUCCEEDED / FAILED / NO_CONTENT',
    failure_reason VARCHAR(500) NULL COMMENT '失败原因摘要；不保存模型原始输出或异常堆栈',
    attempted_at   DATETIME(6)  NOT NULL COMMENT '本次尝试开始时刻',
    completed_at   DATETIME(6)  NULL COMMENT '本次尝试完成时刻',
    disabled       TINYINT(1)   NOT NULL DEFAULT 0 COMMENT '逻辑删除标记',
    PRIMARY KEY (attempt_id),
    UNIQUE KEY uk_ai_report_attempt_holder_date (holder_id, report_date),
    KEY idx_ai_report_attempt_holder (holder_id),
    CONSTRAINT ck_ai_report_attempt_outcome
        CHECK (outcome IN ('IN_PROGRESS', 'SUCCEEDED', 'FAILED', 'NO_CONTENT'))
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci COMMENT = 'AI 报告最近生成尝试';
