## Why

日志与任务界面保持简洁，同时吸收 master 已确认的表合同；取消 AI 日志条拆解，但恢复手动任务引用，统计保留位置且口径待定。

## What Changes

- 保留日志/任务翻转、当天日志编辑与全部历史只读阅读；手动 @任务引用保留，不生成衍生日志条。
- 服务端按东八区写入时日期限制历史修改，原文先保存，报告失败不回滚。
- 任务列表保持名称与详情的紧凑展示，独立详情页呈现四状态与待定进度。
- 进度、活跃度热力图和工作量保留展示位置，未确定口径时明确标注待定，不伪造值。
- 权限及报告生成分别统一到 backend--role-permission、backend--ai-report；已有日志条数据停用保留。

## Capabilities

### New Capabilities

- `frontend--field-task-detail`: 完整任务详情、真实四状态及待定进度。

### Modified Capabilities

- `frontend--field-journal`: 以上确认行为及相应依赖清理。
- `frontend--field-task`: 以上确认行为及相应依赖清理。
- `frontend--field-navigation`: 以上确认行为及相应依赖清理。
- `backend--journal`: 以上确认行为及相应依赖清理。
- `backend--ai-report`: 以上确认行为及相应依赖清理。
- `backend--task`: 以上确认行为及相应依赖清理。
- `frontend--field-profile`: 以上确认行为及相应依赖清理。
- `backend--role-permission`: 以上确认行为及相应依赖清理。
- `backend--journal-piece`: 以上确认行为及相应依赖清理。

## Impact

本次对齐不实现代码或数据库，不删除历史数据。完整四状态和审核业务由 backend--task 承载；退休 backend--journal-piece 不恢复日志条。台账正文仅见 QUESTIONS.md。
