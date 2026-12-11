# Design

## Context

当前员工端唯一真实的周期网络读取是 `field_calendar_page.dart` 的月视图 15 秒 `Timer.periodic`，它调用 `CalendarController.refresh()`，最终由 `CalendarApiRepository.readTasks()` 对 `GET /api/tasks` 做多页读取。进入/返回、下拉刷新和重试也复用同一 `refresh()`，因此不能把 `refresh()` 整体改成条件请求。通知铃铛 `NotificationBell` 只在可见性、恢复前台和返回时刷新，不是轮询；新增的后台通知轮询（另一变更）也必须复用本设计，而不是另建 HTTP 栈。

服务端已存在 `NotificationConditionalGetFilter`，它在通知列表完整响应生成后计算 ETag；本次需复用并调整这条路径，使稳定轮询可以提前结束，同时覆盖任务列表。`BackendApi` 通过生成的 Chopper 客户端调用端点，`invoke()` 会解包 `ApiResponse.data`，并区分 401（触发会话失效）与 403（不清会话）；网络/TLS/超时只映射失败。本变更的客户端条件读取不依赖 Android 专有 API，只限制在员工端原生 APP 的实际轮询路径。Web 继续使用普通 GET。

本设计保持通知收件关系、任务权限业务规则和推送模型；服务端在完整读取之前增加可靠的变更判定。**无变化的条件轮询在认证、必要的当前权限校验和轻量修订检查后直接返回 304，跳过列表查询、关联组装、排序分页和 JSON 序列化；首次读取或相关变化后才计算完整结果。**

## Goals / Non-Goals

**Goals:**

- 服务端对 `GET /api/tasks` 与 `GET /api/notifications` 先认证及校验当前访问资格，再检查授权查询的修订依赖；有效表示命中时提前返回 304，首次读取或相关变化后才执行完整查询并生成强 ETag。
- 客户端缓存按账号/会话/端点/查询/分页隔离；只有实际轮询且有缓存时发送 `If-None-Match`，304 复用缓存，200 完整替换。
- 月视图 15 秒定时器使用条件读取；进入/返回、下拉刷新、重试、首次读取仍为普通 GET，但完整读取必须用同代次更新同一查询缓存，防止旧 304 回放。
- 同一查询的定时轮询与主动刷新同时发生时，保留主动刷新意图，不因合并吞掉完整读取。
- 后台通知轮询复用同一 `BackendApi`、TLS 信任、条件缓存与 401/403 语义；身份刷新所有权不由本变更决定。
- 使用最小的事务性修订元数据覆盖数据与权限变化，不以任务 `updatedAt` 判定全部变化；无 FCM/WebSocket/投递表、无历史补投。

**Non-Goals:**

- 不给所有 GET 自动加 ETag，不改变普通读取的请求/响应形状。
- 不把 304 当空成功，不跨账号/查询/分页复用缓存，不用客户端缓存替代服务端权限判断。
- 不实现后台 Android 前台服务、通知权限或系统通知内容；后台会话刷新与跨 isolate 身份所有权交由 `add-android-background-notifications` 的最终设计明确。
- 不解决 HTTP 共享代理缓存、CDN、离线持久缓存或跨进程缓存。

## Decisions

### D1：服务端先校验修订依赖，未变化提前返回 304

条件读取仅接入以下两个列表端点，复用既有通知条件响应能力并扩展到任务，不并存两套通知过滤器：

- 方法为 `GET`；
- 路径精确为 `/api/tasks` 或 `/api/notifications`（不含 `/api/notifications/unread-count`，该端点不是轮询路径）；
- 成功读取；401/403/5xx 不生成可复用 ETag，也不返回 304。

**变更判定与写入接线：**

