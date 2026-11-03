## Why

用户确认团队长的下级必须限本人团队员工，部门老总的下级必须限本部门团队长和员工。原实现只比较职位，导致跨团队、跨部门放行。用户现已授权实现，并要求职工树对无权查询日志和任务的人员置灰及截图审阅。

## What Changes

- 统一下级定义为严格较低职位与本人负责的有效组织范围的交集；多个负责组织取并集。
- 任务和日志读取、人员级授权、实际任务审核及关闭审核统一引用新定义。
- 管理员、创始人原有下级规则，矩阵准则、本人及有效任务关联权限不变。
- 创建/重新提交是否需审核仍由职位决定，不因组织范围内没有审核人而自动通过。
- 更新正式规格与回归用例；实现和本地验证已完成，MySQL 验证缺口在验证报告中明确记录。

## Capabilities

### New Capabilities
无。

### Modified Capabilities
- `backend--role-permission`：统一组织范围下级定义及审核合同。
- `backend--journal`：逐条查看与下级日志列表遵循新范围。
- `backend--task`：人员级查看、审核及关闭审核同步。
- `frontend--field-task-detail`：审核入口引用新合同。
- `frontend--people-lookup`：人员业务权限灰显与无权点击禁用。

## Impact

另修正 `backend--task-user` 边界说明的审核引用，保留跨部门关联能力。部门/团队/人员目录仍按原查看规则开放。既有评论和标签读取随目标查看权自然收窄，不新增独立权限。用户已审阅当前截图并明确授权创建新分支、提交与 PR；验证详情见 `openspec/changes/archive/2026-11-02-scope-subordinates-to-owned-organizations/evidence/department-tree-permissions-20261102.md`。
