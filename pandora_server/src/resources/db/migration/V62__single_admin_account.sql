CREATE TABLE admin_bootstrap_password_reset (
    user_id BIGINT NOT NULL PRIMARY KEY,
    consumed_at DATETIME(3) NULL,
    CONSTRAINT fk_admin_bootstrap_reset_user
        FOREIGN KEY (user_id) REFERENCES app_user(user_id)
) ENGINE=InnoDB;

CREATE TEMPORARY TABLE single_admin_selection AS
SELECT u.user_id, MAX(a.occurred_at) AS latest_business_action
FROM app_user u
LEFT JOIN business_audit_log a ON a.actor_user_id = u.user_id
    AND a.success = TRUE
    AND a.action_code NOT IN ('OWN_PASSWORD_CHANGE', 'USER_PASSWORD_RESET')
WHERE u.position_name = '管理员'
GROUP BY u.user_id
ORDER BY latest_business_action DESC, u.user_id ASC
LIMIT 1;

INSERT INTO admin_bootstrap_password_reset (user_id)
SELECT user_id
FROM single_admin_selection
WHERE latest_business_action IS NULL
  AND (SELECT COUNT(*) FROM app_user WHERE position_name = '管理员') > 1;

UPDATE app_user u
JOIN single_admin_selection chosen ON u.user_id <> chosen.user_id
SET u.position_name = '员工'
WHERE u.position_name = '管理员';

DROP TEMPORARY TABLE single_admin_selection;

ALTER TABLE app_user
    ADD COLUMN singleton_admin TINYINT
        GENERATED ALWAYS AS (CASE WHEN position_name = '管理员' THEN 1 ELSE NULL END) STORED,
    ADD UNIQUE KEY uq_app_user_single_admin (singleton_admin);
