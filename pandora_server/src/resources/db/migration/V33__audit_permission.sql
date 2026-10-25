-- 操作审计是只读资源：管理员完全放行，其余职位只允许查看（实际仍被 stp 拦截），
-- 不配置 edit，沿用矩阵缺省 stp 的拒绝语义。
INSERT INTO role_permission
    (role_name, permission_entity_name, operation_name, resource_name, disabled)
VALUES
    ('ADMIN', 'mng:view:audt', 'view', 'audt', FALSE),
    ('FOUNDER', 'stp:view:audt', 'view', 'audt', FALSE),
    ('DEPARTMENT_HEAD', 'stp:view:audt', 'view', 'audt', FALSE),
    ('TEAM_LEAD', 'stp:view:audt', 'view', 'audt', FALSE),
    ('EMPLOYEE', 'stp:view:audt', 'view', 'audt', FALSE);
