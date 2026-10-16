CREATE TABLE goal (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    content LONGTEXT NOT NULL,
    creator_id BIGINT NOT NULL,
    edited_at DATETIME(6) NOT NULL,
    state VARCHAR(16) NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_goal_creator FOREIGN KEY (creator_id) REFERENCES app_user(id),
    CONSTRAINT ck_goal_state CHECK (state IN ('IN_PROGRESS', 'ARCHIVED')),
    INDEX ix_goal_visible_state (disabled, state, id)
) ENGINE=InnoDB;
