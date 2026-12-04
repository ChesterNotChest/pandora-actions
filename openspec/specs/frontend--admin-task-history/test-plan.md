# frontend--admin-task-history Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 三列任务历史与可恢复版本

#### Scenario: 选择任务和版本

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::三列等宽且空选择无提示，选任务不自动选版本
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::任务切换后旧时间线响应不可覆盖新任务
- Assertion scope: 三列等宽、初始留白、不自动选版；旧任务响应不覆盖新任务。
- Coverage note: 真实版本空态以及窄屏、服务端分页和元数据完整阅读未由这些断言完整覆盖。

#### Scenario: 详情在途切换任务

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::详情在途切换任务，旧响应不留下加载或覆盖未选版本的空白
- Assertion scope: 旧详情迟到不能覆盖 B，B 未选版本无加载、无恢复动作；选版后可恢复。
- Coverage note: 未直接断言旧错误分支，另有搜索迟到失败用例。

#### Scenario: 详情失败后重置搜索

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::详情失败后搜索清除错误和无效重试目标
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::搜索作废在途详情，迟到失败不恢复错误或加载
- Assertion scope: 旧错误/重试/加载清除，迟到失败不恢复；未选版本无旧版本。

### Requirement: 明确确认恢复选项及结果

#### Scenario: 确认及取消

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::取消不请求，默认不恢复关系，勾选项独立传递
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复失败保留上下文，不显示成功，允许刷新重试
- Assertion scope: 取消不请求，选项默认 false 且独立传递；失败保留上下文、无成功提示。
- Coverage note: 成功来源关系、刷新令牌的完整断言未确认，保留缺口。

#### Scenario: 恢复期间列表重试互斥

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::列表刷新失败后恢复在途禁用重试，${fails ? '失败' : '成功'}后释放交互
- Assertion scope: 循环 fails=false/true 生成成功与失败两例；首次恢复后列表失败保留详情，再次延迟恢复时任务重试禁用、点击不增加 tasks 读取、恢复提交次数为2、搜索禁用；请求结束搜索/重试启用，失败时恢复按钮可再用，成功时显示 V3；随后重试可恢复列表。
- Coverage note: 未构造版本/详情错误态与恢复请求并存的真实交互；选择失效后 finally 释放的防御分支、成功来源关系及真实端到端仍无直接运行断言。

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
