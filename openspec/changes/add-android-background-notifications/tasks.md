# Tasks

## 1. 依赖与 Android 配置

- [ ] 1.1 加入 `workmanager: ^0.10.10`、`flutter_local_notifications: ^23.0.4` 并解析依赖；按官方插件文档配置 Android desugaring、`POST_NOTIFICATIONS` 和 `ic_stat_notification` 小图标；确认无 FGS/常驻通知/精确闹钟/忽略电池优化/FCM。验证：`flutter pub get`、`flutter analyze` 和 Android 构建通过；对应 `frontend--field-background-notifications / 后台检查使用标准 WorkManager 周期任务 / 不使用 FGS、精确闹钟或推流` 与 `... / 通知权限被拒绝`。
- [ ] 1.2 在 `main_field.dart` 仅 Android 初始化 `Workmanager().initialize(callbackDispatcher)`；定义顶层 `@pragma('vm:entry-point') callbackDispatcher` 与 `executeTask`，后台入口初始化本地通知插件。验证：非 Android 不进入插件路径；`background_notification_settings_test.dart::Android-only初始化WorkManager`、`...::callbackDispatcher初始化与取消` 与 `WorkManagerNotificationPathTest.kt::registerPeriodicTask15分钟CONNECTED唯一名` 通过。

## 2. FieldApi 与通知仓储接线

- [ ] 2.1 扩展 `NotificationPageData(total, notModified)` 和 `abstract class NotificationRepository.page(..., {conditional})`；`NotificationApiRepository` 条件/完整请求经 C 的 `FieldApi.invokeConditional/invokeFull`，真实 `total` 缺失/非法抛 `malformedResponse`；同步路由/测试替身签名。验证：`notification_api_repository_test.dart::条件分页保留total与notModified`、`...::total缺失或非法抛malformedResponse` 通过；对应 `frontend--field-background-notifications / 已发布通知只在完整分页核对后收敛 / 完整分页核对`。
- [ ] 2.2 在现有通知页加入启用/停用、状态和说明行（15 分钟/Doze/权限），不新增设置导航或产品选项；点击开关只触发一次启用流程。验证：`background_notification_settings_test.dart::默认关闭不注册后台任务`、`...::说明行存在且无额外确认弹窗`、`...::关闭停止并取消通知` 通过；对应 `... / 后台系统通知由用户显式开启且默认关闭 / 默认关闭、关闭后收束`。

## 3. WorkManager 与基线生命周期

- [ ] 3.1 实现唯一任务 `pandora.notifications.periodic` 的注册/更新/取消；`inputData` 带现有 `apiBaseUrl`、ownerUserId、enableGeneration，worker 解析注入 D5；启用顺序固定为权限→普通完整 GET 基线→注册，基线失败页内重试、不注册。验证：`background_notification_settings_test.dart::点击开关先请求POST_NOTIFICATIONS`、`...::权限通过后完整GET建基线再注册`、`...::基线失败页内重试不注册`、`...::退出切号取消WorkManager唯一任务` 与 `WorkManagerNotificationPathTest.kt::inputData包含apiBaseUrl且不依赖RuntimeHandle` 通过；对应 `... / 点击开关按顺序建立基线`、`... / 周期任务与网络约束`。
- [ ] 3.2 实现账号命名空间状态（baseline/seen/published/scan/verify）、同账号重启续用、关闭/退出/换号清理及 Force-stop 如实状态。验证：`background_notification_polling_test.dart::重启后从已保存基线继续不重来`、`...::账号命名空间状态隔离`、`WorkManagerNotificationPathTest.kt::forceStop后不自建恢复` 通过；对应 `... / 首次启用只建基线`、`... / Force-stop 尊重系统`。

## 4. 后台会话与分页去重

- [ ] 4.1 实现 `BackgroundNotificationSession`：只读 `SecureSessionStore.field`，内存 refresh，业务 401 一次 refresh 后用同一 BackendApi/FieldApi 新建 `NotificationApiRepository` 重试；仅 refresh 明确 401 停止；发布前核验 owner/enableGeneration。验证：`background_notification_account_test.dart::真实401刷新后新仓储重试`、`...::refresh401停止本能力`、`...::发布前owner或generation不匹配停止`、`...::TLS失败不登出` 通过；对应 `... / 认证与网络失败`、`... / 退出或换号`。
- [ ] 4.2 实现 poller 的 baseline、完整分页、scan/verify 双游标、304/200 表示比较、单页缺失/部分失败不删除、高总量跨轮及已读变化不误报。验证：`background_notification_polling_test.dart::完整分页核对新未读并复核已发布`、`...::单页缺失不取消已发布通知`、`...::部分失败或total变化不增不删`、`...::高总量跨轮续跑不重复`、`...::恢复同页200同表示继续`、`...::已读变化不新增也不单独取消` 通过；对应 `... / 系统通知只反映服务端当前有效通知` 与 `... / 已发布通知只在完整分页核对后收敛`。

## 5. 本地通知与冷热启动

- [ ] 5.1 初始化 `flutter_local_notifications`、渠道 `work_updates`、小图标和 `POST_NOTIFICATIONS` 权限；实现发布/取消、稳定通知 ID 与本地通知清理。验证：`background_notification_settings_test.dart::通知渠道work_updates小图标初始化`、`...::通知权限拒绝不可用且不注册`、`WorkManagerNotificationPathTest.kt::POST_NOTIFICATIONS拒绝不注册任务` 通过；对应 `... / 通知权限被拒绝`。
- [ ] 5.2 实现冷启动 launch payload 保留、等 session 恢复/router ready 后 owner 校验消费一次，热启动共用 pending 链并进入既有 `/notifications/:id`；账号不符丢弃。验证：`background_notification_account_test.dart::冷启动保留payload等待session恢复和router ready后消费`、`...::冷启动session恢复前不丢弃launch payload`、`...::热启动onDidReceiveNotificationResponse进入既有路由` 与现有 `notification_deep_link_test.dart` 通过；对应 `... / 账号不一致丢弃跳转`。

## 6. 回归验证

- [ ] 6.1 运行上述 Dart 测试、Workspace `flutter analyze` 与 `WorkManagerNotificationPathTest.kt`；检查 Manifest/插件配置无 FGS、常驻通知、精确闹钟、battery exemption、FCM；确认关闭/退出/切号无残留任务和通知。验证：`openspec validate add-android-background-notifications --strict` 与所选测试全部通过；按实际已存在的测试断言更新 test-plan 覆盖映射，不把执行结果写入映射。
