# frontend--field-background-notifications Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 后台系统通知随登录自动启用且不改变通知页界面

#### Scenario: 登录后自动启用

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::登录成功自动启动后台协调
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::恢复会话自动启动后台协调
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::仅请求标准OS通知权限
  - [ ] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::登录成功自动注册绑定`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::恢复会话自动注册绑定`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::仅请求标准OS通知权限`
- Assertion scope: 登录/恢复自动触发；不渲染开关、状态说明、页内重试或设置卡片；只请求标准 OS 权限。

#### Scenario: 覆盖更新或重启后恢复推送连接

- Test/check:
  - [X] pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::newProcessStartsWithNoInProcessRegistration
  - [X] pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::sameProcessAfterRegisterSuccessRepeatsBindWithoutRegister
  - [X] pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::registerFailureLeavesProcessUnregisteredForResumeRetry
  - [ ] Android 设备覆盖安装修复版 APK，保留应用数据并恢复登录，退到后台后接收新建任务通知
- Assertion scope: 新进程的注册状态独立于持久化 deviceId；同进程成功后复用注册状态；失败保留后续恢复时的注册机会。

#### Scenario: 注册迟到成功保持进程事实

- Test/check:
  - [X] pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::staleRegisterSuccessKeepsProcessRegisteredButCannotBindOldIntent
  - [X] pandora_actions/android/app/src/test/kotlin/com/pandora/actions/push/PushBindingGuardTest.kt::logoutKeepsProcessRegistrationButNextLoginOnlyBinds
- Assertion scope: SDK 注册成功记录为进程事实，超时和换号后的旧绑定仍失效；后续绑定使用当前账号。

#### Scenario: 未登录不运行

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::未登录不启动后台协调
  - [X] adb 设备检查：退出登录后执行 `adb shell dumpsys jobscheduler`，确认 `com.example.pandora_actions` 没有活动周期任务；再执行 `adb shell am start -n com.example.pandora_actions/.MainActivity` 停在登录页，确认仍无任务
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::未登录不注册绑定`
  - [ ] adb 设备检查：退出后无绑定账号，EMAS 控制台按旧账号发送通知不应到达本设备（解绑成功场景）
- Assertion scope: 无有效会话时不绑定、不发送；退出时解绑。

#### Scenario: 通知权限被拒绝

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限拒绝不阻塞业务且不重复请求
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::通知渠道work_updates小图标初始化
  - [X] adb 设备检查：`adb shell pm revoke com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 后登录，`adb shell dumpsys jobscheduler` 应无活动任务，`adb shell dumpsys notification` 应无本应用新通知；恢复权限用 `adb shell pm grant com.example.pandora_actions android.permission.POST_NOTIFICATIONS`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限拒绝不注册绑定且不重复请求`
  - [ ] adb 设备检查：`adb shell pm revoke com.pandora.actions android.permission.POST_NOTIFICATIONS` 后登录，无绑定、无本应用新通知；不重复弹框
- Assertion scope: 拒绝或系统关闭时不注册/绑定、不建立基线（已无基线）、不阻塞业务；通知页不增加说明。

#### Scenario: 前台恢复检查权限

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::前台resume检查权限并自动启用
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::系统设置恢复授权后自动启用
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限撤销后停止并清理
  - [X] adb 设备检查：应用在前台/后台时执行 `adb shell pm revoke com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 与 `adb shell pm grant com.example.pandora_actions android.permission.POST_NOTIFICATIONS`，每次回到前台后用 `adb shell dumpsys jobscheduler` 和 `adb shell dumpsys notification` 核对任务/通知已被清理或恢复
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::前台resume检查权限并自动注册绑定`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限撤销后解绑并清理`
  - [ ] adb 设备检查：`adb shell pm revoke com.pandora.actions android.permission.POST_NOTIFICATIONS` 与 `adb shell pm grant com.pandora.actions android.permission.POST_NOTIFICATIONS` 后回前台，核对绑定状态与本应用通知清理/恢复
- Assertion scope: resume 只检查不重复请求；撤销时解绑并清理通知，恢复时自动绑定。

### Requirement: 系统通知内容与账号生命周期安全

#### Scenario: 账号不一致丢弃跳转

- Test/check:
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时统一回首页
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::账号不一致丢弃系统通知跳转
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::账号不一致丢弃系统通知跳转`
  - [X] `pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时统一回首页`
