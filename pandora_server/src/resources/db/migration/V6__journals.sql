CREATE TABLE journal (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    content LONGTEXT NOT NULL,
    creator_id BIGINT NOT NULL,
    business_date DATE NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_journal_creator FOREIGN KEY (creator_id) REFERENCES app_user(id),
    CONSTRAINT uq_journal_creator_date UNIQUE (creator_id, business_date),
    INDEX ix_journal_visible_date (disabled, business_date, id)
);