- 使用最小的共享修订表，按 `tasks`、`notifications`、`authorization` 三个 scope 保存单调递增的修订号。相关实际写入与对应修订号递增必须在同一数据库事务内完成；事务回滚一起回滚。迁移只初始化修订元数据，不迁移或兼容旧业务数据，不引入额外缓存服务。
- 任务表示依赖 `tasks + authorization`；通知表示依赖 `notifications + tasks + authorization`。这是允许较粗失效的依赖集合：不漏掉影响结果的变化；粗失效后计算出相同正文仍返回原 ETag/304。
- `tasks` 覆盖任务创建、编辑、审核、验收、完成、删除、负责人顺延/交接、任务关联人、标签以及列表返回的其他关联字段变化。`notifications` 覆盖事件与收件关系增删改、标读、个人删除及到期清理。`authorization` 覆盖人员部门/团队移动、离职/复职、负责人任命、组织增删改和角色权限变化；部门删除的派生归档也通过它失效。
- 实现时逐项接入实际仓储写入；同一业务事务内发生多次同 scope 写入可合并为一次递增。当前仓库没有通知到期定时清理入口，故不新增未定义保留期的删除任务；以后新增影响通知表示的清理时必须在其写事务内递增 `notifications`。既有客户关系到期清理不改变任务/通知列表表示。不得只在 APP 控制器入口、某次任务编辑或通知创建处更新修订号，也不得依赖逐任务修改 `updatedAt` 来传播人员权限变化。

**服务端表示索引：**

- 每个进程维护最多 1024 项的 LRU，仅保存 `(修订向量, ETag, 时间有效边界)`，不保存完整任务/通知结果或正文。键为当前认证主体及会话、端点、经校验规范化的完整过滤/排序/分页参数；不同账号、会话和查询不复用索引项。
- 每次请求仍通过既有身份有效性及端点/人员范围权限入口。不得靠旧索引替代当前认证，也不得为走捷径增加管理员旁路。逐任务可见性和通知细筛的旧计算结果只在 `authorization` 等依赖仍有效时才能复用。
- 对现有查询和资格规则中依赖当前时间的条件，登记最近一个可能改变结果的时间边界；到达边界即失效并重新计算。无此依赖时不设边界；不得用任意 TTL 延迟权限或资格变化。
- 经核查当前任务列表、通知收件列表和日志查看范围的查询与资格判断，不含随当前时刻自动变化的条件；本次无需虚构时间边界。索引仍支持边界失效，后续增加时间资格时必须计算并传入真实最近边界。

**请求路径：**

1. 完成认证、必要的当前权限检查及查询参数校验，读取对应 scope 的修订向量。
2. 请求带条件头，索引项的修订向量仍一致、未到时间边界，且 `If-None-Match` 匹配该 ETag 时，直接写 304 和必要响应头，停止后续列表查询与响应生成。此路径不调用任务/通知列表查询、关联组装、排序分页或 JSON 序列化。
3. 首次读取、无索引、依赖变化、时间边界到达或无条件头时，执行既有完整授权查询、过滤、排序、`total` 与分页，按最终响应 UTF-8 字节 SHA-256 生成强 ETag `"<hex>"`。只有这条路径才缓冲/序列化完整正文。
4. 在完整查询的只读事务开始前捕获修订向量，结果生成后从当前已提交视图再次读取修订号，不复用该查询事务的旧快照；前后相同且时间边界仍有效时才登记索引。若期间有并发写入，不把本次结果登记为新修订的有效表示；正常返回本次读取结果，下次请求重新计算，不增加循环重试。
5. 完整计算后的表示改变时返回 200 与新正文、新 ETag；表示相同仍可返回 304。不同查询恰好具有相同正文时允许 ETag 相同，但索引与客户端缓存仍分别隔离。

服务端重启或 LRU 淘汰后按索引未命中执行完整读取。多个实例读取同一数据库中的已提交修订号，各自维护表示索引；某实例发生写入后，其他实例下次轮询也会失效。

200 响应设置：

```text
ETag: "<sha256>"
Cache-Control: private, no-cache
Vary: Authorization
```

若请求的 `If-None-Match` 与当前 ETag 匹配（支持 `*`、`W/` 弱前缀和逗号列表，按弱比较），设置 304、保留相同 ETag 与 Cache-Control，**不写正文**、不设置正文 Content-Length；否则返回 200 完整正文。提前命中路径使用已验证有效的表示索引，完整计算路径使用本次生成的表示。401/403/5xx 的原错误正文和状态不变。

输入边界：空/纯空白 `If-None-Match` 视为未提供；超过 8 KiB 的头不解析、按普通 GET 处理；非法 token 不匹配；`*` 仅在当前成功表示存在时匹配。条件入口复用现有参数解析和权限服务，轻量读取修订元数据，既有完整读取仍在只读事务中执行；GET 不写修订元数据，不补通知关系。

契约改动：`TaskController.list` 与 `NotificationController.page` 增加 `@RequestHeader(value = "If-None-Match", required = false) String ifNoneMatch`（仅用于 OpenAPI 文档，过滤器直接读请求头），并加 304 响应注解。重新导出 `openapi.json` 与生成客户端，使 `apiTasksGet`、`apiNotificationsGet` 接受可选 `ifNoneMatch`。不手写端点。

