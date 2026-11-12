-- 完整任务版本自本功能启用后的写入开始记录，不从审计摘要补造历史。
CREATE TABLE task_version (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    task_id BIGINT NOT NULL,
    version_no BIGINT NOT NULL,
    recorded_at DATETIME(3) NOT NULL,
    actor_user_id BIGINT NOT NULL,
    actor_name VARCHAR(200) NOT NULL,
    action_code VARCHAR(64) NOT NULL,
    source_version_id BIGINT NULL,
    change_summary VARCHAR(400) NOT NULL,
    snapshot_json MEDIUMTEXT NOT NULL,
    content_hash CHAR(64) NOT NULL,
    CONSTRAINT uq_task_version UNIQUE (task_id, version_no),
    CONSTRAINT fk_task_version_task FOREIGN KEY (task_id) REFERENCES task(id) ON DELETE CASCADE,
    CONSTRAINT ck_task_version_json CHECK (JSON_VALID(snapshot_json)),
    KEY ix_task_version_timeline (task_id, version_no DESC)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
