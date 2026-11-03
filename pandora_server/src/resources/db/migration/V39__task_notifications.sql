-- Existing tasks receive no historical notification backfill.
ALTER TABLE task ADD COLUMN notification_revision BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN active_request_notification_id BIGINT NULL;
CREATE TABLE notification (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    event_type VARCHAR(40) NOT NULL,
    target_id BIGINT NOT NULL, target_type VARCHAR(20) NOT NULL,
    occurred_at DATETIME(3) NOT NULL, actor_id BIGINT NOT NULL,
    actor_name_snapshot VARCHAR(64) NOT NULL,
    title VARCHAR(200) NOT NULL, body_summary VARCHAR(500) NOT NULL,
    target_name_snapshot VARCHAR(200) NOT NULL, task_revision BIGINT NOT NULL,
    request_notification_id BIGINT NULL, resolution_state VARCHAR(20) NOT NULL,
    processed_by BIGINT NULL, processor_name_snapshot VARCHAR(64) NULL,
    processed_at DATETIME(3) NULL, resolution_reason VARCHAR(255) NULL,
    created_at DATETIME(3) NOT NULL,
    CONSTRAINT uk_notification_event UNIQUE(target_type,target_id,task_revision,event_type),
    CONSTRAINT ck_notification_type CHECK (target_type='TASK'),
    CONSTRAINT ck_notification_event CHECK (event_type IN ('TASK_REVIEW_REQUESTED','TASK_CLOSE_REQUESTED','TASK_REVIEW_APPROVED','TASK_REVIEW_REJECTED','TASK_CLOSED','TASK_CLOSE_REJECTED')),
    CONSTRAINT ck_notification_resolution CHECK (resolution_state IN ('OPEN','APPROVED','REJECTED','SUPERSEDED','NOT_REQUIRED')),
    INDEX ix_notification_time(occurred_at DESC,id DESC)
);
CREATE TABLE notification_user (
    id BIGINT PRIMARY KEY AUTO_INCREMENT, notification_id BIGINT NOT NULL, user_id BIGINT NOT NULL,
    delivered_at DATETIME(3) NOT NULL, read_at DATETIME(3) NULL,
    CONSTRAINT uk_notification_user UNIQUE(notification_id,user_id),
    CONSTRAINT fk_notification_user_event FOREIGN KEY(notification_id) REFERENCES notification(id),
    INDEX ix_notification_user_unread(user_id,read_at,notification_id),
    INDEX ix_notification_user_inbox(user_id,notification_id)
);