- Assertion scope: 账号不符不导航、不显示旧内容；深链无返回栈时按统一规则先回 APP 首页，不回到开屏或旧账号页面。

#### Scenario: 冷启动等待会话恢复与路由就绪

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::冷启动保留payload等待session恢复和router ready后消费
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::冷启动session恢复前不丢弃launch payload
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::热启动onDidReceiveNotificationResponse进入既有路由
  - [X] adb 设备检查：通知存在时先 `adb shell input keyevent KEYCODE_HOME`，再 `adb shell am kill com.example.pandora_actions`，然后用 `adb shell cmd statusbar expand-notifications` 点击通知；热启动路径不 kill 进程重复同一步，核对进入既有 `/notifications/:id` 且账号校验生效
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::冷启动保留payload等待session恢复和router ready`
  - [ ] adb 设备检查：`adb shell input keyevent KEYCODE_HOME` 后 `adb shell am kill com.pandora.actions`，点击通知冷启动进入既有详情
- Assertion scope: 冷启动 payload 不在 session 为 null 时丢弃；恢复后 owner 一致才消费一次。

#### Scenario: 退出或换号

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::退出换号停止并取消全部通知
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::退出切号取消WorkManager唯一任务
  - [X] adb 设备检查：退出或切换账号后执行 `adb shell dumpsys jobscheduler` 与 `adb shell dumpsys notification`，确认无本应用活动任务、无本能力系统通知；切换前已发出的旧响应不得在切换后发布
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::退出解绑并清理本应用通知`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::换号重新绑定新账号`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线退出记录pending unbind且不声称远端成功`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线解绑失败仍清理本地通知`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::退出清理Dart和原生pending`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线换号记录pending unbind且不绑定新账号`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::离线换号清理Dart和原生pending`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::在线解绑成功后清除pending unbind`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::resume先重试旧账号解绑再绑定当前账号`
  - [ ] adb 设备检查：退出/切号后 `adb shell dumpsys notification --noredact` 无本应用旧通知；旧账号测试推送不再到达（在线解绑成功场景）；断网退出后联网重开确认先重试旧账号解绑再绑定当前账号
- Assertion scope: 采用 A。在线退出/换号立即解绑并清理，成功后清除 pending unbind；离线/失败时本地记录 pending unbind、不声称远端已解绑，但**无论解绑成败都清 Dart `NotificationPushTaps` 内存 pending、cancelAll/清本地通知与 payload**；离线换号不得绑定新账号；旧绑定在下一次联网清理前仍可能收到现有事件标题/正文并按系统默认锁屏展示；resume/下一次启动先重试旧账号解绑，再绑定当前账号；不以本地通知/轮询补偿，不新增通用文案或服务端设备能力。

