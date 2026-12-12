-- V67.1 客户对接记录审核状态与通知目标/事件约束。
--
-- 既有 V67 已被条件读取修订占用，本变更使用紧随其后的 V67.1，语义与已批准
-- 计划中的“V67 liaison/notification 部分”一致。历史行没有审核事实，
-- reviewer/reviewed_at 保持 NULL；status 显式回填 APPROVED，不伪造审核人。

ALTER TABLE liaison
    ADD COLUMN status VARCHAR(16) NOT NULL DEFAULT 'APPROVED' COMMENT '审核状态' AFTER content,
    ADD COLUMN reviewer_user_id BIGINT NULL COMMENT '审核人；历史行可空' AFTER status,
    ADD COLUMN reviewed_at DATETIME(3) NULL COMMENT '审核完成时刻；不是 liaison_at' AFTER reviewer_user_id,
    ADD COLUMN review_comment TEXT NULL COMMENT '可选审核理由，最多 2000 码点' AFTER reviewed_at,
    ADD CONSTRAINT ck_liaison_status CHECK (status IN ('PENDING','APPROVED','REJECTED'));

UPDATE liaison SET status = 'APPROVED' WHERE status IS NULL;

ALTER TABLE notification
    DROP CHECK ck_notification_type,
    DROP CHECK ck_notification_event,
    DROP CHECK ck_notification_target_event;

ALTER TABLE notification
    ADD CONSTRAINT ck_notification_type CHECK (
        target_type IN ('TASK','JOURNAL','CUSTOMER_LIAISON')),
    ADD CONSTRAINT ck_notification_event CHECK (event_type IN (
        'TASK_REVIEW_REQUESTED','TASK_CLOSE_REQUESTED','TASK_HANDOVER_REQUESTED',
        'TASK_REVIEW_APPROVED','TASK_REVIEW_REJECTED','TASK_CLOSED','TASK_CLOSE_REJECTED',
        'TASK_COMMENT_CREATED','JOURNAL_COMMENT_CREATED','TASK_ASSIGNED','TASK_CONTENT_UPDATED',
        'CUSTOMER_LIAISON_REQUESTED','CUSTOMER_LIAISON_APPROVED','CUSTOMER_LIAISON_REJECTED')),
    ADD CONSTRAINT ck_notification_target_event CHECK (
        (target_type = 'TASK' AND event_type IN (
            'TASK_REVIEW_REQUESTED','TASK_CLOSE_REQUESTED','TASK_HANDOVER_REQUESTED',
            'TASK_REVIEW_APPROVED','TASK_REVIEW_REJECTED','TASK_CLOSED','TASK_CLOSE_REJECTED',
            'TASK_COMMENT_CREATED','TASK_ASSIGNED','TASK_CONTENT_UPDATED'))
        OR (target_type = 'JOURNAL' AND event_type = 'JOURNAL_COMMENT_CREATED'
            AND comment_id IS NOT NULL)
        OR (target_type = 'CUSTOMER_LIAISON' AND event_type IN (
            'CUSTOMER_LIAISON_REQUESTED','CUSTOMER_LIAISON_APPROVED','CUSTOMER_LIAISON_REJECTED')));
