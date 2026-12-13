# Test Plan

<!-- 场景与测试映射；checkbox 表示已验证/已映射。设备与厂商离线项仍需真机/厂商模拟器 + 宿主 adb。 -->

## frontend--field-background-notifications

<!-- Coverage note（组级）：emas_push_settings_test.dart、notification_push_tap_test.dart、EmasPushPathTest.kt 均已创建；`EmasPushPathTest` 的 connectedDebugAndroidTest 结果为 7/7 passed（`build/app/outputs/androidTest-results/connected/debug/TEST-Pandora_API_36(AVD) - 16-_app-.xml`，2026-12-12T19:07:40）。2026-12-13 PR #137 正式审查 P1 补充：`field_push_transition_test.dart`、`emas_push_settings_test.dart::重复start复用实际在途绑定且stop等待真实bind结束`、`PushBindingGuardTest.kt` 已创建并通过定向执行（四个 Flutter 推送定向文件最终 50/50，Kotlin 9/9）；真实 EMAS 设备交错时序仍未验证。 -->

### Requirement: EMAS 设备注册与账号绑定随登录建立

#### Scenario: 首次登录完成注册与绑定

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::登录后注册并绑定当前账号`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限可用才注册绑定`
  - [ ] adb 设备检查：登录后在 EMAS 控制台设备信息中确认 deviceId 与当前账号绑定；按账号发送测试通知可达，不依赖固定日志字符串
- Assertion scope: 登录/恢复会话后调用一次 `registerAndBind(当前 userId)`；权限不可用时不注册不绑定；不显示开关、状态说明或设置卡片。

#### Scenario: 同账号重启幂等确认

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::冷启动已注册设备只做绑定确认`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::重复绑定同账号不产生第二套状态`
  - [X] `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/EmasPushPathTest.kt::PandoraApplicationInitializesPushBeforeVendorRegistrations`
  - [X] `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/EmasPushPathTest.kt::PandoraApplicationRegistersAllVendorsAfterPushInit`
  - [X] 源码静态检查：`PandoraApplication.kt` 中 `PushServiceFactory.init` 早于 `setLogLevel`/`setDebug` 和六个厂商 register；release 分支使用 `LOG_ERROR` 且 `setDebug(false)`
- Assertion scope: 原生已保存 deviceId/绑定账号时，进程启动重新执行 `PushServiceFactory.init` 与厂商初始化；`PandoraApplication.onCreate` 的 `PushServiceFactory.init` 必须早于六个厂商 register；日志等级调用必须在 init 之后、厂商注册之前；release 使用 `LOG_ERROR` 且 `setDebug(false)`；同账号 `bindAccount` 幂等，不重复注册新设备、不产生第二套绑定。
- Coverage note: `EmasPushPathTest.kt` 已创建并执行；connectedDebugAndroidTest 的 7 个用例全部通过（结果 XML：`build/app/outputs/androidTest-results/connected/debug/TEST-Pandora_API_36(AVD) - 16-_app-.xml`，2026-12-12T19:07:40）。