#### Scenario: 权限撤销与恢复

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限撤销后停止并清理
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::系统设置恢复授权后自动启用
  - [X] adb 设备检查：`adb shell pm revoke com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 后回前台，确认任务与通知被清理；`adb shell pm grant com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 后回前台，确认自动恢复基线/唯一任务且不重复弹框
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限撤销后解绑并清理`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::权限撤销清理Dart和原生pending`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::系统设置恢复授权后自动绑定`
  - [ ] adb 设备检查：`adb shell pm revoke com.pandora.actions android.permission.POST_NOTIFICATIONS` 后回前台解绑/清理，`adb shell pm grant com.pandora.actions android.permission.POST_NOTIFICATIONS` 后回前台重新绑定
- Assertion scope: 撤销时立即尝试解绑并清理，无论解绑成败都先清 Dart 内存 pending 与本地通知/payload，离线失败记录 pending unbind 并在下一次联网 resume/启动重试；恢复时自动绑定；不重复弹框。

#### Scenario: 认证与网络失败

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::显式apiBaseUrl注入不依赖RuntimeHandle
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::后台只读field不写回
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::真实401刷新后新仓储重试
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::refresh401停止本能力
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::refresh401取消任务通知并保留前台会话
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::业务403清理通知能力但不登出
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::TLS失败不登出
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::发布前owner或generation不匹配停止
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::网络失败结束本轮不忙等待
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::网络失败下次resume重试
  - [X] pandora_actions/test/api_field/backend_api_field_api_test.dart::forBackground复用同一BackendApi适配器
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::accountIsolationAndAuthorizationPrecedeConditionalMatch
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::详情请求401刷新失败不显示旧payload`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::详情请求403或TLS失败保留登录且不显示旧正文`
- Assertion scope: 业务 401 沿用现有会话刷新/重试；refresh 明确 401 或 403 时按现有详情错误处理，不显示通知快照或旧 payload；TLS/网络失败保留登录与缓存，不当作登出、不忙等待；EMAS 注册/绑定失败不影响业务鉴权，也不伪造新通知。

#### Scenario: 点击后按当前权限读取详情

- Test/check:
  - [ ] `pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问`
  - [X] `pandora_actions/test/field/notifications/notification_list_state_test.dart::切换账号后旧列表迟到响应不能恢复旧通知`
- Assertion scope: 点击只导航；详情读取按现有权限/关系拒绝，不返回通知快照或旧正文。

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
  - [ ] 源码静态检查：`PandoraApplication.kt` 中 `PushServiceFactory.init` 早于 `setLogLevel`/`setDebug` 和六个厂商 register；release 分支使用 `LOG_ERROR` 且 `setDebug(false)`
- Assertion scope: 原生已保存 deviceId/绑定账号时，进程启动重新执行 `PushServiceFactory.init` 与厂商初始化；`PandoraApplication.onCreate` 的 `PushServiceFactory.init` 必须早于六个厂商 register；日志等级调用必须在 init 之后、厂商注册之前；release 使用 `LOG_ERROR` 且 `setDebug(false)`；同账号 `bindAccount` 幂等，不重复注册新设备、不产生第二套绑定。
- Coverage note: 。；上述 instrumentation 与源码静态检查为计划新增，不是既有测试。

#### Scenario: 绑定失败不阻塞业务

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::绑定失败不阻塞登录且下次resume重试`
  - [X] `pandora_actions/test/field/notifications/push/emas_push_settings_test.dart::绑定失败不循环重试`
- Assertion scope: 注册/绑定抛错或返回失败码时登录状态与业务请求不受影响；本轮结束，下一次 resume 再试一次；不忙等待、不重复弹框。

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
- Coverage note: 这些 `NotificationPushTest`/`NotificationPushContractTest` 该场景的详情由 backend 同名场景的测试覆盖，不把计划 locator 当既有测试。

