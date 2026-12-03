# Design

## Context

管理端任务历史页面当前在任务列表读取阶段失败，用户看到统一的响应损坏提示。故障不是网络、权限或服务端 5xx，而是前端仍在消费一个已退役字段。

### 故障链（静态可判定）

1. 服务端 `pandora_server/src/com/pandora/server/requests/TaskHistoryDtos.java:15-20` 的 `TaskHistorySnapshot` 与 `TaskHistoryTask` 均不含 `disabled`；`TaskHistoryOperations.java:80-98` 构造列表时只写 id/name/status/versionCount/lastChangedAt/lastChangedBy。
2. 当前 OpenAPI `pandora_actions/openapi/openapi.json:3841-3938` 与生成客户端 `pandora_actions/lib/core/api/generated/openapi.swagger.dart:20880-20935,21172-21200` 同样不含 `disabled`。
3. 生成客户端响应经 `BackendApi.invoke` 的 `toJson()` → 普通 JSON 转换（`backend_api.dart:165-178,558-588`）返回给适配器。
4. `BackendTaskHistoryRepository._page/_detail`（`backend_task_history_repository.dart:21-47`）用返回 JSON 构造 `HistoryTask` / `HistoryDetail`。
5. `HistoryTask` 在 `task_history_repository.dart:15-19` 要求 `data['disabled'] is! bool`；`HistoryDetail` 在 `:67-70` 要求 `snapshot['disabled'] is! bool`。真实 JSON 缺该键，构造函数抛 `AppFailure.malformedResponse()`，`_page` 再统一转成 malformedResponse。
6. `admin_task_history_page.dart:109-116` 捕获失败并把列表列切成错误态；页面因此停在“服务返回的数据无法识别”，不会加载任务、版本或详情。即使只修列表，`_detail` 仍会在快照阶段以同一原因失败。
7. 页面还把该字段用于展示：`admin_task_history_page.dart:388` 用 `task.disabled ? '已删除' : _status(task.status)`，`:524-525` 显示“版本当时是否已删除”。这两处与正式规格冲突：`backend--task/spec.md:796,1048` 明确任务独立删除退役、逻辑删除等同进入已完成；`frontend--field-task-detail/spec.md:441` 也明确前端任务模型不得声明或读取任务 `disabled` 决定可见性。

### 证据：真实 dev API（业务数据只读）

- 时间：2026-12-03（Asia/Shanghai）。
- 鉴权：复用 dev 既有管理员登录/部署凭据；未记录、未输出令牌或密码；业务数据读取只执行 GET，未部署、未修改任务/历史/组织/配置等业务数据。需要如实披露的副作用：登录本身是既有鉴权 POST，会由服务端按既有机制持久化一条 `auth_session` 会话记录；本次未再删除或改写该行，也未执行任何业务写入。若把会话持久化也严格计入“数据库只读”，这是本证据采集的唯一副作用，验收时应知悉。
- 端点与结果：

| 端点 | 结果 |
|---|---|
| `GET /api/admin/task-history?page=0&size=20` | HTTP 200，`success=true`，`data.total=25`；首项键恰为 `id,lastChangedAt,lastChangedBy,name,status,versionCount`，无 `disabled` |
| `GET /api/admin/task-history/{taskId}/versions?page=0&size=20` | HTTP 200，`success=true`，该任务 3 个版本；版本键含 `id,taskId,version,recordedAt,actorId,actorName,action,sourceVersionId,summary` |
| `GET /api/admin/task-history/{taskId}/versions/{versionId}` | HTTP 200，`success=true`；快照键为 `allDay,assignees,completedTime,createdTime,creatorId,creatorName,departmentId,detail,endTime,name,ownershipKnown,responsibleUserId,startTime,status,tags`，无 `disabled` |

- 未做浏览器级 UI 复现；上述响应形状与第 4-6 步的代码路径已足以确定性复现 malformedResponse。apply 阶段用真实响应链 widget 测试补齐页面级回归。
- dev `/actuator/info` 为空，未能确认其部署提交号；该事实不影响静态证据，且 dev 响应与当前源码/生成契约一致。

### 证据：静态

| 位置 | 事实 |
|---|---|
| `TaskHistoryDtos.java:15-20` | 服务端 DTO 无 `disabled` |
| `openapi.json:3841-3938`；`openapi.swagger.dart:20880-20935,21172-21200` | 契约与生成客户端无 `disabled` |
| `task_history_repository.dart:15-19,67-70` | 前端仍把 `disabled` 当必需 bool |
| `admin_task_history_page.dart:388,524-525` | 页面仍展示“已删除”/“版本当时是否已删除” |
| `task_history_preview_test.dart:14-35,83` | 现有测试直接构造带 `disabled` 的假模型 |
| commit `7eba21f3` | 后端 DTO 删除 `disabled`，但该提交未改 `pandora_actions`；前端与生成契约随后未同步 |
| `TaskHistoryMysqlTest` / `TaskVersionCodecTest` | 覆盖服务端版本记录与编解码，不覆盖前端消费 |

