CREATE TABLE task_home (
    id BIGINT NOT NULL PRIMARY KEY,
    revision BIGINT NOT NULL DEFAULT 0,
    disabled BOOLEAN NOT NULL DEFAULT FALSE
) ENGINE=InnoDB;

INSERT INTO task_home(id) VALUES (1);

CREATE TABLE task_home_slot (
    position INT NOT NULL PRIMARY KEY,
    task_id BIGINT NULL,
    displayed BOOLEAN NOT NULL DEFAULT TRUE,
    disabled BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_task_home_slot_task FOREIGN KEY(task_id) REFERENCES task(id),
    CONSTRAINT ck_task_home_slot_position CHECK(position BETWEEN 0 AND 9)
) ENGINE=InnoDB;

INSERT INTO task_home_slot(position)
VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);
