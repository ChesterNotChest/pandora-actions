-- 待关闭属于执行阶段，但审批通过前不记录完成时间。
ALTER TABLE task DROP CHECK ck_task_status,
    ADD CONSTRAINT ck_task_status
    CHECK (status IN ('PENDING_REVIEW', 'REJECTED', 'IN_PROGRESS', 'TO_BE_CLOSED', 'CLOSED'));