### D2：客户端用会话/查询代次缓存 + 内嵌 304 转换器

只新增 `pandora_actions/lib/core/api/conditional_read_cache.dart`，把很小的 304 转换器作为 `BackendApi` 内的私有类放在既有 `backend_api.dart`，不单独拆转换器文件。

缓存结构：

- `ConditionalCacheEntry(etag, data)`，`data` 为已解包的普通 JSON（Map/List），不是 generated DTO。
- key = `authorization` 的 SHA-256 + 调用方传入的逻辑键（端点 + 规范化查询 + page/size + 人员范围）。`BackendApi` 每个会话一个缓存实例，`close()` 清空；上限 64 条，LRU 淘汰。
- 缓存不设“过期即当作新数据”的 TTL；304 才能复用，网络失败绝不回放旧数据。
- 缓存自身维护 `_sessionGeneration` 和每个 key 的 `_requestEpoch`。每次 `beginRequest(key)` 递增该 key 的 epoch，并捕获当前会话代次，返回 `ConditionalReadToken`；`read(key, token)` 与 `write(key, token, etag, data)` 都必须在缓存内部复核 token 仍是当前代次，否则返回无/拒绝写入。**代次复核不能只在 UI 或控制器层做。**
- `clear()` 递增会话代次并清空；`close()` 同。旧 token 的迟到 200/304 因此无法读回或写入新会话。

`BackendApi` 新增两个入口：

```dart
Future<ConditionalReadResult> invokeConditional({
  required String cacheKey,
  required Future<chopper.Response<dynamic>> Function(
    Openapi client,
    String? authorization,
    String? ifNoneMatch,
  ) request,
});

Future<dynamic> invokeFull({
  required String cacheKey,
  required Future<chopper.Response<dynamic>> Function(
    Openapi client,
    String? authorization,
  ) request,
});
```

`invokeFull` 用于首次读取和主动刷新：`beginRequest` 后执行**不带 `If-None-Match`** 的普通 GET；200 时用同一 token 写入同一查询缓存，网络失败不写；这保证下一次轮询能安全复用最新完整响应。`invokeConditional` 用于定时轮询：`beginRequest` 后读取当前缓存，有 entry 才发 `If-None-Match`；304 时只在 token 仍当前时返回 `notModified=true` + 缓存数据；200 时只在 token 仍当前时替换缓存；token 已过期则丢弃响应（由调用方按取消/作废处理）。401/403 清空缓存后按既有 `_failure` 规则抛出；超时/TLS/连接失败保留缓存与登录。

`304` 且 token 仍当前但无 entry 时，丢弃该 304 并重试一次 `invokeFull`；仍 304 抛 `AppFailure.malformedResponse`，不清会话。token 已不当前（主动完整读取或换会话已开始）时按取消丢弃，**不得重试**，避免旧轮询在主动刷新之后又写回旧数据。其他调用方的普通 `invoke()` 不读写条件缓存；只有日历适配器显式使用 `invokeFull`/`invokeConditional`。

### D3：月视图条件读取、NotModified 标记与静默轮询协调

**端口与调用方编译更新清单：**

- `FieldCalendarRepository.readTasks(CalendarQuery query, {bool conditional = false})`（真实类型名保持 `FieldCalendarRepository`）。
- 实现：`CalendarApiRepository`、`UnavailableCalendarRepository`，以及所有测试替身：`test/field/calendar/calendar_inflight_cancel_test.dart::_GatedPagingRepository`（直接实现）、`test/field/calendar/calendar_test_support.dart::FakeCalendarRepository`、`test/field/person_calendar/person_calendar_page_test.dart::_DeferredPersonCalendarRepository`（继承 Fake）、`test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::_OverlappingRangeRepository`（继承 Fake）；全部需接受新可选参数。
- 调用方：`CalendarController._readRange`（约 875 行）、`_runDayFirstPage`（约 938 行）、`_loadMoreDay`（约 970 行）全部更新；`CalendarTaskPage` 构造函数增加 `bool notModified = false`，相关测试 fixture 仍可编译，条件读取断言显式传 true。`CalendarRangeData` 保持为真实新范围的载体，不再用 `notModified` 伪装空范围。
- `CalendarController.poll()` 在月层级定时路径进入 `_refreshContinuousMonths(conditional: true)`；`refresh()`、日/周刷新、`ensureLoaded`、`retry`、进入/返回、下拉刷新保持完整读取。

