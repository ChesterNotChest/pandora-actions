-- ═══════════════════════════════════════════════════════════════
-- V69 劳动合同月薪事实（add-contract-recognition-and-salary / D1）
--
-- 单向清退旧测试合同后增加必填正整数月薪；人员及其他业务表保留。
-- V68 已被 customer_directory 占用，按最新 dev 顺延为 V69。
-- ═══════════════════════════════════════════════════════════════

DELETE FROM employee_contract;

ALTER TABLE employee_contract
    ADD COLUMN salary DECIMAL(18, 2) NOT NULL COMMENT '人民币月薪' AFTER ends_on,
    ADD CONSTRAINT ck_employee_contract_salary CHECK (salary > 0);
