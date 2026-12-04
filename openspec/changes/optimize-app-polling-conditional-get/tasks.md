# Tasks

## 1. 服务端条件读取

- [ ] 1.1 实现 `ConditionalGetFilter`：仅处理 `GET /api/tasks`、`GET /api/notifications` 的 2xx 响应；在既有鉴权、权限、过滤、排序、`total`、分页完成后按完整正文 SHA-256 生成强 ETag，设置 `Cache-Control: private, no-cache`、`Vary: Authorization`；`If-None-Match` 命中返回 304 无正文；401/403/5xx 不生成 ETag/304。验证：新增 `ConditionalGetFilterTest`，覆盖 `standard--conditional-read / 服务端只在完整授权表示上判定条件读取 / 鉴权失败不返回 304、未变化返回 304 且无正文、影响完整授权表示的变化返回 200、无关变化但完整表示相同可 304、不同查询或分页缓存键隔离`。
- [ ] 1.2 为 `TaskController.list`、`NotificationController.page` 增加 `If-None-Match` 请求头契约与 304 响应注解；重新导出 `openapi.json` 并重新生成客户端，确认 `apiTasksGet`/`apiNotificationsGet` 接受可选 `ifNoneMatch`。验证：生成物与契约差异可审查，服务端契约测试通过；对应 `standard--conditional-read / 客户端只在实际轮询且有缓存时发送条件请求 / 无缓存发送普通 GET` 的请求形状。

## 2. 客户端条件缓存与传输

- [ ] 2.1 新增 `core/api/conditional_read_cache.dart`：按账号/会话/端点/查询/分页隔离的有界 LRU；缓存数据与 ETag；每次请求捕获会话/查询代次，`read`/`write` 在缓存自身复核 token，过期 token 的 200/304 均不接受。验证：新增 `conditional_read_cache_test`，覆盖 `standard--conditional-read / 条件缓存按账号会话隔离且失败不伪装 / 换账号或换会话不复用旧缓存、缓存读写复核会话与查询代次`，并覆盖 `... / 304 且当前 token 的缓存条目丢失` 的过期 token 不重试。
- [ ] 2.2 在既有 `BackendApi` 内增加私有 304 转换器（不单独拆文件）与 `invokeFull`/`invokeConditional`：完整读取不带条件头但以同一代次播种缓存；条件读取有缓存才发 `If-None-Match`；304 复用、200 替换；当前 token 丢 entry 才重试一次完整 GET；过期 token 的 304 直接丢弃；401/403 清缓存、TLS/网络失败不清会话。验证：新增 `backend_api_conditional_test`，覆盖 `standard--conditional-read / 客户端只在实际轮询且有缓存时发送条件请求 / 无缓存发送普通 GET、304 复用缓存且不更新界面、200 完整替换而非合并、304 且当前 token 的缓存条目丢失、主动完整读取播种缓存且旧 304 不回放`，以及 `... / 条件缓存按账号会话隔离且失败不伪装 / 401 停止并清空，403 只停止、TLS 或网络失败不登出`。
- [ ] 2.3 按 design D7 在 `FieldApi` 增加 `invokeFull`/`invokeConditional`，由 `BackendApiFieldApi` 原样委托同一 `BackendApi`；`CalendarApiRepository`/`NotificationApiRepository` 只依赖 `FieldApi` 调用这两个方法，不下转型、不新增 HTTP。同步 design D7 列出的 9 个 `implements FieldApi` 测试替身签名：无网络替身抛 `StateError`，`_SwitchApi` 补合法签名并保持受控响应。验证：`flutter analyze` 全量编译；新增 `backend_api_field_api_test` 断言 `invokeFull` 不带条件头、`invokeConditional` 的 `cacheKey`/`If-None-Match` 到达真实 `BackendApi`，仓储测试断言调用的是 `FieldApi` 桥接而非 `invoke`。

## 3. 日历轮询与协调器

- [ ] 3.1 更新 `FieldCalendarRepository.readTasks(CalendarQuery, {bool conditional=false})` 及实现/调用：`CalendarApiRepository` 逐页在条件模式用 `FieldApi.invokeConditional`、普通模式用 `FieldApi.invokeFull` 播种同一 key；`CalendarTaskPage` 增加 `notModified`；同步 `UnavailableCalendarRepository` 和 `FakeCalendarRepository`、`_GatedPagingRepository`、`_DeferredPersonCalendarRepository`、`_OverlappingRangeRepository` 及构造/调用点。验证：编译 `flutter analyze`/相关测试通过；对应 `frontend--field-calendar / 月视图 15 秒轮询使用条件读取 / 定时轮询 304 保持现有内容、定时轮询 200 替换完整范围、进入返回与主动刷新仍为普通 GET`。
- [ ] 3.2 实现 `CalendarController._readRange` 全 304 返回 `const LoadNoChange()`、混合 200/304 组成完整 `CalendarRangeData`；`LoadCoordinator` 增加 `LoadReadIntent`、`LoadResult.notModified`、`LoadNoChange`，收到 `LoadNoChange` 不写 `entry.data`、保留原对象与 ready 相位、清 inFlight、不通知重建；定时轮询走 `read(conditionalPoll)`，主动刷新走 `refresh(fullRefresh)` 且不被在途轮询吞掉。验证：`load_coordinator_test` 与 `calendar_conditional_polling_test` 覆盖 `frontend--field-calendar / 月视图 15 秒轮询使用条件读取 / 全部 304 与混合 200/304 分页、同一查询主动刷新不被轮询合并吞掉、主动完整读取播种缓存且旧 304 不回放`。
- [ ] 3.3 更新 `FieldCalendarPage`：15 秒定时器调用条件读取并受 `pollingStopped` 控制；401/403 经 `CalendarFailure(kind: denied)` 停止计时并清缓存，TLS/网络失败保留内容与会话；全 304 不显示 loading/refreshing，清 `_monthRefreshing` 与局部 pending。验证：`calendar_conditional_polling_test` 覆盖 `... / 401 或 403 停止定时器、TLS 或网络失败保留内容`；既有 `calendar_month_polling_test` 的计时/可见性测试仍通过。

## 4. 契约与回归验证

- [ ] 4.1 新增通知与任务的服务端条件读取 MySQL 测试：覆盖 `standard--conditional-read / 服务端只在完整授权表示上判定条件读取 / 影响完整授权表示的变化返回 200、无关变化但完整表示相同可 304`，以及通知 `readAt`/删除/失权/归档/`total`/排序变化。验证：`NotificationConditionalGetMysqlTest`、`TaskConditionalGetMysqlTest` 在真实 MySQL 测试配置下通过。
- [ ] 4.2 生成并核对 OpenAPI/客户端；运行条件读取、日历、通知与既有月视图轮询回归测试；确认 `openspec validate optimize-app-polling-conditional-get --strict` 通过。验证：无未更新生成物、`conditional` 只出现在实际轮询路径、主动刷新不带 `If-None-Match`、既有普通 GET 行为不变。
