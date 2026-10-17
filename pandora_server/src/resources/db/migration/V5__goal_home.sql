CREATE TABLE goal_home (
    id BIGINT NOT NULL PRIMARY KEY,
    revision BIGINT NOT NULL DEFAULT 0,
    disabled BOOLEAN NOT NULL DEFAULT FALSE
) ENGINE=InnoDB;
INSERT INTO goal_home(id) VALUES (1);
CREATE TABLE goal_home_slot (
    position INT NOT NULL PRIMARY KEY,
    goal_id BIGINT NULL,
    disabled BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_goal_home_slot_goal FOREIGN KEY(goal_id) REFERENCES goal(id),
    CONSTRAINT ck_goal_home_slot_position CHECK(position BETWEEN 0 AND 9)
) ENGINE=InnoDB;
INSERT INTO goal_home_slot(position) VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);
