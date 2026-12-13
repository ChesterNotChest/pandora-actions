# Tasks

## 1. 证据、配置与范围冻结

- [x] 1.1 固定官方依据、`sdk_doc` 与 ZIP 基线：记录 EMAS Android SDK 4.0.1 发布说明（2026-11-13 更新 / 2026-11-12 SDK 更新）、4.x 接入指南、厂商通道/辅助弹窗、4.x 升级指南、账号管理接口的链接与版本；记录 `sdk_doc` 为官方 Android SDK 4.x 指南（示例 4.0.0），用于步骤对齐；确认 `OneSDK-2026-12-11-10-24-33.zip` 文件表仅含 `push 4.0.1`、`els 1.0.0`、`error 1.1.0`、`logger 1.2.0`、`utdid 2.9.0` 五个 AAR。验证：proposal/design 的 ZIP 清单与官方链接一致；不声称 ZIP 含厂商扩展；不读取/复制 `sdk_doc`/ZIP 凭据行或本地凭据文件。
- [x] 1.2 冻结 provider 与范围：EMAS 4.0.1 主 SDK + third-push + 小米/华为/荣耀/OPPO/vivo/魅族扩展包；服务端使用 PushV2（`com.aliyun:push20160801:2.1.10`）；不做 iOS/Web/FCM/自建长连接/轮询回退。验证：design D1/D2/D6 与实际依赖/配置候选一致；六个厂商均写入本批实现。
- [ ] 1.3 确认 EMAS 控制台与部署参数归属：AppKey/AppSecret、ECS 实例 RAM 角色（如 `PandoraEcs`）与最小权限 `mpush:PushV2`、厂商平台 AppID/AppKey/Secret、辅助弹窗 Activity、Android 包名。Android `namespace`/`applicationId` 已设置为 `com.pandora.actions`；以构建 APK 的 applicationId 与安装包为验收。验证：`adb shell pm list packages | rg com.pandora.actions` 与 APK `applicationId` 一致；控制台登记包名一致；客户端参数只经环境变量/本地属性注入，不落版本库；服务端不配置 AccessKey ID/Secret。
  - [x] 1.3.1 ECS 角色与 PushV2 权限实测（2026-12-13）：实例元数据返回 `PandoraEcs` 及 `Success` 临时凭据；在 ECS 内使用临时凭据向测试账号 `pandora-emas-avd` 调用 PushV2，HTTP 200，`RequestId=01A26DA8-E804-55DB-BB3C-7E1592932A60`，`MessageId=14894819959121152`。
  - [ ] 1.3.2 完成各厂商控制台参数及部署配置确认；当前 ECS 服务镜像为 `pandora-server:dev-235ab527`，尚无 EMAS 环境变量，等待本 PR 经 dev 正式发布。
- [x] 1.4 固定 ZIP 差异清单：逐项确认 ZIP 提供主 SDK 4.0.1 与四个辅助 AAR，但不提供 `alicloud-android-third-push` 及小米/华为/荣耀/OPPO/vivo/魅族扩展；不把 ZIP 当作完整集成包。验证：design D2 的差异表与实际 ZIP 文件表一致；ZIP 内无接入文档，接入步骤以仓库根目录 `sdk_doc` 和官方 4.x 指南为准，未发现独立于 `sdk_doc` 的额外用户文档。

## 2. 删除旧原生/后台通知机制