**单页与多页标记：**

- `CalendarApiRepository._readTaskPage` 在 `conditional && !kIsWeb` 时调用 `api.invokeConditional`，缓存 key 为 `tasks:${rangeStart}:${rangeEnd}:${associatedUserId ?? 'self'}:${associatedOnly}:${page}:${size}`；否则调用 `api.invokeFull`（**同样缓存 key，但无条件头**），让主动/首次完整读取播种缓存。
- `CalendarTaskPage` 增加 `bool notModified`：304 页为 true，200 页为 false。
- `CalendarController._readRange` 逐页聚合：所有页均 304 且分页缓存与已发布范围一致时返回 `const LoadNoChange()`；任一页 200 或前一轮部分更新后失败/超时，则用缓存页和新数据组成完整 `CalendarRangeData`。末页变化与中间页变化同等对待，不用单页 ETag 代表整月。`_readRange`/`_rangeRequest` 按 `LoadRequest.load` 的 `Future<Object?>` 消费，实际只产生 `CalendarRangeData` 或 `const LoadNoChange()`，不新增第三个业务数据类。

**静默轮询与主动刷新协调：**

- `LoadRequest` 增加 `LoadReadIntent`（`normal` / `conditionalPoll` / `fullRefresh`），默认 `normal` 保持既有调用方同 key 合并行为；`LoadCoordinator` 的 `_Entry` 记录在途 intent。
- 定时轮询使用 `_coordinator.read`（不是 `refresh`）并传 `intent: conditionalPoll`，因此已有数据时不会进入 `refreshing` 相位，也不显示刷新指示；200/304 都只替换数据或保留数据。
- 主动刷新使用 `_coordinator.refresh` 并传 `intent: fullRefresh`。同 key 已有一个 conditionalPoll 在途时，**不得直接返回该在途 Future 吞掉主动刷新**：协调器递增 epoch、使旧轮询响应 stale、清除旧 inFlight，再发起新的完整 GET。反之，已有 fullRefresh 在途时，conditionalPoll 可复用该完整读取，避免重复请求。
- 全 304 且缓存与已发布范围一致时：`LoadCoordinator` 收到 `LoadNoChange` 不写 `entry.data`，保留原对象与 `ready` 相位并清 `inFlight`；原相位已是 ready 时不通知，若此前非静默失败则通知一次状态恢复。已有数据为空时按响应损坏失败。范围读取部分页成功后失败或超时，记录该范围需要发布；下一次完整读取即使各页全为 304 也须组合缓存并发布，超时作废旧轮次及其后续分页。`FieldCalendarPage._refreshVisibleMonth` 的 `_monthRefreshing` 在 `finally` 复位；全 304 不出现 loading/refreshing 或刷新提示。混合 200/304 返回新 `CalendarRangeData` 并替换完整范围。
- 401/403：`CalendarApiRepository._failure` 把 `FailureKind.unauthorized/forbidden` 映射为 `CalendarFailure.kind == denied`；`_refreshContinuousMonths` 收集每个 `LoadResult` 的 error，发现 denied 时设置 `CalendarController.pollingStopped=true` 并通知。`FieldCalendarPage._syncMonthRefreshTimer` 的 `shouldRefresh` 增加 `!_controller.pollingStopped`，立即取消计时；用户主动完整刷新成功后清除该标记并允许恢复计时。TLS/超时保留内容与计时。

### D4：后台通知轮询复用同一条件读取

`add-android-background-notifications` 的后台 Dart 入口只调用 `api.invokeConditional`，使用同一 `BackendApi` 实现、`createTransportClient()`/证书固定、缓存代次和 401/403 语义；后台 isolate 自己持有缓存实例，不跨 isolate 共享内存，但缓存键仍按账号会话隔离。**C 只规定复用既有认证传输、会话隔离与失败语义；后台是否刷新令牌、跨 isolate 身份所有权和最长运行策略由 B 的最终设计明确，C 不预先规定“不刷新、401 停止”。**

### D5：失败与生命周期收束

