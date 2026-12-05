# Tasks

## 1. 依赖与 Android 配置

- [X] 1.1 加入 `workmanager: ^0.10.10`、`flutter_local_notifications: ^23.0.4` 并解析依赖；按官方插件文档配置 Android desugaring、`POST_NOTIFICATIONS` 和 `ic_stat_notification` 小图标；确认无 FGS/常驻通知/精确闹钟/忽略电池优化/FCM。验证：`flutter pub get`、`flutter analyze` 和 Android 构建通过；对应 `frontend--field-background-notifications / 后台检查使用标准 WorkManager 周期任务 / 不使用 FGS、精确闹钟或推流` 与 `... / 通知权限被拒绝`。
- [X] 1.2 在 `main_field.dart` 仅 Android 初始化 `Workmanager().initialize(callbackDispatcher)`；定义顶层 `@pragma('vm:entry-point') callbackDispatcher` 与 `executeTask`，后台入口初始化本地通知插件。验证：非 Android 不进入插件路径；`background_notification_settings_test.dart::Android-only初始化WorkManager`、`...::callbackDispatcher初始化与取消` 与 `WorkManagerNotificationPathTest.kt::registerPeriodicTask15分钟CONNECTED唯一名` 通过。

## 2. FieldApi 与通知仓储接线

- [X] 2.1 扩展 `NotificationPageData(total, notModified)` 和 `abstract class NotificationRepository.page(..., {conditional})`；`NotificationApiRepository` 条件/完整请求经 C 的 `FieldApi.invokeConditional/invokeFull`，真实 `total` 缺失/非法抛 `malformedResponse`；同步路由/测试替身签名。验证：`notification_api_repository_test.dart::条件分页保留total与notModified`、`...::total缺失或非法抛malformedResponse` 通过；对应 `frontend--field-background-notifications / 已发布通知只在完整分页核对后收敛 / 完整分页核对`。
- [X] 2.2 移除通知页中临时加入的后台开关、状态说明、页内重试和设置卡片，恢复通知页原界面；不新增任何前端入口或产品选项；自动生命周期不依赖通知页。验证：现有通知页测试通过，且不新增后台设置 UI 用例；对应 `frontend--field-background-notifications / 后台系统通知随登录自动启用且不改变通知页界面 / 登录后自动启用`。

## 3. WorkManager 与基线生命周期

- [X] 3.1 在 `field_app.dart` 会话同步处，登录成功/恢复会话自动启动后台协调；前台 resume 检查通知权限，并在网络失败/未完成时触发一次补偿检查；未登录不启动。实现唯一任务 `pandora.notifications.periodic` 的注册/更新/取消；`inputData` 带现有 `apiBaseUrl`、ownerUserId、enableGeneration，worker 解析注入 D5；顺序固定为：先检查系统通知权限（未授权仅在尚未请求过时请求一次，拒绝则不注册），已授权时复用已有基线并 `update`，否则普通完整 GET 建立基线，成功后才注册；基线/网络失败不忙等，下一次 resume 重试。验证（执行后）：`background_notification_settings_test.dart::登录成功自动启动后台协调`、`...::恢复会话自动启动后台协调`、`...::未登录不启动后台协调`、`...::仅请求标准OS通知权限`、`...::首次基线成功后才注册唯一任务`、`...::基线网络失败下次resume重试` 与 `WorkManagerNotificationPathTest.kt::registerPeriodicTask15分钟CONNECTED唯一名` 通过；对应 `... / 登录后自动启用`、`... / 首次自动建立基线`、`... / 周期任务与网络约束`。
- [X] 3.2 实现账号命名空间状态（baseline/seen/published/scan/verify）、已有基线跨进程重启复用、退出/换号/权限撤销清理；按 test-plan 的 adb 指令核对 Force-stop 后标准调度恢复。验证（执行后）：`background_notification_polling_test.dart::重启后从已保存基线继续不重来`、`...::账号命名空间状态隔离` 与 test-plan `Force-stop 尊重系统` 的 adb 检查通过；对应 `... / 已有基线跨重启复用`、`... / Force-stop 尊重系统`。

## 4. 后台会话与分页去重

- [X] 4.1 实现 `BackgroundNotificationSession`：只读 `SecureSessionStore.field`，内存 refresh，业务 401 一次 refresh 后用同一 BackendApi/FieldApi 新建 `NotificationApiRepository` 重试；仅 refresh 明确 401 停止；发布前核验 owner/enableGeneration。验证：`background_notification_account_test.dart::真实401刷新后新仓储重试`、`...::refresh401停止本能力`、`...::发布前owner或generation不匹配停止`、`...::TLS失败不登出` 通过；对应 `... / 认证与网络失败`、`... / 退出或换号`。
- [X] 4.2 实现 poller 的 baseline、完整分页、scan/verify 双游标、304/200 表示比较、单页缺失/部分失败不删除、高总量跨轮及已读变化不误报。验证：`background_notification_polling_test.dart::完整分页核对新未读并复核已发布`、`...::单页缺失不取消已发布通知`、`...::部分失败或total变化不增不删`、`...::高总量跨轮续跑不重复`、`...::恢复同页200同表示继续`、`...::已读变化不新增也不单独取消` 通过；对应 `... / 系统通知只反映服务端当前有效通知` 与 `... / 已发布通知只在完整分页核对后收敛`。

## 5. 本地通知与冷热启动

- [X] 5.1 初始化 `flutter_local_notifications`、渠道 `work_updates`、小图标；登录后仅在尚未请求过时请求标准 `POST_NOTIFICATIONS` 权限，拒绝不重复请求；前台 resume 检查权限，恢复授权自动启用、撤销清理。实现发布/取消、稳定通知 ID 与本地通知清理。验证（执行后）：`background_notification_settings_test.dart::通知渠道work_updates小图标初始化`、`...::权限拒绝不阻塞业务且不重复请求`、`...::前台resume检查权限并自动启用`、`...::权限撤销后停止并清理` 及 test-plan `通知权限被拒绝` 的 adb 检查通过；对应 `... / 通知权限被拒绝`、`... / 前台恢复检查权限`、`... / 权限撤销与恢复`。
- [X] 5.2 实现冷启动 launch payload 保留、等 session 恢复/router ready 后 owner 校验消费一次，热启动共用 pending 链并进入既有 `/notifications/:id`；账号不符丢弃。验证：`background_notification_account_test.dart::冷启动保留payload等待session恢复和router ready后消费`、`...::冷启动session恢复前不丢弃launch payload`、`...::热启动onDidReceiveNotificationResponse进入既有路由` 与现有 `notification_deep_link_test.dart` 通过；对应 `... / 账号不一致丢弃跳转`。

## 6. 回归验证

- [X] 6.1 运行上述 Dart 测试、Workspace `flutter analyze` 与 Android 可进程内 instrumentation；按 test-plan 用 adb 核对权限拒绝/撤销恢复、Doze、Force-stop、冷热点击；检查 Manifest/插件配置无 FGS、常驻通知、精确闹钟、battery exemption、FCM；确认退出/切号无残留任务和通知。验证（执行后）：`openspec validate add-android-background-notifications --strict` 通过，所选测试与 adb 检查实际通过后才勾选；不把 Kotlin `Assume` 占位或未执行设备检查写成通过。
