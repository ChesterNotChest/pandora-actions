## Why

Web 现有系统日志只有有界脱敏审计快照，不能查看完整任务版本或安全恢复。管理员需要独立三列任务历史，系统日志保持现状。

## What Changes

- 从功能启用后的成功任务操作记录完整版本，不补造过去版本。
- 仅管理员可查看和恢复，三列为任务、时间线、版本详情。
- 恢复生成新版本，关联人和标签分别默认不勾选；失效项阻止整次恢复。
- 恢复校验当前内容令牌，复用业务授权、状态和审核规则，同事务追加版本、通知及恢复审计。

## Capabilities

### New Capabilities
- `backend--task-history`: 完整版本、管理员读取及原子恢复。
- `frontend--admin-task-history`: 三列浏览、分页和恢复确认。

### Modified Capabilities
- `frontend--admin-shell`: 仅管理员可见的任务历史导航。

## Impact

新增版本表、生成式 API 及 Web 页面；系统日志查询、统计和旧数据不变。已有 feat-task-review-and-people-tree 分支未合入 dev，本变更独立基于 dev，恢复沿用共享任务审核接缝。用户后续已要求运行测试并修复问题；仍不提交或推送。
