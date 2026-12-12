# Proposal

## Why

员工需要调整标签显示顺序，待审核任务须冻结新增交接，前台通知需要及时更新。

## What Changes

- 任务和日志支持拖动已选标签。
- 待审核任务禁止新增交接请求。
- Android 前台每分钟及恢复时检查通知，保留后台 WorkManager。

## Capabilities

### Modified Capabilities

- `backend--tag-target`：持久化手动顺序。
- `backend--task`：交接申请状态限制。
- `frontend--field-task-detail`：任务拖动和交接入口。
- `frontend--field-journal`：日志拖动。
- `frontend--field-background-notifications`：前台通知检查。

## Impact

员工端、标签关系接口、交接服务和自动化测试。