## Goals / Non-Goals

**Goals:**

- 让任务历史列表和详情按当前真实响应字段恢复加载，消除 malformedResponse。
- 删除已退役的“已删除”展示：列表以状态与版本数为事实，详情以版本当时状态与完成时间为事实；已完成只显示“已完成”。
- 保留并验证其余严格校验，不把契约漂移变成默认值或静默兜底。
- 用真实响应形状穿透生成客户端、repository 和 widget，补上旧测试缺失的契约层。

**Non-Goals:**

- 不修改服务端 DTO、服务、OpenAPI、生成客户端或数据库；服务端当前合同是正确的。
- 不新增 `disabled`、不把 `status == CLOSED` 映射成“已删除”、不增加兼容分支或默认 `false`。
- 不新增快照字段展示，也不改变现有快照字段的展示合同；本次只移除已退役字段的解析与“已删除”展示。
- 不实现 UUID 计划；当前任务/版本 ID 仍按 long 处理，`int.parse(taskId/versionId)` 本次不动。

## Decisions

### D1 只移除已退役字段的校验，保留其余严格校验

在 `HistoryTask` 构造函数删除 `data['disabled'] is! bool`，在 `HistoryDetail` 构造函数删除 `snapshot['disabled'] is! bool`；`id/name/status/versionCount`、时间、`allDay`、`creatorId`、`completedTime`、`assignees/tags` 的现有 Map 模型检查全部保留。

严格校验边界是页面 Map 模型收到的字段，不是原始 HTTP JSON 全量守卫。生成客户端已有 `assignees/tags` 缺失补 `[]`，且在 `fromJson` 抛出的错误类型可能落 `FailureKind.unknown` 的既有行为；本变更不新增 JSON 校验层、不改 `BackendApi`、不改生成器或默认处理，也不把这些情况宣称为真实链的 malformedResponse。真实生成链只回归生成器不会默认补齐的 `status/id/startTime/allDay` 等缺失字段。

- 不选择“服务端补回 `disabled`”：正式规格已退役该字段，补回会恢复已删除任务概念，并与 `backend--task`、`frontend--field-task-detail` 冲突。
- 不选择“缺字段时默认 false”：这会关闭检查容错，无法区分真实缺字段、错误响应与合法缺省。
- 不选择“把 `CLOSED` 映射为已删除”：已完成不等于曾发生独立删除；该映射会制造错误业务事实。

### D2 状态与完成时间是唯一可见事实

`_taskPane()` 的副标题只使用 `_status(task.status)`，显示状态与版本数，不再出现“已删除”分支；列表 `TaskHistoryTask` 没有完成时间字段，因此列表不显示完成时间。`_detailPane()` 删除“版本当时是否已删除”行；已有的“版本当时状态”“完成时间”继续显示。这样已完成任务在列表显示“已完成”与版本数，在详情显示“已完成”与完成时间，而不是“已删除”。

### D3 回归测试分层：原始 Map 与真实响应链

回归分两层，不能互相冒充：

- `pandora_actions/test/admin/features/task_history/task_history_repository_map_test.dart`：直接构造 `HistoryTask` / `HistoryDetail` 的原始 Map，逐一覆盖每个当前必需字段缺失与错误类型，断言 `malformedResponse`。该层绕过生成客户端，不冒充真实链。
- `pandora_actions/test/api_admin/task_history/backend_task_history_repository_test.dart`：真实生成客户端 → repository。只覆盖当前正确载荷，以及生成器不会默认补齐的缺失字段：列表 `status/id`，详情 `startTime/allDay`。不覆盖 `assignees/tags` 缺失（生成器补 `[]`），也不覆盖生成器 `fromJson` 的错误类型（可能落 `unknown`）。
- `pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart`：真实生成客户端 → repository → 页面；含当前载荷、已完成、缺 `status` 的列表失败重试、缺 `startTime` 的详情失败重试。
- `pandora_actions/test/fixtures/task_history/list_current.json`、`detail_current.json`：从 dev 响应捕获并脱敏；测试断言列表项与快照键集不含 `disabled`。
- `pandora_actions/test/admin/ui_audit/task_history_preview_test.dart`：仅移除旧 `disabled` fixture，继续承担截图/交互假数据，不冒充契约测试。

### D4 保留 long ID，不预实现 UUID

当前 `TaskHistoryDtos` 仍是 `long`，repository 仍 `int.parse(taskId/versionId)`。本次测试使用数字 ID（如 128/502）并明确注释这是当前合同；UUID change 以后统一改 DTO、生成客户端、repository 和测试，不在本 change 预设 String/parse 逻辑。

