CREATE TABLE admin_setup (
    id TINYINT NOT NULL PRIMARY KEY,
    completed_at DATETIME(3) NULL,
    CONSTRAINT ck_admin_setup_single_row CHECK (id = 1)
) ENGINE=InnoDB;

INSERT INTO admin_setup (id) VALUES (1);

ALTER TABLE app_user ADD COLUMN legacy_admin BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE app_user SET legacy_admin = TRUE WHERE position_name = '管理员';

ALTER TABLE app_user
    ADD CONSTRAINT ck_legacy_admin_role CHECK (legacy_admin = FALSE OR position_name = '管理员'),
    ADD COLUMN singleton_admin TINYINT GENERATED ALWAYS AS (
        CASE WHEN position_name = '管理员' AND legacy_admin = FALSE THEN 1 ELSE NULL END
    ) STORED,
    ADD UNIQUE KEY uq_app_user_single_admin (singleton_admin);

DELIMITER $$
CREATE TRIGGER tr_app_user_legacy_admin_insert
BEFORE INSERT ON app_user FOR EACH ROW
BEGIN
    IF NEW.legacy_admin THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot add a legacy administrator';
    END IF;
END$$

CREATE TRIGGER tr_app_user_legacy_admin_update
BEFORE UPDATE ON app_user FOR EACH ROW
BEGIN
    IF NEW.legacy_admin AND NOT OLD.legacy_admin THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot add a legacy administrator';
    END IF;
END$$
DELIMITER ;