- [x] 2.1 删除 Flutter 后台通知实现：`lib/field/features/notifications/background/background_notification_workmanager.dart`、`background_notification_poller.dart`、`background_notification_session.dart`、`background_notification_state_store.dart`。验证：`rg -n "BackgroundNotification|background_notification" pandora_actions/lib` 无残留；对应 `frontend--field-background-notifications / 旧后台检查机制完全移除 / 代码审查无旧路径`。
- [x] 2.2 删除后台通知测试与 Android instrumentation：`test/field/notifications/background/` 四个文件、`android/app/src/androidTest/kotlin/com/pandora/actions/WorkManagerNotificationPathTest.kt`；移除 `backend_api_field_api_test.dart` 中仅覆盖后台轮询的用例。验证：测试目录不再引用 WorkManager/本地通知；对应 `... / 依赖与 Manifest 无旧机制`。
- [x] 2.3 清理依赖与构建：`pubspec.yaml` 删除 `workmanager`、`flutter_local_notifications`，执行 `flutter pub get` 更新 `pubspec.lock`；`android/app/build.gradle.kts` 删除全部 `androidx.work` 依赖（`work-testing`、`work-runtime`）；复核 desugaring 是否仍被其他依赖需要；`AndroidManifest.xml` 删除 WorkManager FGS 的 `tools:node="remove"` 条目；删除 `res/raw/keep.xml`（其 `tools:keep="@drawable/ic_stat_notification"` 仅为旧通知图标规则）。验证：`flutter pub get`/`flutter analyze` 与 Android 构建通过（执行后勾选）；`rg -n "workmanager|flutter_local_notifications|androidx\\.work|work-testing|ic_stat_notification|keep\\.xml" pandora_actions/lib pandora_actions/android pandora_actions/pubspec.yaml pandora_actions/pubspec.lock` 无命中；最终 APK 不含 WorkManager 运行时。
- [x] 2.4 清理通知仓储中仅为后台轮询服务的条件分支：`notification_repository.dart` 移除 `conditional`/`notModified`（保留 `total`）；`notification_api_repository.dart` 固定 `invokeFull`；`lib/field/splash/field_home_preload.dart` 的 `_Notifications.page` 移除 `conditional` 转发或改为 full 读取；同步 `notification_api_repository_test.dart`。验证：通知列表/详情/标读/删除测试通过；`rg -n "conditional|notModified" pandora_actions/lib/field/features/notifications pandora_actions/lib/field/splash/field_home_preload.dart` 无通知轮询条件分支；`BackendApi.invokeConditional` 仍保留给其他合法功能使用（不误删）。
- [x] 2.5 验证新包安装不保留兼容层：不新增清理 Activity/Service/Receiver/启动调用，不读取旧任务名、旧本地通知或旧账号状态；检查差分与最终 APK 无 `androidx.work`、WorkManager 组件或旧任务入口。验证（执行后）：`rg`/APK 检查通过；对应 `... / 依赖与 Manifest 无旧机制`。

## 3. Android EMAS SDK 与厂商通道

- [x] 3.1 配置 Maven 仓库、依赖与 applicationId：在既有 `android/build.gradle.kts` 的 `allprojects.repositories` 保留 `google()`/`mavenCentral()` 并增加阿里云 releases、荣耀与华为仓库；`android/app/build.gradle.kts` **只通过 Maven** 引入 `alicloud-android-push:4.0.1` 及 `alicloud-android-third-push:4.0.1`、`-xiaomi/-huawei/-honor/-oppo/-vivo/-meizu:4.0.1`；固定版本、保留传递依赖；ZIP 五个 AAR 仅作输入/版本基线，不放入 `libs`、不使用 `implementation(files(...))`/`api(files(...))`/`compileOnly(files(...))`、不使用 `@aar`/`transitive=false`；ZIP 不提供厂商包。工作区未提交的 `namespace`/`applicationId = "com.pandora.actions"` 是已确认实现前提，计划以此新包为基线。验证（执行后）：Gradle 依赖解析成功；`assembleRelease` 后 APK 的 applicationId 为 `com.pandora.actions`；`./gradlew :app:dependencies --configuration releaseRuntimeClasspath` 无动态版本，并对照 ZIP 记录主 SDK/辅助件实际解析版本；差异只记录、不自动强制 pin；APK 含目标 ABI 的 SDK native 库；六厂商模块均来自官方 Maven 而非 ZIP；`android/app/libs` 若存在为空且 Android 目录无 `.aar`。
- [x] 3.2 新增 `PandoraApplication.kt`：主线程用 `PushInitConfig`（BuildConfig 注入 AppKey/AppSecret）→ `PushServiceFactory.init(config)` → 设置 debug/release 日志等级与 `setDebug` → 创建 `work_updates` 渠道 → 小米/华为/荣耀/OPPO/vivo/魅族注册；Manifest `android:name=".PandoraApplication"`、华为/荣耀/vivo 元数据；不使用 appkey/appsecret Manifest 元数据；`buildFeatures.buildConfig = true`；若新增推送进程，在对应进程同样 init。验证（执行后）：冷启动无崩溃；`adb logcat -s EMAS_PUSH` 出现初始化/注册日志；release 日志为 `LOG_ERROR` 且 `setDebug(false)`；对应 `... / 中国大陆 Android 使用 EMAS 厂商通道`。
- [x] 3.3 新增 `pandora/.../push/PandoraMessageReceiver.kt`、`PushPopupActivity.kt`、`EmasPushBridge.kt`；Manifest 声明 Receiver 三个 action、PopupActivity 的 `agoo://${applicationId}/thirdpush` 过滤器、华为/荣耀/vivo 元数据。验证（执行后）：`EmasPushPathTest.kt` 的 Manifest/组件/渠道断言通过；对应 `... / 厂商通知点击回到应用`、`... / 不依赖到达或清除回调`。
- [x] 3.4 接入权限请求与注册前置：`MainActivity.kt` 注册 `RequestPermission` launcher 与 MethodChannel `pandora/emas_push`；实现 `requestPermission`、`notificationsEnabled`、`registerAndBind`、`unbindAndClear`、`consumePendingTap` 与事件通道；仅在标准 OS 通知权限可用后 register，`register` 幂等、`bindAccount` 在 register 成功后执行；不新增独立隐私同意状态；按实际推送进程执行。验证（执行后）：权限拒绝/恢复、绑定/解绑、冷启动读取在设备上可用；对应 `... / 后台系统通知随登录自动启用...`、`... / 系统通知内容与账号生命周期安全`。
- [ ] 3.5 服务端侧厂商参数联调：确认 EMAS 控制台已配置小米/华为/荣耀/OPPO/vivo/魅族密钥与回执（魅族未配置回执不下发）；服务端 PushV2 使用 `PushTask.Notification.Android.ChannelId=work_updates`、`PushTask.Notification.Android.VendorChannelActivity=com.pandora.actions.push.PushPopupActivity`。验证（执行后）：六个厂商离线通知与点击均通过；未配置 `VendorChannelActivity` 时明确失败，不伪装成功。

