-- ═══════════════════════════════════════════════════════════════
-- V3 权限矩阵种子数据
--
-- 依据：openspec/specs/access-control/spec.md 的「权限矩阵决定放行结果」。
--
-- 本脚本是那张表的逐行转写，五个职位 × 十二列 = 60 行。
-- 转写规则：
--   完全放行   → mng      自己或下级 → hie
--   自己       → slf      创建者     → crt      拦截 → stp
--   资源：task 任务 / jrnl 日志 / jrpc 日志条 / user 用户 / dept 部门 / airp AI报告
--   操作：view 看 / edit 增改
--
-- 【为什么不写在 Java 常量里】
--   access-control 要求「以「职位名 — 权限实体名」的对应关系作为权限配置的
--   存储形式，SHALL NOT 把权限规则散落在各资源的代码中」。写进迁移脚本，
--   改一条准则就是改数据；写进代码，改一条准则要改代码并重发。
--
-- 【两处已在规格中明说的取值，照录不解释】
--   1. 任何职位都不能增改日志条 —— jrpc 的 edit 五行全是 stp。
--   2. 老总、队长、员工对 AI 报告看都是 slf —— 规格说明这是按译文表更新过的，
--      且「上级不因上下级关系自动可见」（老总看下级报告不放行）。
--
-- 【没有 team 的行】
--   权威矩阵没有「团队」一列，故此处不写。团队的放行由 personnel-management
--   的「本级范围」直接管辖，见仓库根 QUESTIONS.md 的 Q-41。
-- ═══════════════════════════════════════════════════════════════

INSERT INTO role_permission (position, permission_entity, record_status, created_at, updated_at) VALUES
-- 管理员：除日志条与 AI 报告的增改外全部完全放行
('管理员', 'mng:view:task', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:edit:task', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:view:jrnl', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:edit:jrnl', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:view:jrpc', 'ACTIVE', NOW(), NOW()),
('管理员', 'stp:edit:jrpc', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:view:user', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:edit:user', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:view:dept', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:edit:dept', 'ACTIVE', NOW(), NOW()),
('管理员', 'mng:view:airp', 'ACTIVE', NOW(), NOW()),
('管理员', 'stp:edit:airp', 'ACTIVE', NOW(), NOW()),

-- 创始人：任务可完全增改；日志只有自己可改；部门完全放行；AI 报告可见自己或下级
('创始人', 'hie:view:task', 'ACTIVE', NOW(), NOW()),
('创始人', 'mng:edit:task', 'ACTIVE', NOW(), NOW()),
('创始人', 'hie:view:jrnl', 'ACTIVE', NOW(), NOW()),
('创始人', 'slf:edit:jrnl', 'ACTIVE', NOW(), NOW()),
('创始人', 'hie:view:jrpc', 'ACTIVE', NOW(), NOW()),
('创始人', 'stp:edit:jrpc', 'ACTIVE', NOW(), NOW()),
('创始人', 'mng:view:user', 'ACTIVE', NOW(), NOW()),
('创始人', 'slf:edit:user', 'ACTIVE', NOW(), NOW()),
('创始人', 'mng:view:dept', 'ACTIVE', NOW(), NOW()),
('创始人', 'mng:edit:dept', 'ACTIVE', NOW(), NOW()),
('创始人', 'hie:view:airp', 'ACTIVE', NOW(), NOW()),
('创始人', 'stp:edit:airp', 'ACTIVE', NOW(), NOW()),

-- 部门老总：任务自己或下级可增改；部门增改限创建者
('部门老总', 'hie:view:task', 'ACTIVE', NOW(), NOW()),
('部门老总', 'hie:edit:task', 'ACTIVE', NOW(), NOW()),
('部门老总', 'hie:view:jrnl', 'ACTIVE', NOW(), NOW()),
('部门老总', 'slf:edit:jrnl', 'ACTIVE', NOW(), NOW()),
('部门老总', 'hie:view:jrpc', 'ACTIVE', NOW(), NOW()),
('部门老总', 'stp:edit:jrpc', 'ACTIVE', NOW(), NOW()),
('部门老总', 'mng:view:user', 'ACTIVE', NOW(), NOW()),
('部门老总', 'slf:edit:user', 'ACTIVE', NOW(), NOW()),
('部门老总', 'mng:view:dept', 'ACTIVE', NOW(), NOW()),
('部门老总', 'crt:edit:dept', 'ACTIVE', NOW(), NOW()),
('部门老总', 'slf:view:airp', 'ACTIVE', NOW(), NOW()),
('部门老总', 'stp:edit:airp', 'ACTIVE', NOW(), NOW()),

-- 团队长：任务增改限创建者；部门增改拦截；AI 报告只可见自己
('团队长', 'hie:view:task', 'ACTIVE', NOW(), NOW()),
('团队长', 'crt:edit:task', 'ACTIVE', NOW(), NOW()),
('团队长', 'hie:view:jrnl', 'ACTIVE', NOW(), NOW()),
('团队长', 'slf:edit:jrnl', 'ACTIVE', NOW(), NOW()),
('团队长', 'hie:view:jrpc', 'ACTIVE', NOW(), NOW()),
('团队长', 'stp:edit:jrpc', 'ACTIVE', NOW(), NOW()),
('团队长', 'mng:view:user', 'ACTIVE', NOW(), NOW()),
('团队长', 'slf:edit:user', 'ACTIVE', NOW(), NOW()),
('团队长', 'mng:view:dept', 'ACTIVE', NOW(), NOW()),
('团队长', 'stp:edit:dept', 'ACTIVE', NOW(), NOW()),
('团队长', 'slf:view:airp', 'ACTIVE', NOW(), NOW()),
('团队长', 'stp:edit:airp', 'ACTIVE', NOW(), NOW()),

-- 员工：与团队长逐列相同。规格明说这两行取值相同不是模式化填写，
-- 而是「无下级时 hie 退化为 slf」这一有意为之的准则所致。
('员工', 'hie:view:task', 'ACTIVE', NOW(), NOW()),
('员工', 'crt:edit:task', 'ACTIVE', NOW(), NOW()),
('员工', 'hie:view:jrnl', 'ACTIVE', NOW(), NOW()),
('员工', 'slf:edit:jrnl', 'ACTIVE', NOW(), NOW()),
('员工', 'hie:view:jrpc', 'ACTIVE', NOW(), NOW()),
('员工', 'stp:edit:jrpc', 'ACTIVE', NOW(), NOW()),
('员工', 'mng:view:user', 'ACTIVE', NOW(), NOW()),
('员工', 'slf:edit:user', 'ACTIVE', NOW(), NOW()),
('员工', 'mng:view:dept', 'ACTIVE', NOW(), NOW()),
('员工', 'stp:edit:dept', 'ACTIVE', NOW(), NOW()),
('员工', 'slf:view:airp', 'ACTIVE', NOW(), NOW()),
('员工', 'stp:edit:airp', 'ACTIVE', NOW(), NOW());
