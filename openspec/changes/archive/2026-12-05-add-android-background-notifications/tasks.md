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

- [ ] 5.1 初始化 `flutter_local_notifications`、渠道 `work_updates`、小图标；登录后仅在尚未请求过时请求标准 `POST_NOTIFICATIONS` 权限，拒绝不重复请求；前台 resume 检查权限，恢复授权自动启用、撤销清理。实现发布/取消、稳定通知 ID 与本地通知清理。验证（执行后）：`background_notification_settings_test.dart::通知渠道work_updates小图标初始化`、`...::权限拒绝不阻塞业务且不重复请求`、`...::前台resume检查权限并自动启用`、`...::权限撤销后停止并清理` 及 test-plan `通知权限被拒绝` 的 adb 检查通过；对应 `... / 通知权限被拒绝`、`... / 前台恢复检查权限`、`... / 权限撤销与恢复`。
- [X] 5.2 实现冷启动 launch payload 保留、等 session 恢复/router ready 后 owner 校验消费一次，热启动共用 pending 链并进入既有 `/notifications/:id`；账号不符丢弃。验证：`background_notification_account_test.dart::冷启动保留payload等待session恢复和router ready后消费`、`...::冷启动session恢复前不丢弃launch payload`、`...::热启动onDidReceiveNotificationResponse进入既有路由` 与现有 `notification_deep_link_test.dart` 通过；对应 `... / 账号不一致丢弃跳转`。

## 6. 回归验证

- [ ] 6.1 运行上述 Dart 测试、Workspace `flutter analyze` 与 Android 可进程内 instrumentation；按 test-plan 用 adb 核对权限拒绝/撤销恢复、Doze、Force-stop、冷热点击；检查 Manifest/插件配置无 FGS、常驻通知、精确闹钟、battery exemption、FCM；确认退出/切号无残留任务和通知。验证（执行后）：`openspec validate add-android-background-notifications --strict` 通过，所选测试与 adb 检查实际通过后才勾选；不把 Kotlin `Assume` 占位或未执行设备检查写成通过。

## 证据复核（PR126，2026-12-06）

- 旧记录 `.cache/android-background-native-final7.log` 显示 `Pandora_API_36(AVD) - 16`（Android 16 / API 36），`Starting 7 tests`，其中 Doze、`POST_NOTIFICATIONS` 拒绝、force-stop 三项为 `SKIPPED`，`BUILD SUCCESSFUL`。该日志没有源码 commit 标识，也没有 adb 场景执行输出，不能作为 3.2/5.1/6.1 的设备验收证据；旧 fixture/APK 构建日志也只能证明可构建。
- 本次同步基线为 `726e12f8`（已合并 dev `e4a21c5f`）。工作区其后 `d53c2d00` 是已提交的 P1 服务端/OpenAPI 代码，不进入本次 Android APK。
- 构建源：`.cache/pr126-android-source/pandora_actions`（tracked `726e12f8`），Flutter 3.47.5 / Dart 3.13.4 / Gradle 9.3.1 / AGP 9.1.0，`dart pub get --offline --enforce-lockfile` 保持锁文件版本与 hash；真实 dev defines（API `https://8.153.105.132:8081`、TLS pin、`+08:00`）。
- 生产入口 APK：`.cache/pr126-main-field-debug.apk`，target `lib/main_field.dart`，SHA256 `F937BFD4989BA7A7BDB5B471C3B898FCC9683B333BE546AD05C979B882DE464E`。未登录启动停在登录页，`dumpsys jobscheduler` 无 `pandora.notifications.periodic` 活动任务，`dumpsys notification` 无本应用通知。
- 设备：AVD `Pandora_API_36`，`emulator-5554`，Android 16 / API 36，fingerprint `Android/sdk_phone64_x86_64/emu64x:16/BE2A.250530.026.D1/13818094:userdebug/test-keys`。
- Dart：后台三组、API 两组、首页/壳三组共 **131 tests passed**，日志 `.cache/pr126-android-targeted-tests.log`。
- Instrumentation：`WorkManagerNotificationPathTest` **4/4 OK**（`registerPeriodicTask15分钟CONNECTED唯一名`、`inputData包含apiBaseUrl且不依赖RuntimeHandle`、`未启用不注册WorkManager任务`、`Manifest与配置无FGS常驻精确闹钟batteryFCM`），日志 `.cache/pr126-instrumentation.log`。测试 APK SHA256 `2C9A34210AEF4E5B83C28554F99978CD14B01BCC74100AB74F3D0DBEB352C814`，其测试源码在 `4f163915..HEAD` 无差异；新 test APK 构建被 Gradle 配置缓存阻塞，未伪称由本次新构建。
- 设备夹具：`.cache/pr126-device-fixture-debug.apk`，SHA256 `45FBFF85E3DA8F7BABF9B5ACE9F89C2D827D979AB6A944B6E56CC533193DC31A`。入口使用 fake 会话/通知列表，但 `FieldApp`、后台协调、WorkManager、本地通知与路由均走生产实现；不是真实后端登录替代。
- 后台注册：夹具登录后 WorkManager 注册 `androidx.work.systemjobscheduler:u0a150`，约束含 `CONNECTED`；force-stop 后该活动 JOB 消失，重新打开后以新 JOB id 恢复注册且未出现重复活动任务。
- 本地通知：渠道 `work_updates`、通知 id 501、小图标资源；通知标题/正文正确；热启动点击进入既有通知详情；通知存在时 `am kill` 进程后点击，冷启动仍进入既有 `/notifications/:id` 详情。
- 权限：`pm revoke POST_NOTIFICATIONS` 后 `granted=false`，回前台后任务与通知被清理；`pm grant` 后回前台重新注册任务。
- 5.1 保持未勾选：上述仅验证撤销/恢复；未实测“从未请求过时首次系统弹框拒绝且业务不阻塞”的 adb 验收点，按 review 缺证据保持待验证。
- 退出：夹具退出登录后无活动后台任务、无本应用通知。
- 未验证：`dumpsys deviceidle force-idle` 返回 `Unable to go deep idle; not enabled`，Doze 场景无法在本 AVD 验证；账号切换仅由 Dart 测试覆盖，未做设备级切号。因此 6.1 保持未勾选。