#### Scenario: 绑定失败不阻塞业务

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::绑定失败不阻塞登录且下次resume重试`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::绑定失败不循环重试`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::timeoutInvalidatesRegisterAndLateSuccessCannotBind`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::registerTimeoutAlsoInvalidatesBindStartedFromSameCall`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::timeoutOfIssuedBindMakesLateSuccessUnbind`
- Assertion scope: 注册/绑定抛错或返回失败码时登录状态与业务请求不受影响；本轮结束，下一次 resume 再试一次；不忙等待、不重复弹框。原生 timeout 作废当前 generation，迟到 register 成功不得再发起 bind；已发出的 bind 在 timeout 后迟到成功必须按当前 desired（未绑定）重解绑。
- Coverage note: `PushBindingGuardTest.kt` 2026-12-13 定向执行 9/9 通过（`build/app/test-results/testDebugUnitTest/TEST-com.pandora.actions.push.PushBindingGuardTest.xml`，`tests="9" failures="0" errors="0"`）。

#### Scenario: 一账号多设备

- Test/check:
  - [ ] adb 设备检查：两台设备/两个模拟器分别登录同一账号，EMAS 控制台按账号发送测试通知，两台均收到；其中一台退出后另一台仍可收到
- Assertion scope: 账号绑定是设备级；同一账号多设备并存，单设备退出只解绑该设备。

### Requirement: 中国大陆 Android 使用 EMAS 厂商通道

#### Scenario: 厂商离线通知可展示

- Test/check:
  - [X] `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/EmasPushPathTest.kt::Manifest包含ApplicationReceiverPopup与厂商元数据`
  - [X] `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/EmasPushPathTest.kt::ReceiverOnNotificationOpened签名与Manifest三action`
  - [ ] 真机检查（小米）：在 EMAS 控制台设备信息或小米 SDK 自身 TAG（非固定 EMAS_PUSH 字串）确认厂商注册/token 成功；杀进程后从 EMAS 控制台按账号发通知，标题/正文与事件文案一致、渠道为 `work_updates`
  - [ ] 真机检查（华为）：在 EMAS 控制台设备信息或华为 SDK 自身 TAG 确认厂商 token 成功；离线通知标题/正文与事件一致、渠道为 `work_updates`
  - [ ] 真机检查（荣耀）：在 EMAS 控制台设备信息或荣耀 SDK 自身 TAG 确认厂商 token 成功；离线通知标题/正文与事件一致、渠道为 `work_updates`
  - [ ] 真机检查（OPPO）：在 EMAS 控制台设备信息或 OPPO SDK 自身 TAG 确认注册成功；离线通知标题/正文与事件一致、渠道为 `work_updates`
  - [ ] 真机检查（vivo）：在 EMAS 控制台设备信息或 vivo SDK 自身 TAG 确认 regId 成功；离线通知标题/正文与事件一致、渠道为 `work_updates`
  - [ ] 真机检查（魅族）：在 EMAS 控制台设备信息或魅族 SDK 自身 TAG 确认 pushId 成功，并确认魅族回执已配置；离线通知标题/正文与事件一致、渠道为 `work_updates`
- Assertion scope: 六个厂商扩展包与初始化/元数据生效，厂商 token 上报成功；后台/进程被杀时仍能展示通知，六厂商均校验标题/正文与事件文案一致、渠道为 `work_updates`。六厂商扩展来自官方 4.x Maven，不由 ZIP 提供；仅小米/荣耀/vivo 的厂商原生版本在 4.0.1 发布说明中明确，其余以扩展包解析结果为准。
- Coverage note: 厂商离线送达依赖真实厂商设备与控制台配置；模拟器/ACCS 自有通道不能替代。

#### Scenario: 厂商通知点击回到应用

- Test/check:
  - [ ] 真机检查：点击小米/华为/荣耀/OPPO/vivo/魅族通知，应用打开并进入既有 `/notifications/:id` 详情，不停留在空白 `PushPopupActivity`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::热点击进入既有通知详情`
- Assertion scope: `PushPopupActivity` 只做中转，`onNotificationOpened` 收到 payload，详情路由与自有通道一致。

#### Scenario: 不依赖到达或清除回调

- Test/check:
  - [X] `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/EmasPushPathTest.kt::Receiver只依赖点击回调声明`
  - [ ] 真机检查：厂商通道未触发 `onNotification` 时点击仍能进入详情
- Assertion scope: 实现不注册/不依赖 `onNotification`、`onMessage`、`onNotificationRemoved` 的业务分支；只以 `onNotificationOpened` 驱动跳转。

### Requirement: 推送只由新建通知事件触发且不建立第二套通知语义

#### Scenario: 新建事件按收件人推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::推送标题正文与事件一致`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::PushV2目标为ACCOUNT且payload含owner与id`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2客户端使用ECSRamRoleCredentialProvider`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::配置绑定不含AccessKey字段`
- Assertion scope: 只为本次实际收件人推送；`PushTask.Target.Type=ACCOUNT`、`Target.Value=userId`、`Target.Platform=ANDROID`；标题/统一正文与详情一致；payload 为 `<ownerUserId>:<notificationId>`；PushV2 客户端通过 `EcsRamRoleCredentialProvider` + `credentials.Client` 注入 `Config.setCredential`，不读取 AccessKey 属性。
- Coverage note: 这些 `NotificationPushTest`/`NotificationPushContractTest` 均已创建；该场景的详情由 backend 同名场景的测试覆盖，执行状态以 locator 勾选为准。

