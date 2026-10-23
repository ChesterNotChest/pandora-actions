## Why
用户确认下级日志需要实际的人员和日期筛选，同时确认管理员默认可见范围、现有日志权限矩阵、Web 全职位登录及任务导航退役规则。完成后需归档五项问题。

## What Changes
- 下级日志增加创建人姓名/账号字面筛选与起止日期，缺省最近十个业务日，始终排除本人，日期倒序后按 id 兜底。
- 后端分页及 count 使用同一授权、人员、日期谓词，前端切换条件后作废旧响应。
- 清理仍排除员工的遗留 Web 准入辅助判断，保持业务服务按权限矩阵授权。
- 保持目标分组及隐藏任务导航，归档已确认问题。

## Capabilities
### Modified Capabilities
- `backend--journal`: 下级列表筛选。
- `frontend--field-journal`: 下级列表筛选控件。
- `backend--role-permission`: 全职位 Web 准入与服务权限分离。

## Impact
新增可选 creatorKeyword 参数，保留已有 start/end；更新 OpenAPI 并重新生成客户端。无权限矩阵或数据库结构修改。
