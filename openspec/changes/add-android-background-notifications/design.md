# Design

## Context

用户 Q2 已答：接受约 15 分钟检查及 Doze/省电延迟，只要求主流 Android 方案。因此不再保留 FGS、常驻通知、精确闹钟、忽略电池优化或 FCM 候选；选定标准 **WorkManager 周期任务**（约 15 分钟、`CONNECTED`）加 **flutter_local_notifications** 本地通知。当前 targetSdk 36，不应依赖前台服务规避后台限制。

现有 `NotificationRepository`、`NotificationApiRepository` 已用 `FieldApi` 取通知；C 提供 `FieldApi.invokeFull/invokeConditional`。D8 结论保持：后台只读 `SecureSessionStore.field`，只在内存刷新 access，不写回前台凭据。

## Goals / Non-Goals

**Goals：**

- 唯一 WorkManager 周期任务，约 15 分钟、网络可用，标准插件调度/恢复；接受系统延迟，不保证实时。
- 首次启用只建基线；之后只提醒新出现、当前有效且未读通知；完整分页核对后才取消已发布通知。
- 本地通知渠道/小图标/权限、冷热启动点击既有 `/notifications/:id`；账号隔离。
- 复用现有 `BackendApi`、`AuthRepository`、`FieldApi` 和 C 条件缓存；4 个后台文件以内，不建设置导航。
- 关闭/退出/换号取消任务、清理通知和状态；Force-stop 尊重系统，不绕过。

**Non-Goals：**

- 不用 FGS/常驻通知/精确闹钟/忽略电池优化/FCM/新推流/新服务端接口/新数据库/部署脚本。
- 不新增产品选项、类型订阅、隐私级别、过滤器或独立设置页。
- 不做精确时刻承诺；Doze/厂商策略延迟是正常结果。

## Decisions

### D1：WorkManager 唯一周期任务

- 依赖 `workmanager: ^0.10.10`；`main_field.dart` 仅在 `!kIsWeb && defaultTargetPlatform == TargetPlatform.android` 时于 `runApp` 前调用 `Workmanager().initialize(callbackDispatcher)`，非 Android 不初始化。
- `callbackDispatcher` 必须是顶层 `@pragma('vm:entry-point')` 函数，包住 `Workmanager().executeTask((task, inputData) async { ... })`；后台回调先初始化本地通知插件，再从 `inputData` 解析已有 `apiBaseUrl` 字符串并注入 D5，不依赖 UI `RuntimeHandle`；非法/缺失时直接失败，不猜默认地址。
- 唯一名 `pandora.notifications.periodic`，任务名 `pandora.notifications.poll`；`registerPeriodicTask(uniqueName, taskName, frequency: Duration(minutes: 15), constraints: Constraints(networkType: NetworkType.connected), existingWorkPolicy: ExistingPeriodicWorkPolicy.update, inputData: {'apiBaseUrl': <现有运行配置字符串>, 'ownerUserId': ..., 'enableGeneration': ...})`。不设置 `ForegroundServiceConfig`。
- **首次启用顺序**：用户点开关即开启意图（说明行展示 15 分钟/Doze/权限，不加额外确认弹窗）→ 标准 `POST_NOTIFICATIONS` 权限 → 普通完整 GET 建立并持久化当前基线 → 成功后才注册周期任务。基线失败不注册，复用通知页内重试；不阻塞其他业务页，也不等 15 分钟首个 worker 才建基线。
- 关闭/退出/换号/权限撤销调用 `Workmanager().cancelByUniqueName('pandora.notifications.periodic')`；同账号再次启用用 `update` 更新同一任务，不重复注册。
- Force-stop 后 WorkManager 被系统停止；应用重新打开后由标准调度恢复，不加 BOOT receiver、不加自建服务或自动忽略省电。

### D2：通知读取接口与真实适配器

- `NotificationPageData(items, last, {int? total, bool notModified=false})`；`total` 可选仅为兼容旧非轮询测试构造，真实 API 必须合法。
- `abstract class NotificationRepository extends ChangeNotifier`（不是 `interface`）的 `page(int page, {filter, category, bool conditional=false})`；`UnavailableNotificationRepository` 接受并忽略；所有测试替身补可选参数。
- `NotificationApiRepository.page`：`conditional` 时走 C 的 `FieldApi.invokeConditional`，否则 `FieldApi.invokeFull`；key `notifications:<filter>:<category>:<page>:<size>`；解析 `items/last/total`，`total` 缺失/非法抛 `AppFailure.malformedResponse`；`notModified` 来自 C 结果。不新建模型/HTTP。
- 调用方：列表/铃铛 `conditional=false`；后台 poller `conditional=true`。

### D3：状态、分页与去重

- 状态键 `pandora.background_notifications.v1.<userId>`，经现有 `SecureKeyValueStore`（`session_store.dart`）读写；状态含 `baselineCompleted`、`seenIds`、`publishedIds`、`pending`、`enableGeneration`、`ownerUserId`、`lastCompletedAt`。
- 状态机：`disabled -> scheduling -> waiting -> checking -> reconciling -> waiting`；关闭/退出/换号/权限撤销回 `disabled` 并取消任务；401 刷新失败回 `disabled`；TLS/网络失败回 `waiting` 退避。
- **首次启用与同账号重启**：完整分页只建 baseline，不发布历史；同账号重启/下一次 WorkManager 回调读取已保存 baseline 与 published 状态，不从零基线、不重复提醒；换号/退出清理旧账号状态。
- 完整分页用 `filter=ALL&category=ALL`，按 ID 去重并核对 `total`、唯一 ID 数。已发布取消只在完整集合确认缺失时执行；单页缺失、跨页移动、部分失败、`total` 变化都不取消。
- 预算推进分 `scan` 与 `verify` 两阶段，分别持久化 `scanNextPage`/`verifyNextPage`。scan 从游标读取新页；scan 完成后再 verify 已保存页。304 用当前缓存；200 将完整表示与 pending 页逐字段/规范摘要比较，相同则采用新鲜页继续，真正变化才重启。预算耗尽只保存对应游标，不每轮从 0 复核。
- 进程重启/LRU 淘汰无 C 缓存时，200 同表示仍继续；持久 pending 不注入 C HTTP 缓存。已读变化不产生新通知，也不单独取消。