#### Scenario: 结案产生结果事件时按新事件推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveResultEventPushesToRecipients`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveHandoverWithoutNewEventDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::requestEventDoesNotRepushOnResolve`
- Assertion scope: `resolve` 通过 `publishTaskEvent` 创建结果事件时，只为结果事件实际收件人 after-commit 推送；`resolveHandover` 只更新原事件、不新建结果事件，因此不推送；原请求事件不因结案重复推送。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 事务回滚不推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::事务回滚不推送`
- Assertion scope: 通知保存后业务回滚时 after-commit 不执行，fake port 调用次数为 0。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 重放或关系刷新不重复推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::幂等重放不推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::关系刷新不推送`
- Assertion scope: `publishTaskEvent`/`informational` 返回已存在事件时不登记推送；关系刷新只补关系，不产生推送。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 推送失败不影响应用内通知

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::推送失败不回滚业务`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::端口异常只记录不抛出`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::EMAS异常日志包含请求编号和错误码`
- Assertion scope: port 抛异常时业务事务已提交、事件/关系/读态不变；异常被隔离，不反向影响 Controller 响应；不进入循环重试。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 删除或失权后点击

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::点击后按当前权限进入既有详情`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::删除失权后点击按当前权限拒绝`
  - [X] `pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问`
  - [X] `pandora_actions/test/field/notifications/notification_pages_test.dart::left swipe reveals actions; failure preserves row; deletion removes it`
- Assertion scope: 客户端只负责导航；详情请求仍走服务端当前权限与本人关系校验，失权不显示旧正文；个人删除成功移除行/本地不再显示，失败保留原行，重试成功才消失。

### Requirement: 通知点击复用既有详情路由

#### Scenario: 冷启动等待会话恢复

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::冷启动保留payload等待session恢复和router ready`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::冷启动session恢复前不丢弃payload`
- Assertion scope: `consumePendingTap` 读取原生槽时立即清空；Dart 在 session 恢复前只在内存保留；session 恢复且 owner 一致、导航成功后才清空 Dart pending。

#### Scenario: 热启动复用同一链

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::热点击进入既有通知详情`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::engine已附着但监听器未安装时保留槽待监听器就绪后一次消费`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::启动读取与事件读取并发时最多一个取得payload`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::热点击后原生槽为空且下一次启动不再导航`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::热点击导航成功后清空DartPending`
  - [ ] adb 设备检查：应用前台时点击通知，`MainActivity` 不重建、进入既有详情
- Assertion scope: `onNotificationOpened` 先持久写槽；Flutter bootstrap 安装 listener 后主动 `consumePendingTap` 一次，回收监听前事件；运行时事件也调用同一确认读取；native 仅在 Dart 确认时原子清槽，启动读取/事件读取并发至多一个取得 payload，Dart 对同一 payload 只导航一次。session 未恢复时 Dart 只在内存保留，导航成功后才清空 Dart pending；随后冷启动读取原生槽为空，不重复导航。不新增页面。

#### Scenario: 监听器安装前事件丢失后主动回收

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::监听器安装前事件丢失后主动回收`
- Assertion scope: `onNotificationOpened` 已持久写槽但事件在 listener 安装前丢失；bootstrap 安装后主动 `consumePendingTap` 一次取得并原子清槽，随后只导航一次，不永久卡住。

#### Scenario: 账号不一致丢弃

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::账号不一致丢弃系统通知跳转`
- Assertion scope: 当前 userId 与 payload owner 不同时清空且不导航；不显示旧账号标题/正文。

