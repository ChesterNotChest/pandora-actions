ALTER TABLE notification_user ADD COLUMN deleted_at DATETIME(3) NULL;
CREATE INDEX idx_notification_user_visible_unread ON notification_user(user_id, deleted_at, read_at, notification_id);
