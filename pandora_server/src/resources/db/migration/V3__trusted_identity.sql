CREATE TABLE app_user (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    age INT,
    role VARCHAR(32) NOT NULL,
    phone VARCHAR(255),
    mbti VARCHAR(16),
    status VARCHAR(16) NOT NULL,
    password_hash VARCHAR(512) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE auth_session (
    token_digest VARCHAR(64) NOT NULL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    revoked BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_auth_session_user FOREIGN KEY (user_id) REFERENCES app_user(id),
    INDEX idx_auth_session_user (user_id)
) ENGINE=InnoDB;

CREATE TABLE login_guard (
    guard_key VARCHAR(64) NOT NULL PRIMARY KEY,
    window_start DATETIME(6) NOT NULL,
    failures INT NOT NULL,
    blocked_until DATETIME(6)
) ENGINE=InnoDB;

CREATE TABLE auth_event (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    occurred_at DATETIME(6) NOT NULL,
    source VARCHAR(64) NOT NULL,
    outcome VARCHAR(32) NOT NULL,
    INDEX idx_auth_event_source_time (source, occurred_at)
) ENGINE=InnoDB;