#### Scenario: 重复点击只消费一次

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::重复投递只消费一次`
- Assertion scope: 冷/热路径同时投递或连续点击时只产生一次导航；冷启动 `consumePendingTap` 原子读取并清空原生槽；热点击 bridge 只投递事件、不直接清槽，原生槽在 Dart 确认（ack）前必须保持可取，Dart 收到事件后调用同一 `consumePendingTap` 原子读取并清槽；Dart 导航成功后才清空内存 pending；下一次启动不再导航。测试须断言 ack 前槽仍保留、ack 后为空且只导航一次。

### Requirement: 旧后台检查机制完全移除

#### Scenario: 依赖与 Manifest 无旧机制

- Test/check:
  - [X] `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/EmasPushPathTest.kt::Manifest与依赖无WorkManager本地通知FGS精确闹钟`
  - [X] 静态检查：在 `pandora_actions/lib`、`pandora_actions/android/app/src/main`、`pandora_actions/pubspec.yaml` 中扫描旧通知依赖/任务及本地 AAR 引入规则无命中；`pubspec.lock` 无旧依赖（不扫描包含旧名断言的测试源码）
  - [X] PowerShell AAR 检查：`android/app/libs` 不存在；`Get-ChildItem -Recurse -Filter *.aar pandora_actions/android` 结果为空
  - [X] 静态检查：`PandoraApplication.kt` release 分支使用 `LOG_ERROR` 且 `setDebug(false)`，不把调试日志等级带入 release；该检查独立于厂商通知展示场景
  - [ ] 在 `pandora_actions/android` 目录执行 `./gradlew :app:dependencies --configuration releaseRuntimeClasspath` 与 `./gradlew :app:assembleRelease`；实际通过，APK 的 arm64-v8a/armeabi-v7a/x86_64 三种 Flutter 目标 ABI 均含 `libels.so`、`libjnidispatch.so`，且无 `libs` AAR
- Assertion scope: `pubspec.yaml`/Gradle/Manifest/最终 APK 不含 `workmanager` Flutter 插件、`flutter_local_notifications`、`androidx.work`、周期任务、前台服务、精确闹钟、battery exemption、FCM；实施删除依赖后 `flutter pub get` 必须更新 `pubspec.lock` 且 lock 无旧依赖；EMAS 只通过 Maven 4.0.1 及传递依赖引入，ZIP 仅作输入/版本基线，不放入 `libs`、不使用 `(implementation|api|compileOnly)(files(...))`、不使用 `@aar`/`transitive=false`；`android/app/libs` 若存在必须为空且 Android 目录无 `.aar`；release 为 `LOG_ERROR` 且关闭 `setDebug`；NDK so 按 arm64-v8a/armeabi-v7a/x86_64 三种 Flutter 目标 ABI 保留。
- Coverage note: 用户于 2026-12-13 确认超出当前 Flutter APK 目标范围的架构无需补做，已有实现保留。现有 release APK 经 ZIP 内容核对，arm64-v8a/armeabi-v7a/x86_64 均含 libflutter.so、libels.so、libjnidispatch.so；本轮回调修复后的 release 重新构建仍待执行。

#### Scenario: 运行期无周期任务

- Test/check:
  - [ ] adb 设备检查：卸载旧包 `com.example.pandora_actions` 后安装新包 `com.pandora.actions`；确认旧包已不存在，登录后检查新包的 JobScheduler 记录无周期后台通知任务，通知记录使用 `work_updates`
- Assertion scope: 新包安装验收先卸载旧包，随旧包清除其 WorkManager/JobScheduler 任务与应用数据；新包无周期后台通知任务，系统通知由 EMAS/厂商通道展示。

#### Scenario: 旧包已登录设备切换到新包

- Test/check:
  - [ ] adb 设备检查：旧包 `com.example.pandora_actions` 已登录且周期轮询已注册时，执行 `adb uninstall com.example.pandora_actions`；确认 `adb shell pm list packages | rg com.example.pandora_actions` 无结果、`adb shell dumpsys jobscheduler | rg com.example.pandora_actions` 无旧任务、`adb shell dumpsys notification --noredact | rg com.example.pandora_actions` 无旧通知；再安装 `com.pandora.actions`，重新登录并确认服务端账号业务数据可见、仅 EMAS 绑定
- Assertion scope: 旧包必须卸载且包记录消失，旧周期任务停止、旧通知清除、旧本地假数据丢弃；新包独立安装后需重新登录，业务数据从服务端按账号读取，新包只运行 EMAS；不读取/迁移旧包状态。

#### Scenario: 代码审查无旧路径

- Test/check:
  - [X] 静态检查：`pandora_actions/lib/field/features/notifications/background/` 与 `pandora_actions/test/field/notifications/background/` 目录不存在；`rg --files pandora_actions | rg "test/field/notifications/background/|ic_stat_notification|keep\\.xml"` 无结果
  - [X] PowerShell 目录检查：`Test-Path 'pandora_actions/lib/field/features/notifications/background'`、`Test-Path 'pandora_actions/test/field/notifications/background'` 均为 False
  - [X] 静态检查：`rg -n "conditional|notModified" pandora_actions/lib/field/features/notifications pandora_actions/lib/field/splash/field_home_preload.dart` 无通知轮询条件分支；`field_home_preload.dart` 的 `_Notifications.page` 不向 `NotificationRepository.page` 传 `conditional`
  - [X] PowerShell 文件存在检查：`Test-Path 'pandora_actions/android/app/src/main/res/raw/keep.xml'`、`Test-Path 'pandora_actions/android/app/src/main/res/drawable/ic_stat_notification.xml'` 均为 False
- Assertion scope: 旧 poller/state/session/WorkManager/本地通知代码与旧测试全部删除（含两个 `background/` 目录，`Test-Path` 均为 False）；不存在旧任务取消、旧通知/旧状态读取；`ic_stat_notification.xml` 与 `res/raw/keep.xml` 文件不存在，keep 规则移除，无死代码或隐藏回退；`field_home_preload.dart` 不再转发通知条件读。
- Coverage note: `field_home_preload.dart` 的通知条件读移除目前只有静态检查，没有专门新增行为测试；既有 `field_home_preload_test.dart` 的预加载测试作为回归，不把该静态检查当作行为已验证。

### Requirement: 后台系统通知随登录自动启用且不改变通知页界面

#### Scenario: 登录后自动启用

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::登录成功自动注册绑定`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::恢复会话自动注册绑定`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::仅请求标准OS通知权限`
- Assertion scope: 登录/恢复自动触发；不渲染开关、状态说明、页内重试或设置卡片；只请求标准 OS 权限。

