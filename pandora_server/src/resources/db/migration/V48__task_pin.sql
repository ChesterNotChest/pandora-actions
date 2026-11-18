-- 个人任务列表置顶，与任务关联、十大任务和业务状态独立；取消为逻辑停用。
CREATE TABLE task_pin (
    id BIGINT NOT NULL AUTO_INCREMENT,
    user_id BIGINT NOT NULL,
    task_id BIGINT NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (id),
    UNIQUE KEY uk_task_pin_pair (user_id, task_id)
);
