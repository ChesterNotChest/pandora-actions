# Tasks

## 1. 当前响应模型与严格校验

- [x] 1.1 按 design D1 删除 `HistoryTask` 与 `HistoryDetail` 对 `disabled` 的必需校验及 `HistoryTask.disabled` getter，保留其余模型检查；实现并运行 `task_history_repository_map_test.dart` 中两项模型字段测试。对应 test-plan：`frontend--admin-task-history` →「任务历史响应校验保持严格」→「列表模型必需字段非法」「快照模型必需字段非法」，区分模型 Map 与生成客户端边界。
- [x] 1.2 建立脱敏的当前列表/详情响应 fixture，经真实生成客户端、`BackendApi` 和 `BackendTaskHistoryRepository` 验证解析；实现并运行 `backend_task_history_repository_test.dart` 中的列表/详情成功及缺失字段测试。对应 `frontend--admin-task-history` →「任务历史按现行任务字段解析」→「列表响应不含删除标记」「快照响应不含删除标记」，以及「任务历史响应校验保持严格」→「列表模型必需字段非法」「快照模型必需字段非法」。不改生成器、默认处理或服务端 DTO。

## 2. 历史页面展示与真实响应回归

- [x] 2.1 按 design D2 删除列表“已删除”分支和详情“版本当时是否已删除”行，更新 `task_history_preview_test.dart` 的旧 fixture；实现并运行 `task_history_real_payload_test.dart` 的列表、详情和已完成展示用例。对应 `frontend--admin-task-history` →「任务历史按现行任务字段解析」→「列表响应不含删除标记」「快照响应不含删除标记」「完成状态不推断删除」；列表显示状态与版本数，详情才显示完成时间。
- [x] 2.2 实现并运行真实响应链的列表缺 `status`、详情缺 `startTime` 的失败与重试用例，保留原异步选择及恢复交互；运行现有 `task_history_behavior_test.dart`，并执行 `flutter analyze --no-pub`。对应 `frontend--admin-task-history` →「任务历史响应校验保持严格」→「列表模型必需字段非法」「快照模型必需字段非法」，按 test-plan 的 `Coverage note` 区分生成器默认值和模型检查，不添加额外 JSON 校验层。

## Workflow follow-up

- 实现后使用官方 verify；验证通过后按官方 sync/archive 流程同步此独立 change，并维护相应主规格 test-plan 映射。