#### Scenario: 未登录不运行

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::未登录不注册绑定`
  - [ ] adb 设备检查：退出后无绑定账号，EMAS 控制台按旧账号发送通知不应到达本设备（解绑成功场景）
- Assertion scope: 无有效会话时不绑定、不发送；退出时解绑。

#### Scenario: 通知权限被拒绝

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限拒绝不注册绑定且不重复请求`
  - [ ] adb 设备检查：`adb shell pm revoke com.pandora.actions android.permission.POST_NOTIFICATIONS` 后登录，无绑定、无本应用新通知；不重复弹框
- Assertion scope: 拒绝或系统关闭时不注册/绑定、不建立基线（已无基线）、不阻塞业务；通知页不增加说明。

#### Scenario: 前台恢复检查权限

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::前台resume检查权限并自动注册绑定`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限撤销后解绑并清理`
  - [ ] adb 设备检查：`adb shell pm revoke com.pandora.actions android.permission.POST_NOTIFICATIONS` 与 `adb shell pm grant com.pandora.actions android.permission.POST_NOTIFICATIONS` 后回前台，核对绑定状态与本应用通知清理/恢复
- Assertion scope: resume 只检查不重复请求；撤销时解绑并清理通知，恢复时自动绑定。

### Requirement: 系统通知内容与账号生命周期安全

#### Scenario: 账号不一致丢弃跳转

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::账号不一致丢弃系统通知跳转`
  - [X] `pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时安全回通知列表`
- Assertion scope: 账号不符不导航、不显示旧内容；既有深链回退行为不变。

#### Scenario: 冷启动等待会话恢复与路由就绪

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::冷启动保留payload等待session恢复和router ready`
  - [ ] adb 设备检查：`adb shell input keyevent KEYCODE_HOME` 后 `adb shell am kill com.pandora.actions`，点击通知冷启动进入既有详情
- Assertion scope: 冷启动 payload 不在 session 为 null 时丢弃；恢复后 owner 一致才消费一次。

#### Scenario: 退出或换号

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::退出解绑并清理本应用通知`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::换号重新绑定新账号`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线退出记录pending unbind且不声称远端成功`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线解绑失败仍清理本地通知`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::退出清理Dart和原生pending`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线换号记录pending unbind且不绑定新账号`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线换号清理Dart和原生pending`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::在线解绑成功后清除pending unbind`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::resume先重试旧账号解绑再绑定当前账号`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::重复start复用实际在途绑定且stop等待真实bind结束`
  - [X] `pandora_actions/test/field/notifications/push/field_push_transition_test.dart::A解绑未完成时B登录并resume不提前绑定B`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::lateBindSuccessAfterSwitchReassertsLatestAccount`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::lateBindSuccessAfterStopReassertsUnbind`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::lateUnbindSuccessAfterNewLoginReassertsNewAccount`
  - [X] `pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::staleTimeoutCannotInvalidateNewerOperation`
  - [ ] adb 设备检查：退出/切号后 `adb shell dumpsys notification --noredact` 无本应用旧通知；旧账号测试推送不再到达（在线解绑成功场景）；断网退出后联网重开确认先重试旧账号解绑再绑定当前账号
- Assertion scope: 采用 A。在线退出/换号立即解绑并清理，成功后清除 pending unbind；离线/失败时本地记录 pending unbind、不声称远端已解绑，但**无论解绑成败都清 Dart `NotificationPushTaps` 内存 pending、cancelAll/清本地通知与 payload**；离线换号不得绑定新账号；旧绑定在下一次联网清理前仍可能收到现有事件标题/正文并按系统默认锁屏展示；resume/下一次启动先重试旧账号解绑，再绑定当前账号；不以本地通知/轮询补偿，不新增通用文案或服务端设备能力。登录、前台 resume、退出、换号必须共用同一串行队列：A 的 unbind 未完成时 B 的登录/resume 不得先 bind；重复 start 复用实际在途 Future，stop 等待真实 bind；原生旧 register/bind 回调在超时、退出或换号后失效，已发出的旧 bind 迟到成功必须按当前 desired 重放为 B 或未绑定。
- Coverage note: Flutter 定向 `emas_push_settings_test.dart` + `field_push_transition_test.dart` 2026-12-13 共 29/29 通过；四个推送定向文件最终 50/50 通过；Kotlin `PushBindingGuardTest` 9/9 通过。真实 EMAS SDK 上的 callback/timeout 交错未复现；设备 `dumpsys` 项仍未执行。

#### Scenario: 权限撤销与恢复

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限撤销后解绑并清理`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限撤销清理Dart和原生pending`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::系统设置恢复授权后自动绑定`
  - [ ] adb 设备检查：`adb shell pm revoke com.pandora.actions android.permission.POST_NOTIFICATIONS` 后回前台解绑/清理，`adb shell pm grant com.pandora.actions android.permission.POST_NOTIFICATIONS` 后回前台重新绑定
