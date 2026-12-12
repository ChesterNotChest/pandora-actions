CREATE TABLE conditional_read_revision (
    scope VARCHAR(32) NOT NULL PRIMARY KEY,
    revision BIGINT NOT NULL DEFAULT 0
) ENGINE=InnoDB;

INSERT INTO conditional_read_revision(scope, revision)
VALUES ('tasks', 0), ('notifications', 0), ('authorization', 0);
