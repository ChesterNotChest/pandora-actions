ALTER TABLE daily_item ADD COLUMN end_time DATETIME(3) NULL AFTER start_time;
UPDATE daily_item SET end_time = start_time;
ALTER TABLE daily_item MODIFY COLUMN end_time DATETIME(3) NOT NULL;
