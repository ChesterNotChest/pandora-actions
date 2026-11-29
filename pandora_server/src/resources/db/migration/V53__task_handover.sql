CREATE TABLE task_handover_request (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    task_id BIGINT NOT NULL,
    applicant_id BIGINT NOT NULL,
    target_responsible_user_id BIGINT NOT NULL,
    idempotency_key VARCHAR(128) NOT NULL,
    status VARCHAR(16) NOT NULL,
    notification_id BIGINT NULL,
    reviewer_id BIGINT NULL,
    created_at DATETIME(3) NOT NULL,
    decided_at DATETIME(3) NULL,
    pending_task_id BIGINT GENERATED ALWAYS AS (CASE WHEN status = 'PENDING' THEN task_id ELSE NULL END) STORED,
    CONSTRAINT uq_handover_pending UNIQUE (pending_task_id),
    CONSTRAINT uq_handover_retry UNIQUE (applicant_id, idempotency_key),
    CONSTRAINT fk_handover_task FOREIGN KEY (task_id) REFERENCES task(id),
    KEY ix_handover_task (task_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE notification ADD COLUMN handover_request_id BIGINT NULL;
CREATE INDEX ix_notification_handover_request ON notification (handover_request_id);

