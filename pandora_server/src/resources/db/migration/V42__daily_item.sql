-- Private daily items.
-- Deliberately minimal: no end_time, status, assignees, tags, review or restore columns.
-- owner_id is a logical reference to the shared user identifier; no cross-module foreign key.
CREATE TABLE daily_item (
    id BIGINT NOT NULL AUTO_INCREMENT,
    owner_id BIGINT NOT NULL,
    content VARCHAR(200) NOT NULL,
    start_time DATETIME(3) NOT NULL,
    created_at DATETIME(3) NOT NULL,
    updated_at DATETIME(3) NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (id),
    INDEX ix_daily_item_owner_range (owner_id, disabled, start_time, id)
);
