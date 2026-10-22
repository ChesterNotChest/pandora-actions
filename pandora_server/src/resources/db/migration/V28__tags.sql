CREATE TABLE tag (
    tag_id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    content VARCHAR(200) NOT NULL,
    color_tag_HEX VARCHAR(7) NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE
);
CREATE TABLE tag_target (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    tag_id BIGINT NOT NULL,
    target_type VARCHAR(16) NOT NULL,
    target_id BIGINT NOT NULL,
    selection_order BIGINT NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_tag_target_tag FOREIGN KEY (tag_id) REFERENCES tag(tag_id),
    CONSTRAINT ck_tag_target_type CHECK (target_type IN ('TASK', 'JOURNAL')),
    CONSTRAINT uq_tag_target UNIQUE (target_type, target_id, tag_id),
    INDEX ix_tag_target_order (target_type, target_id, disabled, selection_order, id)
);
