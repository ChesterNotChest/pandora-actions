# Test Plan

## frontend--admin-task-history

### Requirement: 任务历史按现行任务字段解析

#### Scenario: 列表响应不含删除标记

- Test/check:
  - [X] pandora_actions/test/api_admin/task_history/backend_task_history_repository_test.dart::currentListPayloadWithoutDisabledParses
  - [X] pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart::realListPayloadWithoutDisabledRendersTaskStatus
- Assertion scope: 列表 JSON 的键集来自 dev 基线且不含 `disabled`；repository 返回 id/name/status/versionCount；页面副标题显示真实状态与版本数，不出现“已删除”或 malformedResponse 文案。
- Coverage note: fixture 以 dev 真实响应键集为基线；此映射使用生成客户端与实际请求层，不使用 `PreviewHistory` 的旧假模型。

#### Scenario: 快照响应不含删除标记

- Test/check:
  - [X] pandora_actions/test/api_admin/task_history/backend_task_history_repository_test.dart::currentDetailPayloadWithoutDisabledParses
  - [X] pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart::realDetailPayloadWithoutDisabledRendersStatusAndCompletedTime
- Assertion scope: 详情 JSON 的 `version/snapshot/currentToken/canRestore` 解析成功，快照键集不含 `disabled`；页面显示“版本当时状态”、完成时间、关联人与标签，不显示“版本当时是否已删除”。
- Coverage note: 详情使用完整当前响应 fixture；生成客户端解析用例同时检查 `detail`、`completedTime` 的合法 null 值，页面用例检查非空完成时间与关联人、标签。

#### Scenario: 完成状态不推断删除

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart::closedTaskRendersCompletedNotDeleted
- Assertion scope: 任务状态为 `CLOSED` 时，列表副标题只显示“已完成”和版本数；详情显示“版本当时状态”为“已完成”及快照完成时间；列表不断言完成时间；页面不存在“已删除”或独立删除事实。
- Coverage note: 与上一场景共用真实响应 fixture 的已完成变体。

### Requirement: 任务历史响应校验保持严格

#### Scenario: 列表模型必需字段非法

- Test/check:
  - [X] pandora_actions/test/admin/features/task_history/task_history_repository_map_test.dart::historyTaskRejectsEachMissingOrWrongTypedRequiredField
  - [X] pandora_actions/test/api_admin/task_history/backend_task_history_repository_test.dart::generatedListMissingStatusOrIdFailsMalformedResponse
  - [X] pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart::malformedListMissingStatusShowsErrorAndRetry
- Assertion scope: 原始 Map 单测逐一移除 `id/name/status/versionCount` 或改错类型，均抛 `AppFailure.kind == malformedResponse`；真实生成链只缺 `status` 或 `id`，repository 抛 malformedResponse；真实链 widget 缺 `status` 时显示 `服务返回的数据无法识别，请联系管理员。` 与 `重试`，不渲染任务项，后端恢复正确响应后重试加载成功。
- Coverage note: Map 单测覆盖全部页面模型字段但绕过生成客户端；真实链只覆盖 `status/id` 缺失，不覆盖生成器错误类型（可能落 `unknown`），也不宣称 raw HTTP 全量 malformed。

#### Scenario: 快照模型必需字段非法

- Test/check:
  - [X] pandora_actions/test/admin/features/task_history/task_history_repository_map_test.dart::historyDetailRejectsEachMissingOrWrongTypedSnapshotField
  - [X] pandora_actions/test/api_admin/task_history/backend_task_history_repository_test.dart::generatedDetailMissingStartTimeOrAllDayFailsMalformedResponse
  - [X] pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart::malformedDetailMissingStartTimeShowsErrorAndRetry
- Assertion scope: 原始 Map 单测逐一移除 `name/status/startTime/endTime/createdTime/allDay/creatorId/assignees/tags` 或改错类型（含 `assignees/tags` 列表与元素类型），并将非空 `detail`/`completedTime` 改错类型，均抛 `AppFailure.kind == malformedResponse`；真实生成链只缺 `startTime` 或 `allDay`，repository 抛 malformedResponse；真实链 widget 缺 `startTime` 时详情列显示 `服务返回的数据无法识别，请联系管理员。` 与 `重试`，不渲染快照，后端恢复正确响应后重试显示详情。
- Coverage note: Map 单测覆盖全部快照字段但绕过生成客户端；真实链不覆盖 `assignees/tags` 缺失（生成器补 `[]`）或任何生成器错误类型（可能落 `unknown`），也不宣称 raw HTTP 全量 malformed。
