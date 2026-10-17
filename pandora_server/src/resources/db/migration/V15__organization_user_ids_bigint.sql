-- Align external user references with the shared long user identity.
-- Keep V7/V8/V9 unchanged so previously applied migration checksums remain valid.
ALTER TABLE department MODIFY leader_id BIGINT NULL COMMENT '共享用户标识；部门负责人';
ALTER TABLE team MODIFY leader_id BIGINT NULL COMMENT '共享用户标识；团队负责人';
ALTER TABLE user_department MODIFY user_id BIGINT NOT NULL COMMENT '共享用户标识';
