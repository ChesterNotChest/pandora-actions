-- ═══════════════════════════════════════════════════════════════
-- V50 任务固定部门与当前负责人
--
-- 前置：A 的 V49__single_user_affiliation.sql 已建立 app_user.department_id。
-- 本脚本只写 B 负责的 task 结构：
--   · 增加非空 department_id / responsible_user_id；
--   · 以创建人当前单值部门作为历史任务部门；异常任务必须由
--     legacy_task_department_decision 给出 USE_* 裁决，否则中止；
--   · responsible 初始化为 creator，仅对未完成且未归档任务执行首次合法顺延；
--   · 收紧 NOT NULL、外键与索引；
--   · 直接 DROP COLUMN task.disabled，不保留独立删除能力。
--
-- 已执行迁移不可改写；本文件只新增前向结构。
-- ═══════════════════════════════════════════════════════════════

ALTER TABLE task
    ADD COLUMN department_id INT UNSIGNED NULL COMMENT '任务所属部门；创建后固定' AFTER creator_id,
    ADD COLUMN responsible_user_id BIGINT NULL COMMENT '当前任务负责人；仅创建初始或系统顺延写入' AFTER department_id;

CREATE INDEX idx_task_department ON task (department_id);
CREATE INDEX idx_task_responsible ON task (responsible_user_id);

-- 迁移期异常裁决：临时裁决表由 A 的预检/V49 维护；只有显式 USE_DEPARTMENT
-- 才覆盖自动候选。表不存在时（空库或目标 schema 已无异常）跳过。
SET @has_task_department_decision = (
    SELECT COUNT(*)
    FROM information_schema.tables
    WHERE table_schema = DATABASE()
      AND table_name = 'legacy_task_department_decision'
);

SET @apply_task_department_decision = IF(
    @has_task_department_decision > 0,
    'UPDATE task t JOIN legacy_task_department_decision d ON d.task_id = t.id SET t.department_id = CASE WHEN d.decision = ''BLOCK'' THEN NULL WHEN d.decision = ''USE_DEPARTMENT'' THEN d.candidate_department_id ELSE t.department_id END',
    'DO 0'
);
PREPARE apply_task_department_decision FROM @apply_task_department_decision;
EXECUTE apply_task_department_decision;
DEALLOCATE PREPARE apply_task_department_decision;

-- BLOCK 裁决必须阻止上线，即使创建人有可推导的默认部门。
SET @task_department_blocked = 0;
SET @count_task_department_block = IF(
    @has_task_department_decision > 0,
    'SELECT COUNT(*) INTO @task_department_blocked FROM legacy_task_department_decision WHERE decision = ''BLOCK''',
    'DO 0'
);
PREPARE count_task_department_block FROM @count_task_department_block;
EXECUTE count_task_department_block;
DEALLOCATE PREPARE count_task_department_block;

CREATE TEMPORARY TABLE task_department_decision_check
(
    blocked BIGINT NOT NULL,
    CONSTRAINT ck_task_department_blocked CHECK (blocked = 0)
);

INSERT INTO task_department_decision_check (blocked) VALUES (@task_department_blocked);
DROP TEMPORARY TABLE task_department_decision_check;

-- 创建人的当前单值部门是任务部门的默认候选；创建后不随人移动。
UPDATE task t
JOIN app_user u ON u.user_id = t.creator_id
SET t.department_id = u.department_id
WHERE t.department_id IS NULL
  AND u.department_id IS NOT NULL;

-- 未决部门、BLOCK 裁决或非法裁决必须先清零，不能靠默认值上线。
CREATE TEMPORARY TABLE task_department_backfill_check
(
    unresolved BIGINT NOT NULL,
    CONSTRAINT ck_task_department_unresolved CHECK (unresolved = 0)
);

INSERT INTO task_department_backfill_check (unresolved)
SELECT COUNT(*)
FROM task t
WHERE t.department_id IS NULL
   OR NOT EXISTS (
       SELECT 1 FROM department d
       WHERE d.dept_id = t.department_id
   );

