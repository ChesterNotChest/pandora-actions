# Tasks

## 1. 服务端条件读取

- [x] 1.1 按 design D1 实现共享修订元数据及实际写入接线：`tasks`、`notifications`、`authorization` 三个 scope 与相关业务写入同事务递增，覆盖任务、关联人/标签、人员调动/离复职、负责人任命、组织/权限、通知收件关系/读态/个人删除；核查当前无通知到期定时清理入口，未来新增时同事务接线；同事务同 scope 合并递增，回滚不发布变更。验证：新增或扩展 `TaskConditionalGetMysqlTest`、`NotificationConditionalHttpMysqlTest`，覆盖 `standard--conditional-read / 服务端只在完整授权表示上判定条件读取 / 相关写入与权限变化使旧表示失效`；人员权限变化不改任务 `updatedAt` 也能使表示失效。
- [x] 1.2 为 `TaskController.list`、`NotificationController.page` 增加 `If-None-Match` 请求头契约与 304 响应注解；重新导出 `openapi.json` 并重新生成客户端，确认 `apiTasksGet`/`apiNotificationsGet` 接受可选 `ifNoneMatch`。验证：生成物与契约差异可审查，服务端契约测试通过；对应 `standard--conditional-read / 客户端只在实际轮询且有缓存时发送条件请求 / 无缓存发送普通 GET` 的请求形状。
- [x] 1.3 复用现有通知条件响应能力，接入两个列表端点的提前判定及有界表示索引：当前认证/必要权限和修订向量命中后直接 304；首次、失效、无条件头或时间边界到达时才完整查询并生成 ETag；前后修订不同不登记索引。验证：`ConditionalGetFilterTest` 明确断言稳定命中不调用列表查询、关联组装、排序分页或 JSON 序列化，401/403 不走 304；覆盖 `standard--conditional-read / 服务端只在完整授权表示上判定条件读取 / 无变化提前返回且跳过完整读取、无服务端表示或时间资格到期时重新计算、未变化返回 304 且无正文、无关变化但完整表示相同可 304、不同查询或分页缓存键隔离`。

## 2. 客户端条件缓存与传输

- [x] 2.1 新增 `core/api/conditional_read_cache.dart`：按账号/会话/端点/查询/分页隔离的有界 LRU；缓存数据与 ETag；每次请求捕获会话/查询代次，`read`/`write` 在缓存自身复核 token，过期 token 的 200/304 均不接受。验证：新增 `conditional_read_cache_test`，覆盖 `standard--conditional-read / 条件缓存按账号会话隔离且失败不伪装 / 换账号或换会话不复用旧缓存、缓存读写复核会话与查询代次`，并覆盖 `... / 304 且当前 token 的缓存条目丢失` 的过期 token 不重试。
- [x] 2.2 在既有 `BackendApi` 内增加私有 304 转换器（不单独拆文件）与 `invokeFull`/`invokeConditional`：完整读取不带条件头但以同一代次播种缓存；条件读取有缓存才发 `If-None-Match`；304 复用、200 替换；当前 token 丢 entry 才重试一次完整 GET；过期 token 的 304 直接丢弃；401/403 清缓存、TLS/网络失败不清会话。验证：新增 `backend_api_conditional_test`，覆盖 `standard--conditional-read / 客户端只在实际轮询且有缓存时发送条件请求 / 无缓存发送普通 GET、304 复用缓存且不更新界面、200 完整替换而非合并、304 且当前 token 的缓存条目丢失、主动完整读取播种缓存且旧 304 不回放`，以及 `... / 条件缓存按账号会话隔离且失败不伪装 / 401 停止并清空，403 只停止、TLS 或网络失败不登出`。
- [x] 2.3 按 design D7 在 `FieldApi` 增加 `invokeFull`/`invokeConditional`，由 `BackendApiFieldApi` 原样委托同一 `BackendApi`；`CalendarApiRepository`/`NotificationApiRepository` 只依赖 `FieldApi` 调用这两个方法，不下转型、不新增 HTTP。同步 design D7 列出的 9 个 `implements FieldApi` 测试替身签名：无网络替身抛 `StateError`，`_SwitchApi` 补合法签名并保持受控响应。验证：`flutter analyze` 全量编译；新增 `backend_api_field_api_test` 断言 `invokeFull` 不带条件头、`invokeConditional` 的 `cacheKey`/`If-None-Match` 到达真实 `BackendApi`，仓储测试断言调用的是 `FieldApi` 桥接而非 `invoke`。

