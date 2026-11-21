ALTER TABLE notification_user
    ADD COLUMN delivery_active BOOLEAN NOT NULL DEFAULT TRUE;