## 4. Flutter 注册、绑定、权限与点击

- [x] 4.1 新增 `lib/field/features/notifications/push/emas_push_gateway.dart`：MethodChannel/EventChannel 封装、错误映射、测试 fake；payload 格式校验与 `ownerUserId:notificationId` 复用。验证：单元测试覆盖成功、错误码、非法 payload；对应 `... / 通知点击复用既有详情路由`。
- [x] 4.2 新增 `emas_push_coordinator.dart`：登录/恢复 → 权限检查 → 注册绑定；resume 幂等重试；退出/换号/权限撤销 → 解绑清理；`permission_requested` 应用级标记复用 `SecureKeyValueStore`。验证（执行后）：`emas_push_settings_test.dart` 全部通过；对应 `... / EMAS 设备注册与账号绑定随登录建立`、`... / 后台系统通知随登录自动启用且不改变通知页界面`。
- [x] 4.3 新增 `notification_push_taps.dart`/bootstrap 接线：`onNotificationOpened` 先持久写槽；Flutter bootstrap 安装 listener 后主动 `consumePendingTap` 一次回收监听前 payload；运行时事件也调用同一读取确认；native 仅在 Dart 确认读取时原子清槽，重复读取最多一个取得 payload；session 恢复等待、owner 校验、同一 payload 只导航一次；`field_app.dart` 用 push coordinator 替换后台 coordinator，删除 `_backgroundTransition`/`_startBackgroundNotifications`，保留 router ready 后导航与账号复核。验证：冷/热启动、engine 已附着但 listener 未安装、监听前事件丢失后主动回收、账号不符、重复点击测试通过；对应 `... / 通知点击复用既有详情路由`。
- [x] 4.4 `main_field.dart` 删除 `BackgroundNotifications.bootstrapMain()`；改为 push 桥初始化 + `consumePendingTap()` 持有冷启动 payload；未登录不注册/绑定。验证：入口启动、登录页、恢复会话路径无旧插件调用；对应 `... / 未登录不运行`。
- [x] 4.5 清理通知页/FieldApp 中后台状态残留：不新增开关/说明/设置卡片/页内重试；通知页 UI 与既有测试不变。验证：现有通知页测试通过；`rg -n "后台检查|后台通知设置|enableGeneration|baselineCompleted" pandora_actions/lib` 无残留。
- [x] 4.6 落实离线注销边界（已选 A）：退出/换号立即 `unbindAndClear`，失败记录 pending unbind 并保留下一次联网重试；resume/启动先重试旧账号解绑，再绑定当前账号；不新增后端 device 表/注册接口/会话撤销；保留现有事件标题/正文与系统默认锁屏展示，不改通用文案、不以本地通知/轮询补偿。验证（执行后）：在线退出解绑；离线退出不声称远端已解绑；断网重开后先重试旧解绑；对应 `... / 退出或换号` 与 `... / 认证与网络失败`。

