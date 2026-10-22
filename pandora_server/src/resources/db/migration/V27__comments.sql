CREATE TABLE comment (
    comment_id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    comment TEXT NOT NULL,
    target_type VARCHAR(16) NOT NULL,
    target_id BIGINT NOT NULL,
    creator_id BIGINT NOT NULL,
    created_at DATETIME(3) NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT ck_comment_target CHECK (target_type IN ('TASK', 'JOURNAL')),
    INDEX ix_comment_target (target_type, target_id, disabled, created_at, comment_id)
);