| 输入/事件 | 效果 | 约束 |
| --- | --- | --- |
| 条件请求 200 + ETag | 仅在 token 仍当前时替换该 key 缓存，返回完整数据 | 不与旧 items/total 合并；过期 token 丢弃 |
| 主动/首次完整 200 | 不带 `If-None-Match`，用同代次 token 写入同一查询缓存并更新界面 | 旧条件轮询的迟到 304 不能覆盖 |
| 304 + 同 ETag 缓存 | 仅在 token 仍当前时返回 `notModified=true` + 缓存数据；`LoadCoordinator` 收到 `LoadNoChange` 不写 `entry.data` | 不解析空正文；不清空 UI/不显示刷新提示；原 data 对象身份保留 |
| 304 + 无缓存且 token 当前 | 丢弃并重试一次普通完整 GET | 仍 304 则 malformed，不登出 |
| 304 + 过期 token | 丢弃且不重试 | 按取消/作废处理；不能靠重试绕过代次 |
| 401 | 清空缓存、停止调用方轮询、既有会话失效 | 不把 401 当 304 |
| 403 | 清空缓存、停止调用方轮询、保留会话 | 不触发登出 |
| TLS/连接/超时 | 保留缓存与登录，失败上抛/退避 | 不回放旧数据，不伪造空结果 |

月视图的网络失败退避由页面轮询调度负责：正常间隔为 15 秒；连续失败后下一次分别等待 30、60、120 秒，之后上限 120 秒。以请求完成时刻启动单次计时，避免固定周期和重试并存或重叠；成功的 200/304 将间隔恢复为 15 秒。不可见、后台或切出月视图时取消计时；恢复可见时重新以 15 秒计时。主动刷新仍为完整读取，不被退避阻止；成功时重置退避。
| 退出/换号/`BackendApi.close()` | 递增会话代次并清空缓存；缓存自身拒绝旧 token 读写 | 新会话不能复用旧 entry，UI 拒绝之外还有缓存层复核 |
| Web/非轮询 GET | 不发送 `If-None-Match` | 普通读取形状不变 |

### D6：测试与可观测边界

服务端用 MockMvc 直接断言状态、`ETag`、`Cache-Control`、304 无正文、401/403 无 ETag；MySQL 用例覆盖影响完整授权表示的权限、归档、离职、个人删除、`readAt`、`total`、排序变化，并覆盖无关事实变化但完整表示相同仍 304、不同查询恰好相同正文可相同 ETag。客户端用内存 `http.Client`/MockClient 断言请求头、缓存 key、代次读写、主动完整播种、304 重试、200 替换、401/403/网络分支；`LoadCoordinator` 断言 `LoadNoChange` 不写原 data、不改 ready 相位；月视图组件测试断言全 304 无 loading/refreshing、混合分页、主动刷新不被轮询合并吞掉、401/403 停止计时。不新增检查器、截图或独立证据索引。

### D7：FieldApi 同源透传与测试替身适配

真实类型断点：`CalendarApiRepository.api` 与 `NotificationApiRepository.api` 都是 `FieldApi`，不是 `BackendApi`；`FieldApi` 只有 `invoke`。不能把 `BackendApi.invokeFull/invokeConditional` 直接当作仓储可调用方法，也不能下转型或新建第二套 HTTP。

在 `lib/field/api/field_api.dart` 给现有端口增加两个与共享层同义的方法（复用 `backend_api.dart` 的 `ConditionalReadResult`，不复制结果模型）：

```dart
Future<dynamic> invokeFull({
  required String cacheKey,
  required Future<Response<dynamic>> Function(Openapi client, String? authorization) request,
});

Future<ConditionalReadResult> invokeConditional({
  required String cacheKey,
  required Future<Response<dynamic>> Function(
    Openapi client, String? authorization, String? ifNoneMatch) request,
});
```

`BackendApiFieldApi` 同源透传：

```dart
@override
Future<dynamic> invokeFull({
  required String cacheKey,
  required Future<Response<dynamic>> Function(
    Openapi client, String? authorization) request,
}) => _backend.invokeFull(cacheKey: cacheKey, request: request);

@override
Future<ConditionalReadResult> invokeConditional({
  required String cacheKey,
  required Future<Response<dynamic>> Function(
    Openapi client, String? authorization, String? ifNoneMatch) request,
}) => _backend.invokeConditional(cacheKey: cacheKey, request: request);
```

`CalendarApiRepository._readTaskPage` 与 `NotificationApiRepository.page` 只调用 `FieldApi.invokeFull/invokeConditional`；不出现 `BackendApi` 参数、下转型或额外 http 客户端。