#### Scenario: 结案产生结果事件时按新事件推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveResultEventPushesToRecipients`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveHandoverWithoutNewEventDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::requestEventDoesNotRepushOnResolve`
- Assertion scope: `resolve` 通过 `publishTaskEvent` 创建结果事件时，只为结果事件实际收件人 after-commit 推送；`resolveHandover` 只更新原事件、不新建结果事件，因此不推送；原请求事件不因结案重复推送。
#### Scenario: 事务回滚不推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::事务回滚不推送`
- Assertion scope: 通知保存后业务回滚时 after-commit 不执行，fake port 调用次数为 0。
#### Scenario: 重放或关系刷新不重复推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::幂等重放不推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::关系刷新不推送`
- Assertion scope: `publishTaskEvent`/`informational` 返回已存在事件时不登记推送；关系刷新只补关系，不产生推送。
#### Scenario: 推送失败不影响应用内通知

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::推送失败不回滚业务`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::端口异常只记录不抛出`
- Assertion scope: port 抛异常时业务事务已提交、事件/关系/读态不变；异常被隔离，不反向影响 Controller 响应；不进入循环重试。
#### Scenario: 删除或失权后点击

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::点击后按当前权限进入既有详情`
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::删除失权后点击按当前权限拒绝`
  - [ ] `pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问`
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
  - [ ] 静态检查：`rg -n "workmanager|flutter_local_notifications|androidx\\.work|pandora\\.notifications\\.periodic|ForegroundServiceConfig|(implementation|api|compileOnly)\\(files|transitive\\s*=\\s*false|@aar" pandora_actions/lib pandora_actions/test pandora_actions/android pandora_actions/pubspec.yaml` 无命中；`flutter pub get` 更新 lock 后 `rg -n "workmanager|flutter_local_notifications|androidx\\.work" pandora_actions/pubspec.lock` 无命中
  - [ ] PowerShell AAR 检查：若 `pandora_actions/android/app/libs` 存在则其文件数必须为 0；`Get-ChildItem -Recurse -Filter *.aar pandora_actions/android` 结果必须为空；不只依赖 `rg --files`
  - [ ] 静态检查：`PandoraApplication.kt` release 分支使用 `LOG_ERROR` 且 `setDebug(false)`，不把调试日志等级带入 release；该检查独立于厂商通知展示场景
  - [ ] 在 `pandora_actions/android` 目录执行 `./gradlew :app:dependencies --configuration releaseRuntimeClasspath` 与 `./gradlew :app:assembleRelease`；实际通过，APK 含 `libels.so`、`libjnidispatch.so` 与 arm64-v8a/armeabi-v7a/x86/x86_64，且无 `libs` AAR
- Assertion scope: `pubspec.yaml`/Gradle/Manifest/最终 APK 不含 `workmanager` Flutter 插件、`flutter_local_notifications`、`androidx.work`、周期任务、前台服务、精确闹钟、battery exemption、FCM；实施删除依赖后 `flutter pub get` 必须更新 `pubspec.lock` 且 lock 无旧依赖；EMAS 只通过 Maven 4.0.1 及传递依赖引入，ZIP 仅作输入/版本基线，不放入 `libs`、不使用 `(implementation|api|compileOnly)(files(...))`、不使用 `@aar`/`transitive=false`；`android/app/libs` 若存在必须为空且 Android 目录无 `.aar`；release 为 `LOG_ERROR` 且关闭 `setDebug`；NDK 两 so 与四 ABI 保留。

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
  - [ ] 静态检查：`pandora_actions/lib/field/features/notifications/background/` 与 `pandora_actions/test/field/notifications/background/` 目录不存在；`rg --files pandora_actions | rg "test/field/notifications/background/|ic_stat_notification|keep\\.xml"` 无结果
  - [ ] PowerShell 目录检查：`Test-Path 'pandora_actions/lib/field/features/notifications/background'`、`Test-Path 'pandora_actions/test/field/notifications/background'` 均为 False；空目录也不能放过
  - [ ] 静态检查：`rg -n "conditional|notModified" pandora_actions/lib/field/features/notifications pandora_actions/lib/field/splash/field_home_preload.dart` 无通知轮询条件分支；`field_home_preload.dart` 的 `_Notifications.page` 不向 `NotificationRepository.page` 传 `conditional`
  - [ ] PowerShell 文件存在检查：`Test-Path 'pandora_actions/android/app/src/main/res/raw/keep.xml'`、`Test-Path 'pandora_actions/android/app/src/main/res/drawable/ic_stat_notification.xml'` 均为 False；不得用内容 `rg` 代替
- Assertion scope: 旧 poller/state/session/WorkManager/本地通知代码与旧测试全部删除（含两个 `background/` 目录，`Test-Path` 均为 False）；不存在旧任务取消、旧通知/旧状态读取；`ic_stat_notification.xml` 与 `res/raw/keep.xml` 文件不存在，keep 规则移除，无死代码或隐藏回退；`field_home_preload.dart` 不再转发通知条件读。
- Coverage note: `field_home_preload.dart` 的通知条件读移除目前只有静态检查，没有专门新增行为测试；既有 `field_home_preload_test.dart` 的预加载测试作为回归，不把该静态检查当作行为已验证。
