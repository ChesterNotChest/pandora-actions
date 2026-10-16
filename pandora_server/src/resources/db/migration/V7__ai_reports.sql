CREATE TABLE ai_report (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    content LONGTEXT NOT NULL,
    holder_id BIGINT NOT NULL,
    business_date DATE NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_report_holder FOREIGN KEY(holder_id) REFERENCES app_user(id),
    CONSTRAINT uq_report_holder_date UNIQUE(holder_id,business_date)
);
CREATE TABLE report_attempt (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    holder_id BIGINT NOT NULL,
    business_date DATE NOT NULL,
    code VARCHAR(32) NOT NULL,
    CONSTRAINT fk_attempt_holder FOREIGN KEY(holder_id) REFERENCES app_user(id),
    CONSTRAINT uq_attempt_holder_date UNIQUE(holder_id,business_date)
);
