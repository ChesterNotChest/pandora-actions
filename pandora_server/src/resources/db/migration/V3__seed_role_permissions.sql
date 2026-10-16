-- ═══════════════════════════════════════════════════════════════
-- V3 权限矩阵初始化数据：5 个职位 × 7 个资源 × 2 个操作 = 70 行
--
-- 依据：openspec/specs/backend--role-permission/spec.md 的权威矩阵，
--       与设计文档表 3-14 逐格一致。矩阵不另建其他表，只有这一处。
--
-- 逐格转写，不做归并、不做省略：某行缺失就是「该职位对该资源的该操作
-- 没有配置」，判定一律拒绝 —— 判定不猜、不兜底。
--
-- 取值口径：
--   mng 完全放行          ｜ hie 放行自己或下级（无下级退化为 slf）
--   slf 放行自己相关      ｜ crt 放行资源关联人（任务比创建者、部门团队比负责人）
--   stp 一律拦截
-- ═══════════════════════════════════════════════════════════════

-- ─── 任务（task）：看 / 改 ───────────────────────────────────────
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:task'), ('管理员', 'mng:edit:task'),
    ('创始人', 'hie:view:task'), ('创始人', 'mng:edit:task'),
    ('部门老总', 'hie:view:task'), ('部门老总', 'hie:edit:task'),
    ('团队长', 'hie:view:task'), ('团队长', 'crt:edit:task'),
    ('员工', 'hie:view:task'), ('员工', 'crt:edit:task');

-- ─── 日志（jrnl）：看 / 改 ───────────────────────────────────────
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:jrnl'), ('管理员', 'mng:edit:jrnl'),
    ('创始人', 'hie:view:jrnl'), ('创始人', 'slf:edit:jrnl'),
    ('部门老总', 'hie:view:jrnl'), ('部门老总', 'slf:edit:jrnl'),
    ('团队长', 'hie:view:jrnl'), ('团队长', 'slf:edit:jrnl'),
    ('员工', 'hie:view:jrnl'), ('员工', 'slf:edit:jrnl');

-- ─── 用户（user）：看 / 改 ───────────────────────────────────────
-- 看对全部职位完全放行；改只有管理员放行，其余只能改自己 ——
-- 本分支的用户模块正是按这两格判定读写。
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:user'), ('管理员', 'mng:edit:user'),
    ('创始人', 'mng:view:user'), ('创始人', 'slf:edit:user'),
    ('部门老总', 'mng:view:user'), ('部门老总', 'slf:edit:user'),
    ('团队长', 'mng:view:user'), ('团队长', 'slf:edit:user'),
    ('员工', 'mng:view:user'), ('员工', 'slf:edit:user');

-- ─── 部门（dept）：看 / 改 ───────────────────────────────────────
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:dept'), ('管理员', 'mng:edit:dept'),
    ('创始人', 'mng:view:dept'), ('创始人', 'mng:edit:dept'),
    ('部门老总', 'mng:view:dept'), ('部门老总', 'crt:edit:dept'),
    ('团队长', 'mng:view:dept'), ('团队长', 'stp:edit:dept'),
    ('员工', 'mng:view:dept'), ('员工', 'stp:edit:dept');

-- ─── 团队（team）：看 / 改 ───────────────────────────────────────
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:team'), ('管理员', 'mng:edit:team'),
    ('创始人', 'mng:view:team'), ('创始人', 'mng:edit:team'),
    ('部门老总', 'mng:view:team'), ('部门老总', 'mng:edit:team'),
    ('团队长', 'mng:view:team'), ('团队长', 'crt:edit:team'),
    ('员工', 'mng:view:team'), ('员工', 'stp:edit:team');

-- ─── AI 分析报告（airp）：看 / 改 ────────────────────────────────
-- 改对全部职位拦截：报告只能由系统在日志保存后自动生成，用户不可直接增改。
-- 看：管理员完全放行；创始人放行自己或下级；其余只放行自己。
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:airp'), ('管理员', 'stp:edit:airp'),
    ('创始人', 'hie:view:airp'), ('创始人', 'stp:edit:airp'),
    ('部门老总', 'slf:view:airp'), ('部门老总', 'stp:edit:airp'),
    ('团队长', 'slf:view:airp'), ('团队长', 'stp:edit:airp'),
    ('员工', 'slf:view:airp'), ('员工', 'stp:edit:airp');

-- ─── 目标（goal）：看 / 改 ───────────────────────────────────────
INSERT INTO role_permission (role_name, permission_entity) VALUES
    ('管理员', 'mng:view:goal'), ('管理员', 'mng:edit:goal'),
    ('创始人', 'mng:view:goal'), ('创始人', 'mng:edit:goal'),
    ('部门老总', 'mng:view:goal'), ('部门老总', 'stp:edit:goal'),
    ('团队长', 'mng:view:goal'), ('团队长', 'stp:edit:goal'),
    ('员工', 'mng:view:goal'), ('员工', 'stp:edit:goal');