DROP TEMPORARY TABLE task_department_backfill_check;

-- 负责人初始为创建者；已完成、归档及未完成任务的历史负责人先保留事实，
-- 再只对未完成且未归档任务执行首次有效负责人顺延。
UPDATE task
SET responsible_user_id = creator_id
WHERE responsible_user_id IS NULL;

UPDATE task t
JOIN department d ON d.dept_id = t.department_id
SET t.responsible_user_id = COALESCE(
    (
        SELECT leader.user_id
        FROM app_user leader
        WHERE leader.user_id = d.leader_id
          AND leader.status = 'ENABLED'
          AND leader.position_name = '部门老总'
          AND leader.department_id = d.dept_id
          AND leader.team_id IS NULL
        LIMIT 1
    ),
    (
        SELECT MIN(f.user_id)
        FROM app_user f
        WHERE f.position_name = '创始人'
          AND f.status = 'ENABLED'
    )
)
WHERE t.status <> 'CLOSED'
  AND d.status = 'ENABLED'
  AND NOT EXISTS (
      SELECT 1
      FROM app_user current_owner
      WHERE current_owner.user_id = t.responsible_user_id
        AND current_owner.status = 'ENABLED'
        AND (
            current_owner.department_id = t.department_id
            OR current_owner.position_name IN ('管理员', '创始人')
        )
  );

-- 顺延后仍无有效负责人说明缺少部门负责人与创始人兜底，必须中止。
CREATE TEMPORARY TABLE task_responsible_backfill_check
(
    unresolved BIGINT NOT NULL,
    CONSTRAINT ck_task_responsible_unresolved CHECK (unresolved = 0)
);

INSERT INTO task_responsible_backfill_check (unresolved)
SELECT COUNT(*)
FROM task t
JOIN department d ON d.dept_id = t.department_id
WHERE t.responsible_user_id IS NULL
   OR NOT EXISTS (
       SELECT 1 FROM app_user u WHERE u.user_id = t.responsible_user_id
   )
   OR (
       t.status <> 'CLOSED'
       AND d.status = 'ENABLED'
       AND NOT EXISTS (
           SELECT 1
           FROM app_user current_owner
           WHERE current_owner.user_id = t.responsible_user_id
             AND current_owner.status = 'ENABLED'
             AND (
                 current_owner.department_id = t.department_id
                 OR current_owner.position_name IN ('管理员', '创始人')
             )
       )
   );

DROP TEMPORARY TABLE task_responsible_backfill_check;

ALTER TABLE task
    MODIFY COLUMN department_id INT UNSIGNED NOT NULL COMMENT '任务所属部门；创建后固定',
    MODIFY COLUMN responsible_user_id BIGINT NOT NULL COMMENT '当前任务负责人；仅创建初始或系统顺延写入',
    ADD CONSTRAINT fk_task_department
        FOREIGN KEY (department_id) REFERENCES department (dept_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT,
    ADD CONSTRAINT fk_task_responsible_user
        FOREIGN KEY (responsible_user_id) REFERENCES app_user (user_id)
            ON DELETE RESTRICT ON UPDATE RESTRICT;

-- 任务独立删除层完整退役；其他实体与 task_user 自身的 disabled 不受影响。
ALTER TABLE task DROP COLUMN disabled;

-- B 当前发布的权限矩阵：任务基础查看统一 hie，基础增改统一 slf。
-- V2 的历史行保持不可变；本前向迁移只更新 task 两列，其他 resource 配置不动。
UPDATE role_permission
SET permission_entity_name = 'hie:view:task'
WHERE operation_name = 'view'
  AND resource_name = 'task';

UPDATE role_permission
SET permission_entity_name = 'slf:edit:task'
WHERE operation_name = 'edit'
  AND resource_name = 'task';