- Assertion scope: 撤销时立即尝试解绑并清理，无论解绑成败都先清 Dart 内存 pending 与本地通知/payload，离线失败记录 pending unbind 并在下一次联网 resume/启动重试；恢复时自动绑定；不重复弹框。

#### Scenario: 认证与网络失败

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::详情请求401刷新失败不显示旧payload`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::详情请求403或TLS失败保留登录且不显示旧正文`
- Assertion scope: 业务 401 沿用现有会话刷新/重试；refresh 明确 401 或 403 时按现有详情错误处理，不显示通知快照或旧 payload；TLS/网络失败保留登录与缓存，不当作登出、不忙等待；EMAS 注册/绑定失败不影响业务鉴权，也不伪造新通知。

#### Scenario: 点击后按当前权限读取详情

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问`
  - [X] `pandora_actions/test/field/notifications/notification_list_state_test.dart::切换账号后旧列表迟到响应不能恢复旧通知`
- Assertion scope: 点击只导航；详情读取按现有权限/关系拒绝，不返回通知快照或旧正文。

## frontend--field-notification

<!-- Coverage note（段级）：本段出现的 emas_push_settings_test.dart、notification_push_tap_test.dart 行均已创建；其余为既有测试。 -->

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_list_state_test.dart::请求、关闭请求与结果按服务端时间混排且不使用旧任务三列表格`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::通知页不新增推送状态卡片`
- Assertion scope: 列表数据只来自既有请求式列表；不消费推送正文、不插入额外条目；界面不因本能力变化。

#### Scenario: 空与失败不同

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_pages_test.dart::list reads never mark notifications read; error is not empty`
- Assertion scope: 空集合与失败态行为不变；推送不改变空态/失败态判断。

### Requirement: 会话与返回刷新保持通知上下文

#### Scenario: 处理后逐级返回

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_processing_test.dart::乙查看甲已处理的通知显示处理人时间结果且只记本人已读`
  - [X] `pandora_actions/test/field/notifications/notification_return_refresh_test.dart::任务处理返回重取PENDING列表摘要保留滚动并刷新首页未读`
- Assertion scope: 既有详情测试只断言处理人/时间/结果与本人已读。待新增全链路测试计划覆盖：从真实任务处理页返回、PENDING 筛选重新请求、列表/摘要更新、原滚动位置保留、首页未读数刷新。
- Coverage note: `notification_return_refresh_test.dart` 已创建；未运行前不把上述全链路行为写成已覆盖。现有 `notification_list_state_test`/`notification_bell_test` 不作为本场景的完整返回流程证据。

#### Scenario: 换账号与迟到请求

- Test/check:
  - [X] `pandora_actions/test/field/notifications/notification_list_state_test.dart::切换账号后旧列表迟到响应不能恢复旧通知`
  - [X] `pandora_actions/test/field/navigation/field_session_isolation_test.dart::A 退出后 B 登录重建生产 scope/页面/适配器缓存；普通校验不清草稿`
- Assertion scope: 通知列表的旧账号迟到响应不能恢复旧通知；通用会话 scope 也重建；系统推送不改变该边界。

## backend--notification

<!-- Coverage note（段级）：NotificationPushTest、NotificationPushContractTest、EmasPushConfigurationTest 已创建并通过；NotificationArchiveVisibilityMysqlTest 在隔离 MySQL 8.0.46 测试库实际通过。 -->

### Requirement: 新建通知事件在事务提交后尽力推送

#### Scenario: 提交后按账号推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverRequestNewEventPushes`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverResolveDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::allThirteenNewEventsPushToSavedRecipients`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2请求字段与EMAS合同一致`
- Assertion scope: after-commit 才调用；每个收件人一次；`PushTask.Target`、`Notification.Android.ChannelId`、`Notification.Android.VendorChannelActivity`、`Notification.Android.ExtParameters`、顶层 `IdempotentToken` 与合同一致；不出现 V1 平铺字段。参数化覆盖现有 10 个事件与同 PR 对接的 3 个事件，共 13 个枚举：`TASK_REVIEW_REQUESTED`、`TASK_REVIEW_APPROVED`、`TASK_REVIEW_REJECTED`、`TASK_CLOSE_REQUESTED`、`TASK_CLOSED`、`TASK_CLOSE_REJECTED`、`TASK_COMMENT_CREATED`、`JOURNAL_COMMENT_CREATED`、`TASK_ASSIGNED`、`TASK_HANDOVER_REQUESTED`、`CUSTOMER_LIAISON_REQUESTED`、`CUSTOMER_LIAISON_APPROVED`、`CUSTOMER_LIAISON_REJECTED`。逐事件按实际收件人断言；创始人免审查不产生三事件、不推送；回滚/重放/关系刷新不推送；即时通过使用 `TASK_REVIEW_APPROVED`，即时完成使用 `TASK_CLOSED`。
- Coverage note: `NotificationPushTest`、`NotificationPushContractTest` 均已创建；执行状态以 locator 勾选为准。

