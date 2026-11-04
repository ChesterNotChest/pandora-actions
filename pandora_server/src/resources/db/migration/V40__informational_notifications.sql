-- Extend V39 without editing an already-applied notification migration.
ALTER TABLE notification DROP CHECK ck_notification_type, DROP CHECK ck_notification_event;
ALTER TABLE notification ADD COLUMN comment_id BIGINT NULL,
    ADD CONSTRAINT ck_notification_type CHECK (target_type IN ('TASK','JOURNAL')),
    ADD CONSTRAINT ck_notification_event CHECK (event_type IN (
        'TASK_REVIEW_REQUESTED','TASK_CLOSE_REQUESTED','TASK_REVIEW_APPROVED','TASK_REVIEW_REJECTED',
        'TASK_CLOSED','TASK_CLOSE_REJECTED','TASK_COMMENT_CREATED','JOURNAL_COMMENT_CREATED',
        'TASK_ASSIGNED','TASK_CONTENT_UPDATED')),
    ADD CONSTRAINT ck_notification_target_event CHECK (
        (target_type='JOURNAL' AND event_type='JOURNAL_COMMENT_CREATED' AND comment_id IS NOT NULL)
        OR (target_type='TASK' AND event_type<>'JOURNAL_COMMENT_CREATED')),
    ADD INDEX ix_notification_comment(comment_id);