### D5 权限与状态逻辑不改

服务端 `TaskHistoryOperations.administrator` 仍要求当前有效管理员；页面绑定 `admin_page_bindings.dart:404-421` 仍按管理员会话事实裁剪。不新增权限旁路、不把“已完成”当成删除、不改变 `canRestore` 计算。

## Change Scope

| 文件 | 位置／方法 | 改动 |
|---|---|---|
| `pandora_actions/lib/admin/features/task_history/task_history_repository.dart` | `HistoryTask` 构造函数 | 删除 `data['disabled'] is! bool` |
| 同上 | `HistoryTask` getter | 删除 `bool get disabled` |
| 同上 | `HistoryDetail` 构造函数 | 删除 `snapshot['disabled'] is! bool` |
| `pandora_actions/lib/admin/pages/admin_task_history_page.dart` | `_taskPane()` 列表副标题 | `task.disabled ? '已删除' : _status(task.status)` → `_status(task.status)` |
| 同上 | `_detailPane()` | 删除 `_line('版本当时是否已删除', ...)` |
| `pandora_actions/test/admin/ui_audit/task_history_preview_test.dart` | 三条 `HistoryTask` 与详情快照 | 删除 `'disabled'` fixture |
| `pandora_actions/test/admin/features/task_history/task_history_repository_map_test.dart` | 新增 | 原始 Map 模型全字段缺失／错型严格拒绝 |
| `pandora_actions/test/api_admin/task_history/backend_task_history_repository_test.dart` | 新增 | 真实生成客户端；当前载荷与不默认补齐的 `status/id/startTime/allDay` 缺失 |
| `pandora_actions/test/admin/ui_audit/task_history_real_payload_test.dart` | 新增 | 生成客户端 → repository → 页面；当前载荷、已完成、缺 `status`/`startTime` 的失败重试 |
| `pandora_actions/test/fixtures/task_history/*.json` | 新增 | dev 响应形状的脱敏 fixture |

不改：`pandora_server`、`pandora_actions/openapi`、`lib/core/api/generated`、`BackendApi`、生成器默认处理、主 specs、`pubspec.lock`、其他 change、数据库、部署。

## 旧测试为什么没拦住

- `task_history_preview_test.dart` 的 `PreviewHistory` 直接 `HistoryTask({... 'disabled': false ...})`，详情也直接放 `'disabled': false`；它绕过了 `BackendTaskHistoryRepository`、`BackendApi` 和生成客户端，所以假数据里永远有该字段。
- `task_history_behavior_test.dart` 的 `ControlledHistory extends PreviewHistory`，只替换异步时序和错误，不替换响应形状；本次实际运行该文件 10 项全部通过，说明这些测试对真实契约漂移完全不敏感。
- 服务端 `TaskHistoryMysqlTest`/`TaskVersionCodecTest` 只证明服务端记录和编解码；没有任务历史 API 契约测试，也没有前端 repository/widget 的真实 JSON 测试。
- 因此旧测试既不能发现“服务端已删字段”，也不能发现“页面仍展示已删除”；它们只验证了基于旧假模型的交互。

## Test Strategy

实施后运行（不新增脚本/CI）：

```powershell
cd pandora_actions
flutter test --no-pub test/admin/features/task_history/task_history_repository_map_test.dart
flutter test --no-pub test/api_admin/task_history/backend_task_history_repository_test.dart
flutter test --no-pub test/admin/ui_audit/task_history_real_payload_test.dart
flutter test --no-pub test/admin/ui_audit/task_history_behavior_test.dart
flutter analyze --no-pub
```

`flutter analyze --no-pub` 只做当前 package 的静态检查，不带位置参数，也不作为测试映射行。

回归用例（名称与 test-plan 对应）：