### D4：本地通知、权限与点击

- 依赖 `flutter_local_notifications: ^23.0.4`；Android 按插件文档启用 desugaring；`AndroidManifest.xml` 声明 `POST_NOTIFICATIONS`；小图标用新增 vector drawable `ic_stat_notification`（不新增 PNG）。
- 初始化 `FlutterLocalNotificationsPlugin.initialize(settings: InitializationSettings(android: AndroidInitializationSettings('ic_stat_notification')), onDidReceiveNotificationResponse: ...)`；启用时向 `AndroidFlutterLocalNotificationsPlugin.requestNotificationsPermission()` 请求权限。
- 固定渠道 `work_updates`（名称“工作通知”，`Importance.defaultImportance`/`Priority.defaultPriority`），首次初始化创建；`show` 使用稳定 `notificationId % 0x7fffffff`、标题/摘要/`payload: '<userId>:<notificationId>'`。
- 冷启动时先 `getNotificationAppLaunchDetails()` 并**保留 payload**，不在 session 尚未恢复时判断/丢弃；等现有 session 恢复和 router ready 后，校验当前 session user 与 payload userId，一致才消费一次并进入既有 `/notifications/:id`。恢复完成仍无 session 或账号不符则丢弃；热启动用响应回调走同一 pending/校验/消费链。复用现有路由，不新增设置导航。
- 通知权限拒绝时不启用/不发布；状态显示不可用；不把任务调度当通知成功。点击消费的 pending payload 在 router ready 后只消费一次。

### D5：后台会话接线

- 后台入口从 WorkManager 回调 `inputData['apiBaseUrl']` 解析现有配置字符串作为显式 `Uri` 注入 D5，不依赖 UI `RuntimeHandle`；解析失败即失败，不新增配置或默认地址。
- 启动只读 `SecureSessionStore().read(ClientEndpoint.field)`；只在内存保存 `AuthSession current`，不写/清前台记录。
- `BackendApi(baseUrl: apiBaseUrl, token: () => current?.token)`；`BackendAuthRepository(endpoint: field, api: api)`；`BackendApiFieldApi.forBackground(backend: api, currentUserId: () => current?.user.id)`。`BackendApiFieldApi` 将 `_runtime` 收窄为 `String? Function()`，旧构造函数委托 `runtime.session.user?.id`。
- 业务 401 且需重认证：一次 `refreshSession(current)`；成功后替换内存 current，用同一 BackendApi/FieldApi **新建 `NotificationApiRepository`** 重试本次业务一次（旧仓储 `_authorization` 快照不可复用）。refresh 明确 401 才停止；TLS 不登出。服务端保留同一 refreshToken/refreshDigest，新 access 另存；不假设轮换、不需要全局写锁。
- 发布前复核 `SecureSessionStore.field` 当前 owner、`enableGeneration` 与状态；不匹配停止且不回写。退出/换号由前台取消任务并清理；后台复核防复活。

### D6：最小文件与验证

新增 4 个后台文件：

- `lib/field/features/notifications/background/background_notification_workmanager.dart`：`callbackDispatcher`、初始化、唯一任务注册/取消、本地通知/点击。
- `.../background_notification_poller.dart`：状态机、分页、去重/复核。
- `.../background_notification_state_store.dart`：账号命名空间状态。
- `.../background_notification_session.dart`：只读会话、内存 refresh、new repo retry。

修改：`notification_repository.dart`、`api/notification_api_repository.dart`、`notification_pages.dart`（复用通知页的开关/状态，不建新导航）、`main_field.dart`（WorkManager 初始化）、`AndroidManifest.xml`/`build.gradle.kts`/`ic_stat_notification`。不新增服务或运维。

| IEC | 内容 |
| --- | --- |
| Input | 通知页开启/关闭；`enableGeneration`、ownerUserId；WorkManager 回调 inputData；本地通知点击 payload |
| Effect | 注册/更新/取消唯一任务；后台分页/收敛/发布；冷热启动进入既有通知详情 |
| Constraint | 15 分钟最小间隔 + CONNECTED；Doze/Force-stop 延迟；不建 FGS/常驻/精确闹钟/battery/FCM；不新增设置导航 |

测试按能力聚合：`background_notification_settings_test.dart`（启用/取消/权限/唯一任务/初始化）、`background_notification_polling_test.dart`（新通知、304、读态、分页/scan/verify、预算）、`background_notification_account_test.dart`（真实 401→refresh→新仓储、owner/generation、冷启动等 session/router 就绪、冷热点击）；Android 用一个 `WorkManagerNotificationPathTest.kt` 验证周期/约束/取消/渠道/小图标/Force-stop 的实际插件行为。

## Risks / Trade-offs

- WorkManager 不精确：15 分钟是最小间隔，Doze/厂商策略会延迟；不承诺实时。
- Force-stop 后任务停止，重新打开应用才恢复标准调度；不自建绕过。
- 后台 isolate 使用本地通知插件需按插件文档初始化；若插件后台不可用，只能如实失败，不能转 FGS。
- 分页/verify 需持久化摘要和游标；账号切换必须清理，避免旧账号提醒。
- 通知权限被拒时本地通知不可用；不能以任务已调度冒充通知可达。