`implements FieldApi` 的全部实现/编译适配：

- 生产：`lib/field/api/backend_api_field_api.dart::BackendApiFieldApi`，增加上述两个 override。
- 测试替身：
  - `test/field/calendar/calendar_week_overlap_markers_test.dart::_NoCallFieldApi`
  - `test/api_field/pending_review_api_test.dart::_RawFieldApi`
  - `test/api_field/notification_api_repository_test.dart::_SwitchApi`（`extends Fake`，需补签名）
  - `test/field/people_entry_support.dart::NoCallFieldApi`
  - `test/field/navigation/field_page_slots_api_injection_test.dart::_NoCallFieldApi`
  - `test/field/navigation/field_session_isolation_test.dart::_NoCallFieldApi`
  - `test/field/home/home_expanded_navigation_test.dart::_NoCallFieldApi`
  - `test/field/navigation/notification_deep_link_test.dart::_NoCallFieldApi`
  - `test/field/notifications/notification_comment_target_test.dart::_NoCallFieldApi`
- 无网络替身新增两个方法直接 `throw StateError(...)`，与原 `invoke` 一致；`_SwitchApi` 至少补出合法签名并按其受控 completer 返回/抛错，不能返回静默 null。

真实桥接断言（`test/api_field/backend_api_field_api_test.dart`）：通过 `BackendApiFieldApi` + 真实 `BackendApi`/MockClient 调用 `invokeFull`，断言请求不带 `If-None-Match`、结果来自同一 `BackendApi`；调用 `invokeConditional`，断言 `cacheKey` 与 `If-None-Match` 到达请求、304 复用/200 替换由共享层处理。仓储测试另断言 `CalendarApiRepository`/`NotificationApiRepository` 走 `FieldApi` 这两个方法，而非 `invoke` 或下转型。

### Scenario 映射

| Spec scenario | 设计落点 | 计划测试 |
| --- | --- | --- |
| 鉴权失败不返回 304 | D1 当前认证和必要权限检查先于提前命中 | `ConditionalGetFilterTest::认证失败不生成ETag`、`NotificationConditionalGetMysqlTest::未认证与无权不返回304` |
| 未变化 304 无正文 | D1 有效表示索引 + 弱匹配 | `ConditionalGetFilterTest::同表示返回304无正文`、`TaskConditionalGetMysqlTest::任务页未变304` |
| 无变化提前返回且跳过完整读取 | D1 修订一致的提前命中路径 | `ConditionalGetFilterTest::提前304不执行完整读取`、`TaskConditionalGetMysqlTest::任务页未变不重复查询` |
| 相关写入与权限变化使旧表示失效 | D1 同事务递增修订号与依赖表 | `TaskConditionalGetMysqlTest::任务人员组织权限写入使表示失效`、`NotificationConditionalGetMysqlTest::收件读态删除变化使表示失效` |
| 无服务端表示或时间资格到期时重新计算 | D1 索引未命中、时间边界与前后修订复核 | `ConditionalGetFilterTest::无索引或时间边界到达重新计算`、`TaskConditionalGetMysqlTest::并发写入不登记旧结果为新修订` |
| 影响完整授权表示的变化返回 200 | D1 完整正文哈希 | `NotificationConditionalGetMysqlTest::读态删除失权变化返回200`、`TaskConditionalGetMysqlTest::权限与分页变化返回200` |
| 无关变化但完整表示相同可 304 | D1 只比较完整表示 | `ConditionalGetFilterTest::无关变化相同表示仍304`、`NotificationConditionalGetMysqlTest::无关字段变化仍304` |
| 不同查询或分页缓存键隔离 | D1 正文哈希；D2 key 含查询/分页 | `ConditionalGetFilterTest::相同正文允许相同ETag`、`conditional_read_cache_test::查询分页键隔离` |
| 无缓存普通 GET | D2 `invokeConditional` 无 entry | `backend_api_conditional_test::无缓存不发If-None-Match` |
| 主动完整读取播种缓存 | D2 `invokeFull`、D3 主动刷新 | `backend_api_conditional_test::主动完整读取播种同一查询缓存`、`calendar_active_refresh_test::主动刷新播种缓存` |
| 旧 304 不回放 | D2 缓存代次、D3 主动刷新竞态 | `conditional_read_cache_test::旧token304不覆盖新完整读取`、`calendar_conditional_polling_test::迟到304不覆盖主动刷新` |
| 304 复用缓存 | D2 流程 2 | `backend_api_conditional_test::304复用缓存不解析正文` |
| 200 完整替换 | D2 流程 4 | `backend_api_conditional_test::200替换整页` |
| 304 无缓存重试 | D2 流程 3（仅当前 token） | `backend_api_conditional_test::304无缓存重试普通GET` |
| 过期 token 304 不重试 | D2 缓存代次 | `conditional_read_cache_test::过期token304直接丢弃不重试` |
| 换账号/会话不复用 | D2 会话代次 | `conditional_read_cache_test::账号会话隔离` |
| 缓存读写复核代次 | D2 token 校验 | `conditional_read_cache_test::过期token读写均被拒绝` |
| 401 停止清空/403 只停止 | D2 流程 5 | `backend_api_conditional_test::401清空并保持会话失效语义`、`403清空但不清会话` |
| TLS/网络失败不登出 | D2 流程 6 | `backend_api_conditional_test::TLS与超时不清会话` |
| 退出/换号拒绝迟到 | D2 会话代次 | `conditional_read_cache_test::迟到响应不写新会话` |
| 月视图全 304 保持内容 | D3 LoadNoChange + 静默 read | `load_coordinator_test::LoadNoChange保留原data与ready相位`、`calendar_conditional_polling_test::全部304保留原范围且无loading刷新` |
| 月视图 200 替换 | D3 每页替换 | `calendar_conditional_polling_test::200替换完整月份与分页` |
| 混合 200/304 分页 | D3 聚合规则 | `calendar_conditional_polling_test::混合200304组成完整范围`（断言 304 页用缓存、200 页新数据组成完整范围） |
| 进入/返回/下拉普通 GET 且播种 | D3 `invokeFull` | `calendar_active_refresh_test::进入返回不发If-None-Match`、`calendar_active_refresh_test::下拉刷新与重试发普通GET` |
| 同一查询主动刷新不被合并吞掉 | D3 `LoadReadIntent` | `calendar_conditional_polling_test::轮询在途主动刷新仍发起完整GET` |
| 401/403 停计时 | D3 CalendarFailure | `calendar_conditional_polling_test::401403经CalendarFailure停止计时` |
| TLS 失败保留内容 | D3/D5 | `calendar_conditional_polling_test::TLS超时保留内容与会话` |
| 计时与停启不变 | D3 既有 timer | `calendar_month_polling_test::切到周视图后停止轮询` 等既有用例 |