## 3. 日历轮询与协调器

- [x] 3.1 更新 `FieldCalendarRepository.readTasks(CalendarQuery, {bool conditional=false})` 及实现/调用：`CalendarApiRepository` 逐页在条件模式用 `FieldApi.invokeConditional`、普通模式用 `FieldApi.invokeFull` 播种同一 key；`CalendarTaskPage` 增加 `notModified`；同步 `UnavailableCalendarRepository` 和 `FakeCalendarRepository`、`_GatedPagingRepository`、`_DeferredPersonCalendarRepository`、`_OverlappingRangeRepository` 及构造/调用点。验证：编译 `flutter analyze`/相关测试通过；对应 `frontend--field-calendar / 月视图 15 秒轮询使用条件读取 / 定时轮询 304 保持现有内容、定时轮询 200 替换完整范围、进入返回与主动刷新仍为普通 GET`。
- [x] 3.2 实现 `CalendarController._readRange` 缓存与已发布范围一致时全 304 返回 `const LoadNoChange()`、混合 200/304 组成完整 `CalendarRangeData`；`LoadCoordinator` 增加 `LoadReadIntent`、`LoadResult.notModified`、`LoadNoChange`，收到 `LoadNoChange` 不写 `entry.data`、保留原对象与 ready 相位、清 inFlight、不通知重建；定时轮询走 `read(conditionalPoll)`，主动刷新走 `refresh(fullRefresh)` 且不被在途轮询吞掉。验证：`load_coordinator_test` 与 `calendar_conditional_polling_test` 覆盖 `frontend--field-calendar / 月视图 15 秒轮询使用条件读取 / 全部 304 与混合 200/304 分页、同一查询主动刷新不被轮询合并吞掉、主动完整读取播种缓存且旧 304 不回放`。
- [x] 3.3 更新 `FieldCalendarPage`：15 秒定时器调用条件读取并受 `pollingStopped` 控制；401/403 经 `CalendarFailure(kind: denied)` 停止计时并清缓存，TLS/网络失败保留内容与会话，并按 design 退避和恢复；全 304 不显示 loading/refreshing，清 `_monthRefreshing` 与局部 pending。验证：`calendar_conditional_polling_test` 覆盖 `... / 401 或 403 停止定时器、TLS 或网络失败保留内容` 及退避时序与恢复；既有 `calendar_month_polling_test` 的计时/可见性测试仍通过。
- [x] 3.4 处理部分分页更新后失败或超时：重试完整组合并发布尚未发布的缓存，超时作废旧轮次；非静默失败后恢复 ready 时通知一次。验证：`calendar_conditional_polling_test` 覆盖部分失败和范围超时，`load_coordinator_test` 覆盖超时取消与失败恢复；无错误的全 304 仍不通知。

## 4. 契约与回归验证

- [ ] 4.1 新增通知与任务的服务端条件读取 MySQL 测试：覆盖 `standard--conditional-read / 服务端只在完整授权表示上判定条件读取 / 影响完整授权表示的变化返回 200、无关变化但完整表示相同可 304、无变化提前返回且跳过完整读取、相关写入与权限变化使旧表示失效、无服务端表示或时间资格到期时重新计算`；验证通知 `readAt`/删除/失权/归档/`total`/排序、事务回滚、另一实例写入及并发读取的修订一致性。验证：`NotificationConditionalHttpMysqlTest`、`TaskConditionalGetMysqlTest` 在真实 MySQL 测试配置下通过；记录实际列表查询调用，稳定命中不重复查完整列表，不仅断言 HTTP 状态。
- [ ] 4.2 生成并核对 OpenAPI/客户端；运行条件读取、日历、通知与既有月视图轮询回归测试；确认 `openspec validate optimize-app-polling-conditional-get --strict` 通过。验证：无未更新生成物、`conditional` 只出现在实际轮询路径、主动刷新不带 `If-None-Match`、既有普通 GET 行为不变。