1. `task_history_repository_map_test.dart::historyTaskRejectsEachMissingOrWrongTypedRequiredField`：原始 Map 逐一删除 `id/name/status/versionCount` 或改错类型，均抛 `AppFailure.kind == malformedResponse`；该层绕过生成客户端。
2. 同文件 `historyDetailRejectsEachMissingOrWrongTypedSnapshotField`：原始 Map 逐一删除 `name/status/startTime/endTime/createdTime/allDay/creatorId/assignees/tags` 或改错类型（含 `assignees/tags` 列表类型与元素 `id/name` 类型），并将非空 `detail`/`completedTime` 改错类型，均抛 malformedResponse；同样绕过生成客户端。
3. `backend_task_history_repository_test.dart::currentListPayloadWithoutDisabledParses`：真实生成客户端传入当前列表 JSON，解析成功且键集与 dev 基线一致。
4. 同文件 `currentDetailPayloadWithoutDisabledParses`：真实生成客户端传入当前详情 JSON，`version/snapshot/currentToken/canRestore` 解析成功。
5. 同文件 `generatedListMissingStatusOrIdFailsMalformedResponse`：真实生成客户端缺 `status` 或 `id`（生成器不默认补齐）时，repository 抛 malformedResponse。
6. 同文件 `generatedDetailMissingStartTimeOrAllDayFailsMalformedResponse`：真实生成客户端缺 `startTime` 或 `allDay` 时，repository 抛 malformedResponse。
7. `task_history_real_payload_test.dart::realListPayloadWithoutDisabledRendersTaskStatus`：列表显示真实状态与版本数，不显示“已删除”或响应损坏。
8. 同文件 `realDetailPayloadWithoutDisabledRendersStatusAndCompletedTime`：详情显示“版本当时状态”、完成时间、关联人/标签，不显示“版本当时是否已删除”。
9. 同文件 `closedTaskRendersCompletedNotDeleted`：`CLOSED` 时列表只显示“已完成”与版本数，详情显示“已完成”与完成时间；不显示“已删除”，列表不断言完成时间。
10. 同文件 `malformedListMissingStatusShowsErrorAndRetry`：真实生成客户端链路缺 `status`，页面显示 malformedResponse 文案与重试；后端恢复正确响应后点击重试，列表成功加载。
11. 同文件 `malformedDetailMissingStartTimeShowsErrorAndRetry`：真实生成客户端链路缺 `startTime`，详情列显示 malformedResponse 文案与重试且不渲染快照；后端恢复正确响应后点击重试，详情成功加载。

`assignees/tags` 缺失会被生成器补 `[]`；生成器抛出的错误类型可能在 `BackendApi` 落 `unknown`。真实链不覆盖这些情况，也不宣称 raw HTTP 全量 malformed。全字段严格拒绝只由原始 Map 单测证明。

## 其他字段／权限／状态核对

- 字段：除 `disabled` 外，列表响应键与 `HistoryTask` 所需字段一一对应；详情快照键与 `HistoryDetail` 所需字段一一对应；`HistoryVersion` 的 `id/version/actorName/summary/recordedAt` 均存在。未发现第二个阻塞解析的字段。
- 严格校验边界：原始 Map 单测覆盖全部页面模型必需字段；真实生成链只覆盖生成器不默认补齐的 `status/id/startTime/allDay`。`assignees/tags` 缺失补 `[]`；生成器抛出的错误类型可能落 `unknown`，均不宣称为 raw HTTP 全量 malformed。
- 权限：服务端仍只允许当前有效管理员；页面仍按管理员会话裁剪；本次不改权限判断，不新增旁路。真实 API 调用使用现有管理员鉴权，未尝试非管理员绕过。
- 状态：`TaskStatus.tryParse` 覆盖 `PENDING_REVIEW/REJECTED/IN_PROGRESS/CLOSED/TO_BE_CLOSED`；`CLOSED` 显示“已完成”。逻辑删除等同已完成，因此不引入“已删除”状态。
- 展示：本次不新增快照字段展示，也不改变现有快照字段的展示合同；解析修复只移除已退役字段及其“已删除”文案。

## Risks / Trade-offs

- 删除 `disabled` getter 可能暴露其他引用；全仓搜索显示仅页面使用，编译/分析会兜底。
- 真实链受生成器默认值与错误分类限制：`assignees/tags` 缺失会补 `[]`，生成器抛出的错误类型可能落 `unknown`。Map 单测与真实链必须分层报告，不能把 Map 单测冒充 wire 证据。
- fixture 可能随服务端字段演进漂移；测试显式断言键集，变更时必须人工更新，不静默放宽。
- dev 部署提交号未确认；响应形状与当前静态合同一致，apply 阶段的本地真实链路测试不依赖 dev 可用性。
- 真实链路 widget 测试比纯假模型慢，但能防止本次同类契约漂移；只运行现有测试与新增定向测试，不新增 CI。

## Open Facts / 未决事实

- 本次 dev 证据采集通过既有管理员登录读取 API，服务端因此签发并持久化了一条 `auth_session` 会话记录；任务/历史/组织/配置等业务数据未改，也未清理该会话行。若严格按“数据库零写入”验收，这是唯一需要披露的副作用。
- dev 的 `/actuator/info` 为空，无法确认其部署提交号；本报告不声称线上版本等于当前 HEAD。
- 未做浏览器级 UI 复现；线上证据是 API 响应，页面失败链由代码路径确定。apply 后以真实响应链 widget 测试验证页面。
- UUID 变更尚未实现；其计划会改变任务/版本 ID 类型与 `int.parse`，本 change 不预实现、不写相关兼容。