#### Scenario: 结案产生结果事件时按新事件推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveResultEventPushesToRecipients`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveHandoverWithoutNewEventDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::requestEventDoesNotRepushOnResolve`
- Assertion scope: `resolve` 通过 `publishTaskEvent` 创建结果事件时，只为结果事件实际收件人 after-commit 推送；`resolveHandover` 只更新原事件、不新建结果事件，因此不推送；原请求事件不因结案重复推送。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 事务回滚不推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::事务回滚不推送`
- Assertion scope: 回滚后 port 调用为 0，且无推送日志。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 重放或关系刷新不重复推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::幂等重放不推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::关系刷新不推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::同一事件重试复用同一token`
- Assertion scope: 已存在事件/关系刷新不登记推送；同一事件同一收件人的 token 稳定且为 36 位 UUID；本地只断言重试复用同一 token、字段正确。15 分钟服务端去重/并发重复是 EMAS 官方 API 外部合同，不在本地 contract test 中伪测；如需验证须单独对真实 EMAS 测试环境做集成检查。
- Coverage note: 本地 `NotificationPushContractTest` 不验证 EMAS 服务端 15 分钟去重窗口或并发行为；这些属于官方服务行为，只在真实 EMAS 测试环境单独手测时记录。`NotificationPushTest`、`NotificationPushContractTest` 均已创建。

#### Scenario: 推送失败不影响事务

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::推送失败不回滚业务`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::端口异常只记录不抛出`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::ECS元数据不可达时不回退静态AK`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2请求字段与EMAS合同一致`
- Assertion scope: port 异常或 ECS 元数据/角色不可用时业务已提交、事件/关系/读态不变；异常被隔离，不反向影响 Controller 响应；EMAS 响应与异常路径的 WARN 日志均记录 notificationId、recipientUserId、RequestId 和错误码；不进入循环重试，不回退静态 AccessKey。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 服务端凭据使用 ECS RAM 角色

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2客户端使用ECSRamRoleCredentialProvider`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::配置绑定不含AccessKey字段`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::ECS元数据不可达时不回退静态AK`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::enabledFalseAssemblesNoopAndDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::prodDisabledAssemblesNoop`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::enabledTrueStaticConfigMissingFailsStartup`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::enabledTrueRoleUnavailableDoesNotFailStartupAndPushBestEffort`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::prodUsesSameEmasPushEnabledPlaceholder`
- Assertion scope: `EcsRamRoleCredentialProvider` 经 `credentials.Client(provider)` 注入 `Config.setCredential`；运行日志不含长期 AK；角色权限为 `mpush:PushV2`；元数据/角色不可用时运行时推送失败并 best-effort 记录，不阻止启动、不回退静态凭证。`EMAS_PUSH_ENABLED=false` 时（含 `spring.profiles.active=prod`）装配 Noop、不推送、不获取凭证；`true` 时仅缺少 AppKey/role/endpoint 等确定性静态配置必须启动失败；application.yml 与 prod 使用同一占位符，prod 不固定 true。
- Coverage note: `NotificationPushContractTest`、`NotificationPushTest`、`EmasPushConfigurationTest` 均已创建。

#### Scenario: 已展示通知不可撤回

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::删除失权后点击按当前权限拒绝`
- Assertion scope: 客户端不尝试撤回/修改系统通知；点击后详情按当前权限拒绝。

