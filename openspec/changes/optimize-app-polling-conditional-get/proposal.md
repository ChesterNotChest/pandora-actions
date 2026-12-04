# Proposal

## Why

员工端当前唯一真实的周期网络读取是月视图每 15 秒的完整 `GET /api/tasks`；新增后台通知轮询后，相同的通知列表还会被反复完整读取。数据未变化时仍传输完整正文，浪费响应传输和客户端解析。本变更主要为**实际轮询**接入条件 GET；完整响应后置哈希仍会执行原查询和服务端序列化，不承诺减少这两项成本。普通 GET、主动刷新和首次读取不发送条件头，但完整读取成功后会更新同一查询缓存。

## What Changes

- 新增跨两端共享的条件读取合同：服务端在完成鉴权、权限、过滤、排序、分页之后，对完整成功响应计算强 `ETag` 并返回 `Cache-Control: private, no-cache`；`If-None-Match` 命中同一表示时返回 304 且无正文。`401/403` 先鉴权失败，不返回 304；不新增 `maxUpdated`、数据库派生列或迁移。
- 客户端新增按“账号 + 会话 + 端点 + 查询条件 + 分页”隔离的有界缓存：只有存在对应缓存时才发送 `If-None-Match`；304 必须复用缓存且不改写界面，200 必须用完整响应替换缓存与当前数据；缓存不得跨账号、跨会话或跨查询/分页复用。
- 401/403 停止轮询并清空缓存：401 仍按既有会话失效处理，403 只停止并清除本缓存、不登出；TLS 无响应、超时和其他网络失败不得清会话，也不得把失败伪装成 304 或空结果。304 而本地无缓存时按普通 GET 重试一次，仍 304 则如实失败。
- 月视图 15 秒定时器改为条件读取；进入/返回月视图、下拉刷新、重试和首次读取仍走普通完整 GET。条件读取只覆盖轮询路径，不扩大到所有 GET。
- 新增后台通知轮询复用同一条件读取、同一 `BackendApi` 传输、TLS 信任与身份生命周期；不新建第二套 HTTP/缓存，不建 FCM/WebSocket/投递表，不做历史补投。
- OpenAPI 为参与轮询的读取补上 `If-None-Match` 请求头并重新生成客户端；不手写端点，不手工维护生成物。仅规划，不写实现、不提交、不推送、不切分支、不修改主规格、`QUESTIONS.md` 或 `pubspec.lock`。

## Capabilities

### New Capabilities

- `standard--conditional-read`: APP 实际轮询的服务端 ETag/304 与客户端条件缓存合同，包括鉴权顺序、缓存隔离、304/200/401/403/网络失败的收束。

### Modified Capabilities

- `frontend--field-calendar`: 月视图 15 秒轮询增加“条件读取”要求；普通进入/返回/下拉刷新与既有静默更新行为不变。

## Impact

- 服务端：`TaskController`、`NotificationController`、新增条件响应过滤器、OpenAPI 注解与导出快照；无数据库表/列/迁移，不改通知收件关系与任务权限事实。
- Flutter：`core/api/backend_api.dart`、新增条件缓存/响应处理文件、`calendar_api_repository.dart`、`calendar_repository.dart`、`calendar_controller.dart`、`field_calendar_page.dart`；后台通知轮询复用同一能力。
- 契约：`pandora_actions/openapi/openapi.json`、生成的 `openapi.swagger*.dart` 需随服务端契约重新生成；不修改 `pubspec.lock`。
- 测试：服务端 ETag/304/鉴权顺序/影响完整授权表示的变化，Flutter 缓存隔离/304 命中/200 替换/401/403/TLS/超时、月视图定时器与主动刷新分流、后台轮询复用。
- 不涉及：所有 GET 一律缓存、`maxUpdated` 时间戳、DB 派生字段、数据库兼容逻辑、FCM/WebSocket/投递表、历史补投、Web 端轮询、无关截图/备份/检查器/运维。