## Risks / Trade-offs

- **完整读取成本**：首次读取、主动刷新及失效后仍执行完整查询和序列化；稳定的条件轮询只做当前认证、必要权限校验与修订读取，跳过完整读取。表示索引有界且不保存完整 JSON。
- **失效覆盖**：业务写入需同事务更新修订号；人员调动、组织删除和通知读态/收件关系都必须接线。若将来新增通知定时清理，也须接线。跨实例使用数据库共享修订号，时间资格按真实边界失效。
- **写入成本**：相关业务事务增加小型修订行更新；同事务同 scope 合并递增。先采用三个 scope，粗失效后允许重新计算，不扩展成逐用户订阅或推送系统。
- **304 转换器**：Chopper 对 304 空正文的转换在 `backend_api.dart` 内的小型私有转换器中短路；必须用真实 MockClient 验证，避免 304 被误判为错误。
- **ETag 噪声**：通知 `readAt`/`total` 变化会产生新 200；这是正确的表示变化，不以时间戳掩盖。后台轮询需按通知 id 去重，不能把读态变化当新通知。
- **多页部分命中**：某页 304、另一页 200 时仍要组成完整范围；不使用单页 ETag 代表整月。全 304 通过 `notModified` 标记走静默路径。
- **并发代次**：主动刷新与旧轮询同 key 并发时，由缓存 token 的会话/查询代次拒绝旧 304/200；协调器还必须用 intent 确保主动刷新不被合并吞掉。
- **缓存陈旧**：只在 304 时复用；网络失败不回放，退出/换号清空，跨账号/查询 key 不同。
- **Web 与后台差异**：Web 维持普通 GET；后台 isolate 使用自己的缓存实例，不共享内存但共享实现和 TLS 规则。
- **后台身份所有权**：C 不决定后台是否刷新令牌或由哪个 isolate 持有会话；该策略由 B 的最终设计明确，避免 C 预先缩短后台通知有效时长。