#### Scenario: 公开契约不变

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationOpenApiContractTest.java::notificationPageDeclaresNoPushFields`
  - [X] 静态检查：`git diff -- pandora_server/openapi.json pandora_actions/openapi/openapi.json` 无本轮业务字段变化
- Assertion scope: Controller/DTO/OpenAPI/DB 迁移无新增；deviceId 不进入业务后端。
- Coverage note: `notificationPageDeclaresNoPushFields` 已创建；不能把既有 `notificationPageDeclaresConditionalRead` 当作本断言。

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::三名收件人各一条推送且事件只有一份`
- Assertion scope: 事件与关系仍只有一份；每个收件人一条推送，不复制事件/关系。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 处理人信息留存

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata`
- Assertion scope: 处理人/时间/结果行为不变；推送不覆盖共享处理事实。

### Requirement: 通知采用请求式权限与收件关系模型

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::detailRejectsIneligibleRecipientInsteadOfMasking`
- Assertion scope: 列表/详情/标读仍按本人有效关系拒绝；推送到达不是读取依据。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation`
- Assertion scope: 历史关系不放行，旧正文不返回；推送不改变该判断。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::pageExcludesEligibilityLostHistoryWithoutMasking`
- Assertion scope: 事件细筛仍生效；推送目标按事件候选计算，不扩大收件人。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationArchiveVisibilityMysqlTest.java::archivedUnreadRelationExcludedFromInbox`
- Assertion scope: 归档不触发新事件/推送；既有通知按当前权限排除。
- Coverage note: `NotificationArchiveVisibilityMysqlTest` 在隔离 MySQL 8.0.46 测试库实际通过；结果见 `pandora_server/target/surefire-reports/com.pandora.server.tests.NotificationTest.NotificationArchiveVisibilityMysqlTest.txt`。

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationHierarchyCandidateTest.java::departmentHeadAndFounderDoNotReceiveEmployeeRequest`
- Assertion scope: 当前唯一审核人建立关系；部门老总/创始人仅可见不建立请求关系，推送不扩大候选。
- Coverage note: `NotificationHierarchyCandidateTest` 已创建；不得用相邻的通用候选测试冒充层级/创始人锚点覆盖。

#### Scenario: 结果接收者去重

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
- Assertion scope: 既有关系测试断言负责人兼关联人去重及失权关联人过滤；待新增 push 测试断言每名实际收件人一次。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 没有合法处理人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NoEligibleProcessorNotificationMysqlTest.java::creationWithoutReviewerRejectsWithoutTaskOrNotificationWrites`
- Assertion scope: 没有合法处理人时创建明确失败、不写入任务/通知；本条不新增推送测试。
- Coverage note: 该 locator 不验证“负责人/创始人兜底成功”的细节；本 change 未改该关系规则，不把它当作推送测试。

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationHierarchyCandidateTest.java::founderDoesNotReceiveAdminTaskRequest`
- Assertion scope: 创始人可见不自动建立管理员任务的请求关系；推送不扩大该集合。
- Coverage note: 与部门老总场景同属层级候选测试，已创建。

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::关系刷新不推送`
- Assertion scope: 既有业务路径测试断言离职后负责人顺延、同一请求转交当前审核人且轮次不变；待新增 push 测试断言关系刷新不发送系统提示。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::historicalCreatorWithoutCurrentRelationIsNotResultRecipient`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
- Assertion scope: 既有关系测试断言历史创建人无当前关系时不成为结果收件人；待新增 push 测试断言推送目标等于实际收件人。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::selfReviewPublishesApprovalWithoutReviewRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
- Assertion scope: 两条既有测试分别断言自审不生成请求、结果收件人含负责人和有效关联人；待新增 push 测试断言结果事件按实际收件人推送。
- Coverage note: `NotificationPushTest` 已创建。

### Requirement: 交接请求按当前任务权限和审核资格读取

#### Scenario: 交接请求仅给当前审核人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::交接请求仅给当前审核人`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverRequestNewEventPushes`
- Assertion scope: 关系测试只给当前唯一审核人建立关系；待新增 push 测试单独断言新建交接请求事件按新事件合同推送一次、不广播。
- Coverage note: `NotificationPushTest` 已创建；关系建立与推送证据分开。

#### Scenario: 审核人变化沿用原交接请求

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求`
- Assertion scope: 同一交接请求随审核人切换关系；关系刷新不发送系统提示。

#### Scenario: 驳回后集合与计数一致收束

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::驳回后集合与计数一致收束`
- Assertion scope: 驳回/失效退出列表、total、未读与待处理；只更新原事件，不发送结果推送。

#### Scenario: 不混用其他轮次

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::不混用其他轮次`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverResolveDoesNotPush`
- Assertion scope: 关系测试断言交接审核不套用任务内容审核/验收；待新增 push 测试断言解析交接只更新原事件、不推送，新建交接请求事件才推送。
- Coverage note: `NotificationPushTest` 已创建。

#### Scenario: 归档不做交接自动工作

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::归档不做交接自动工作`
- Assertion scope: 归档不新增事件/关系/推送；既有交接通知按当前权限排除。
- Coverage note: 该 MySQL 测试不单独断言 EMAS 推送；归档不推送由“关系刷新不推送”合同保证，未新增专门 push 测试。
