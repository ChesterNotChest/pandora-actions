-- V25 统一时刻为 UTC 毫秒精度。
--
-- 背景（真实读写探针，见 .cache/task-decisions/backend-time/probe-before.md）：
--   · task、auth_session、app_user、department、team 的旧值由 Java LocalDateTime
--     写入，实际存的是东八区本地墙钟，需要减 8 小时后再收窄到毫秒。
--   · goal.edited_at 由 Instant 写入，Hibernate 以 UTC 绑定；ai_report 与
--     ai_report_attempt 的生产写入路径使用数据库 now()，在 UTC 会话下已是 UTC。
--     这些列只改精度，绝不再次减 8 小时。
--   · user_department 的旧值同样视为历史东八区本地墙钟；当前没有生产数据，
--     不做混合历史兼容，统一减 8 小时并改精度，保证新表内不再出现两种时间语义。
--   · journal.business_date、ai_report.report_date、ai_report_attempt.report_date
--     是 DATE，保留日期语义，不做时刻偏移。
--
-- 已发布迁移不改写；本脚本只追加。MySQL 8.4 下执行，重复启动由 Flyway 版本控制，
-- 不会重复偏移。

-- ── 旧东八区本地墙钟列：先减 8 小时，再收窄到 DATETIME(3) ─────────────
UPDATE task
SET start_time     = DATE_SUB(start_time, INTERVAL 8 HOUR),
    end_time       = DATE_SUB(end_time, INTERVAL 8 HOUR),
    completed_time = DATE_SUB(completed_time, INTERVAL 8 HOUR),
    created_time   = DATE_SUB(created_time, INTERVAL 8 HOUR);

ALTER TABLE task
    MODIFY COLUMN start_time     DATETIME(3) NOT NULL COMMENT 'UTC 开始时刻',
    MODIFY COLUMN end_time       DATETIME(3) NOT NULL COMMENT 'UTC 结束时刻（截止时间）',
    MODIFY COLUMN completed_time DATETIME(3) NULL COMMENT 'UTC 完成时刻：仅由「进行中 → 已关闭」写入',
    MODIFY COLUMN created_time   DATETIME(3) NOT NULL COMMENT 'UTC 创建时刻：服务端时钟写入，此后不再改变';

UPDATE auth_session
SET issued_at  = DATE_SUB(issued_at, INTERVAL 8 HOUR),
    expires_at = DATE_SUB(expires_at, INTERVAL 8 HOUR);

ALTER TABLE auth_session
    MODIFY COLUMN issued_at  DATETIME(3) NOT NULL COMMENT 'UTC 签发时刻',
    MODIFY COLUMN expires_at DATETIME(3) NOT NULL COMMENT 'UTC 绝对到期时刻';

UPDATE app_user
SET created_at = DATE_SUB(created_at, INTERVAL 8 HOUR),
    updated_at = DATE_SUB(updated_at, INTERVAL 8 HOUR);

ALTER TABLE app_user
    MODIFY COLUMN created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    MODIFY COLUMN updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
        ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻';

UPDATE department
SET created_at = DATE_SUB(created_at, INTERVAL 8 HOUR),
    updated_at = DATE_SUB(updated_at, INTERVAL 8 HOUR);

ALTER TABLE department
    MODIFY COLUMN created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    MODIFY COLUMN updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
        ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻';

UPDATE team
SET created_at = DATE_SUB(created_at, INTERVAL 8 HOUR),
    updated_at = DATE_SUB(updated_at, INTERVAL 8 HOUR);

ALTER TABLE team
    MODIFY COLUMN created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    MODIFY COLUMN updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
        ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻';

-- ── 已是 UTC 的列：只收窄精度，不偏移 ──────────────────────────────────
ALTER TABLE goal
    MODIFY COLUMN edited_at DATETIME(3) NOT NULL COMMENT 'UTC 最近编辑时刻';

ALTER TABLE ai_report
    MODIFY COLUMN created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    MODIFY COLUMN updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
        ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻';

ALTER TABLE ai_report_attempt
    MODIFY COLUMN attempted_at DATETIME(3) NOT NULL COMMENT 'UTC 本次尝试开始时刻',
    MODIFY COLUMN completed_at DATETIME(3) NULL COMMENT 'UTC 本次尝试完成时刻';

-- ── user_department：当前无生产数据，旧值统一按东八区本地墙钟减 8 小时 ──
UPDATE user_department
SET created_at = DATE_SUB(created_at, INTERVAL 8 HOUR),
    updated_at = DATE_SUB(updated_at, INTERVAL 8 HOUR);

ALTER TABLE user_department
    MODIFY COLUMN created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'UTC 创建时刻',
    MODIFY COLUMN updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
        ON UPDATE CURRENT_TIMESTAMP(3) COMMENT 'UTC 最近变更时刻';