## 5. 后端 after-commit 推送

- [x] 5.1 增加服务端依赖与配置：`pom.xml` 固定 `com.aliyun:push20160801:2.1.10`；**当前** `application.yml` 与 `application-prod.yml` 没有 `pandora.push.emas.enabled` 键（现有 `enabled: true` 属 flyway/holiday，不是 EMAS），实施时必须在两个文件都新增/统一为 `pandora.push.emas.enabled: ${EMAS_PUSH_ENABLED:false}`，prod 不得保留 true 硬编码；配置 AppKey、`credential-mode=ecs_ram_role`、`role-name`、endpoint/region；不增加 AccessKey ID/Secret；`.env.example` 增加变量说明；`application-test.yml` 使用 fake port。验证（执行后）：`EMAS_PUSH_ENABLED=false` 时（含 prod）装配 Noop、不推送；`true` 时缺确定性静态配置启动失败；ECS 角色/元数据不可用只按运行时 best-effort 记录，不阻止启动；首次部署 false 可启动；测试不访问真实网络。
- [x] 5.2 新增 `NotificationPushPort`、`NotificationPushMessage`、`NotificationPushScheduler`、`EmasNotificationPushAdapter`、`EmasPushProperties/Configuration`；用 `EcsRamRoleCredentialProvider` + `com.aliyun.credentials.Client(provider)` + `teaopenapi.Config.setCredential(...)` 构建 PushV2 客户端；实现 PushV2 `Target/Notification.Android` 字段映射、`PushV2Request.IdempotentToken`、有界 executor、每个收件人独立异常隔离、最多一次重试；不使用 V1 平铺字段。验证：`NotificationPushContractTest` 字段断言通过；无 AccessKey 字段；对应 `... / 提交后按账号推送`。
- [x] 5.3 改造 `NotificationOperations`：仅在 `publishTaskEvent` 新建、`informational` 新建、`requestHandover` 新建路径登记 after-commit；`resolve` 结案本身不额外推送，但若其通过 `publishTaskEvent` 新建审核结果通知，则该结果事件按新建路径登记；`resolveHandover` 只更新原事件、不新建结果通知，因此不登记；同 PR 的 `CustomerLiaisonService.create/review` 只通过同一调度登记 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED`；`replayInsert`、已存在事件、关系刷新不登记；确保登记的是实际保存的收件人集合。验证：`NotificationPushTest` 的新建/结案结果/回滚/重放/刷新/失败用例及 13 事件参数化通过；对应 `... / 新建通知事件在事务提交后尽力推送` 与 `... / 结案产生结果事件时按新事件推送`。
- [x] 5.4 合同与回归：以同 PR 客户对接计划新增接口和字段完成后的契约为基线，确认 EMAS 接入自身无额外 Controller/DTO/DB/OpenAPI 变更；保留客户对接计划要求的接口、字段和三事件；对比 EMAS 接入前后的契约差分，既有及新增通知 API 测试通过。验证（执行后）：`NotificationOpenApiContractTest` 与通知回归通过；对应 `... / 公开契约不变`。
- [x] 5.5 配置/发布顺序：首次部署 `EMAS_PUSH_ENABLED=false` 发布 Noop 版本，配置齐全后再将同一变量设为 true；回滚将同一变量设回 false，恢复 Noop 继续服务，不回退客户端轮询。验证：dev/test/prod 三种配置的启动行为符合 design；不把 AccessKey/AppSecret 写入日志或版本库；角色权限仅为 `mpush:PushV2`。

## 6. 规格与删除一致性

- [x] 6.1 核对主规格与 delta：`frontend--field-background-notifications` 删除四条旧要求并新增五条；**同步/归档时把主规格 `openspec/specs/frontend--field-background-notifications/spec.md` 的 Purpose 从“后台检查/本地通知/约 15 分钟调度”改为“EMAS 系统推送、无 WorkManager/本地通知、接受 provider 延迟”**；`frontend--field-notification` 两处推送定位更新；`backend--notification` 新增 after-commit 推送并修改请求式模型表述。验证：`openspec validate replace-android-background-notifications-with-emas-push --strict` 通过（执行后勾选）；无自相矛盾或残留 WorkManager 要求。
- [x] 6.2 核对删除清单：design D7 中每个“删除”路径均不存在或已迁移；“修改”路径与任务一致；按删除清单实施，`pubspec.lock` 由 `flutter pub get` 更新，主规格在 sync/archive 同步。验证：`rg`/目录检查通过；不要求 `git status` 只含规划文件。

## 7. 测试与设备验证（未执行前不勾选）

- [x] 7.1 新增并运行 Flutter 测试：`emas_push_settings_test.dart`、`notification_push_tap_test.dart`、`notification_return_refresh_test.dart`，更新 `notification_api_repository_test.dart`；覆盖登录/恢复绑定、权限拒绝/恢复、退出/换号、绑定失败重试、冷/热点击、账号不符、重复消费；依 `frontend--field-notification / 会话与返回刷新保持通知上下文 / 处理后逐级返回` 验证真实任务处理返回、PENDING 重取、列表/摘要、滚动与首页未读联动。运行 test-plan 中所有 Flutter locator，执行后勾选。
- [ ] 7.2 运行 Android instrumentation 与 release 验收：新增 `EmasPushPathTest.kt` 覆盖 Application/Receiver/PopupActivity/厂商元数据/`work_updates` 渠道/无 WorkManager/FGS/精确闹钟/回调签名；执行 `./gradlew :app:dependencies --configuration releaseRuntimeClasspath`、`./gradlew :app:assembleRelease` 与 `./gradlew :app:connectedDebugAndroidTest`，核对 Maven 只引入 4.0.1 及传递依赖、无 `libs` AAR、APK 的 arm64-v8a/armeabi-v7a/x86_64 三种 Flutter 目标 ABI 均含 `libels.so`/`libjnidispatch.so`、release 混淆和日志配置正确。验证：命令实际通过后勾选。已核实（2026-12-12T19:07:40）：`TEST-Pandora_API_36(AVD) - 16-_app-.xml` 的 `EmasPushPathTest` 7/7 通过；release 依赖报告与 APK 构建通过。2026-12-13 按用户确认解除第四种 ABI 要求，现有 APK 三种目标均含两个 SDK so；本项保留本轮回调修复后的 instrumentation 与 release 验收待办。
  - [x] 7.2.1 模拟器复验（2026-12-13）：API 36 AVD 安装匹配的 Debug APK 与 androidTest APK 后，执行 `adb shell am instrument -w com.pandora.actions.test/androidx.test.runner.AndroidJUnitRunner`，7/7 通过，含真实 SDK 注册、测试账号绑定和解绑回路。
- [x] 7.3 新增并运行后端测试：`NotificationPushTest`、`NotificationPushContractTest`、`EmasPushConfigurationTest`、`NotificationArchiveVisibilityMysqlTest`、`NotificationHierarchyCandidateTest`，在既有 `NotificationOpenApiContractTest` 增加 `notificationPageDeclaresNoPushFields`；依 backend--notification 的对应 scenario 执行 test-plan 全部后端 locator，覆盖 after-commit、回滚、重放、失败隔离、配置、归档/层级、字段映射及 OpenAPI。验证：目标后端 locator 实际执行通过；MySQL 相关目标类 21/21 通过。
- [ ] 7.4 设备验收：本变更使用新 applicationId，先 `adb uninstall com.example.pandora_actions` 并确认旧包不存在、旧包周期任务停止、旧通知清除、旧本地假数据丢弃，再安装 `com.pandora.actions`；新包需重新登录，确认服务端按账号返回业务数据并重新绑定 EMAS。检查新包无周期任务与旧状态读取。小米/华为/荣耀/OPPO/vivo/魅族分别验证注册 token、离线通知、点击详情；验证权限拒绝/恢复/撤销、退出/换号及冷启动点击。保存 adb 日志和设备记录，按 test-plan 的相应 scenario 验收。
- [x] 7.5 静态与设备验收：源码/依赖无 `workmanager`、`flutter_local_notifications`、`BackgroundNotification*`、`pandora.notifications.periodic`、FGS/exact alarm/battery/FCM 残留；确认旧包已卸载；按 `com.pandora.actions` 过滤 JobScheduler 与通知记录，断言新包无周期后台通知任务、使用 `work_updates`。保存执行结果，执行后勾选。

## 8. 评审、提交与归档边界

- [x] 8.1 由 Codex（独立评审）审阅 proposal/design/spec delta/test-plan/tasks；作者不自行写 `review.md`、不伪造 APPROVE；评审意见导致计划变化时先修订并重新评审。验证：`review.md` 由评审方生成并通过；未通过前不进入实现。
- [x] 8.2 用户明确授权后，完成实现、提交、推送并建立 PR #137（目标 `dev`，待审）。验证：PR #137 状态为 OPEN，分支为 `feat/replace-android-background-notifications-with-emas-push`。
- [ ] 8.3 实现完成并通过独立 verify 后，按官方 sync/archive 流程同步主规格，并明确重建/替换三个 main capability test-plan sidecar：
  - `openspec/specs/frontend--field-background-notifications/test-plan.md`
  - `openspec/specs/frontend--field-notification/test-plan.md`
  - `openspec/specs/backend--notification/test-plan.md`
  验证：三个 sidecar 不再勾选旧 `background_notification_*`/WorkManager 映射，改为本 change 的 EMAS/after-commit 映射；当前三个 sidecar 已同步，archive 尚未执行。

## 9. PR #137 正式审查 P1 修复（2026-12-13）

- [x] 9.1 Flutter 生命周期统一排队：`field_app.dart` 的登录、前台 resume、退出、换号改为同一 `_enqueuePushOperation` 串行队列，操作入队后才执行；旧账号 `stop()` 不再提前调用，B 的 start/resume 必须排在 A 的 stop 之后。验证：`field_push_transition_test.dart::A解绑未完成时B登录并resume不提前绑定B` 通过，断言 A `unbind:start` 后、gate 完成前无 B bind，最终 B bind 晚于最后一个 `unbind:end` 且归属 B。
- [x] 9.2 Coordinator 在途 Future：`emas_push_coordinator.dart::start` 先登记并复用同一在途 Future，重复 start 不再用空 Future 覆盖；`stop()` 等待该真实 Future。验证：`emas_push_settings_test.dart::重复start复用实际在途绑定且stop等待真实bind结束` 通过；定向 Flutter 两文件 29/29 通过，四个推送文件最终 50/50 通过。
- [x] 9.3 原生有效期与顺序：新增 `PushBindingGuard.kt`，用 generation/desired 管理 register→bind 的有效性；`EmasPushBridge.kt` 在 timeout 时作废当前 generation，旧 register 成功不得再 bind；register/bind/unbind 回调统一派发主线程，与 MethodChannel/timeout 串行；bind/unbind 成功回调先确认 token 有效再回复，旧 A 不会假成功并跳过 reconcile；register→bind 沿用同一 generation，不替换 timeout action；已发出的旧 bind/unbind 迟到成功按当前 desired 重放（B 已登录重绑 B、已退出重解绑），修正操作沿用同一 generation。验证：Kotlin `PushBindingGuardTest` 9/9 通过（`build/app/test-results/testDebugUnitTest/TEST-com.pandora.actions.push.PushBindingGuardTest.xml`），`EmasPushBridge.kt` 随 `:app:compileDebugKotlin` 编译通过。
- [x] 9.4 定向静态/测试执行：`dart analyze` 改动实现与测试 0 issues；`field_session_isolation_test.dart` 1/1 通过；`git diff --check` 通过；未重跑全量 Flutter/后端/真实设备套件。验证：命令结果记录于 review.md 的 Follow-up Review Record。
- [ ] 9.5 真实 EMAS/设备复现两个 P1 的交错时序：register timeout 后退出/换号、已发出 bind 迟到完成、A unbind 未完成时 B 登录+resume。当前只有 Flutter 假网关与原生纯状态机证据，未执行 connectedAndroidTest/真机。验证：设备日志/控制台绑定账号与最终 device 绑定归属；未执行前保持未勾选。
- [x] 9.6 ABI 支持范围确认：用户于 2026-12-13 确认超出当前 Flutter APK 目标范围的架构无需补做，已有实现保留。design、test-plan 与 7.2 已统一为 arm64-v8a/armeabi-v7a/x86_64 三种目标；现有 APK 每种目标均含 libflutter.so、libels.so、libjnidispatch.so。验证：用户决策及现有 APK ZIP 内容核对。
