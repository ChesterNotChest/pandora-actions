# Proposal

## Why

管理端 Web 打开任务历史时，任务列表读取即失败并显示“服务返回的数据无法识别”。服务端任务历史 DTO、OpenAPI 与重新生成的客户端已不再返回 `disabled`，但前端仍把该字段当作任务列表和版本快照的必需布尔值，于是真实响应在进入页面模型时被误判为损坏。`disabled` 所代表的独立任务删除概念已按正式规格退役：任务逻辑删除等同进入已完成，不能通过补字段恢复“已删除任务”概念，也不能靠关闭校验把契约漂移伪装成正常。

## What Changes

- 任务历史列表模型不再要求已退役的 `disabled` 字段；版本快照模型不再要求 `disabled`。页面 Map 模型对名称、状态、标识、版本数、时间、创建者、关联人与标签等当前必需字段及其类型校验全部保留。
- 移除 `HistoryTask.disabled` 及页面上的“已删除”“版本当时是否已删除”表达；列表显示服务端返回的真实任务状态与版本数，详情显示版本当时状态、完成时间等当前快照事实。
- 新增两层回归：原始 Map 模型覆盖全部当前必需字段缺失／错误类型 → `malformedResponse`；真实生成客户端 → repository → widget 只覆盖 `status/id/startTime/allDay` 等生成器不会默认补齐的缺失字段，验证失败与重试恢复。不把生成器默认补齐 `assignees/tags` 或错误类型映射扩大为 raw HTTP 全量保证。
- 更新现有任务历史假 fixture，移除已退役字段，避免测试继续用假数据掩盖真实契约。
- 不修改服务端 DTO、OpenAPI、生成客户端、主规格、数据库、部署或 UUID 计划；本变更只修复前端响应解析与展示。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `frontend--admin-task-history`: 明确任务历史按服务端当前字段解析；已退役的任务删除标记不是必需字段，也不能由完成状态反推或显示“已删除”；页面模型对当前必需字段保持严格校验，真实生成链只覆盖不会默认补齐的缺失字段，不扩大 raw HTTP 保证。

## Impact

- `pandora_actions/lib/admin/features/task_history/task_history_repository.dart`
- `pandora_actions/lib/admin/pages/admin_task_history_page.dart`
- `pandora_actions/test/admin/ui_audit/task_history_preview_test.dart` 及新增的任务历史适配器／真实响应链测试与 fixture
- 不改 `pandora_server`、`pandora_actions/openapi`、生成客户端、主 specs、其他 change、锁文件、数据库；不提交、不部署。
