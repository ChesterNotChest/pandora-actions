# frontend--field-background-notifications Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 后台系统通知随登录自动启用且不改变通知页界面

#### Scenario: 登录后自动启用

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::登录成功自动启动后台协调
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::恢复会话自动启动后台协调
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::仅请求标准OS通知权限
- Assertion scope: 登录成功或恢复会话自动触发后台协调；不渲染开关、状态说明、页内重试或设置卡片，通知页保持原界面；只请求标准 OS 通知权限，不新增应用内权限页。
- Coverage note: 不新增通知页 UI 用例；界面不变由移除临时卡片后的现有通知页测试回归，不把“没有显示”写成已完成测试。

#### Scenario: 未登录不运行

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::未登录不启动后台协调
  - [X] adb 设备检查：退出登录后执行 `adb shell dumpsys jobscheduler`，确认 `com.example.pandora_actions` 没有活动周期任务；再执行 `adb shell am start -n com.example.pandora_actions/.MainActivity` 停在登录页，确认仍无任务
- Assertion scope: 无有效会话（含退出后）时不注册任务、不轮询、不发送系统通知。

#### Scenario: 通知权限被拒绝

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限拒绝不阻塞业务且不重复请求
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::通知渠道work_updates小图标初始化
  - [X] adb 设备检查：`adb shell pm revoke com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 后登录，`adb shell dumpsys jobscheduler` 应无活动任务，`adb shell dumpsys notification` 应无本应用新通知；恢复权限用 `adb shell pm grant com.example.pandora_actions android.permission.POST_NOTIFICATIONS`
- Assertion scope: `POST_NOTIFICATIONS` 拒绝或系统关闭通知时不阻塞登录后业务、不反复弹框、不建立基线、不注册后台任务，也不增加通知页状态说明；渠道 `work_updates` 和小图标 `ic_stat_notification` 仍按插件初始化，不以任务已调度代替通知可达。
- Coverage note: 此系统级行为由宿主 adb 检查；进程内 instrumentation 不执行会终止自身的操作。

#### Scenario: 前台恢复检查权限

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::前台resume检查权限并自动启用
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::系统设置恢复授权后自动启用
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限撤销后停止并清理
  - [X] adb 设备检查：应用在前台/后台时执行 `adb shell pm revoke com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 与 `adb shell pm grant com.example.pandora_actions android.permission.POST_NOTIFICATIONS`，每次回到前台后用 `adb shell dumpsys jobscheduler` 和 `adb shell dumpsys notification` 核对任务/通知已被清理或恢复
- Assertion scope: resume 只检查权限，不重复请求或弹框；系统设置恢复授权后自动建立/恢复并注册唯一任务，撤销后停止、取消通知并清理本能力状态。

### Requirement: 登录后首次以现有通知为基线且不补投历史

#### Scenario: 首次自动建立基线

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::登录后首次基线只建已见集合
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::首次基线成功后才注册唯一任务
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::基线后新有效未读才提醒
- Assertion scope: 登录后且尚无基线时，普通完整 GET 当前集合只记录已见 ID，包括当前未读；不发布任何系统通知；完整成功且 `total` 一致后才注册周期任务，基线完成后新出现的有效未读才提醒。

#### Scenario: 已有基线跨重启复用

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::已有基线跨重启复用
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::重启后从已保存基线继续不重来
- Assertion scope: 同账号进程重启或恢复会话时复用已保存的已见/已发布/游标状态，不重新 GET 基线、不重复提醒；唯一任务以 `update` 保持注册，不重复创建。
- Coverage note: 进程外重启与 Force-stop 的 adb 检查见“周期任务与网络约束”“Force-stop 尊重系统”。

#### Scenario: 基线失败等待前台恢复

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::基线网络失败下次resume重试
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::基线失败不注册且不忙等
- Assertion scope: 首次完整 GET 网络/TLS/服务失败或分页不完整时不持久化半成品基线、不注册任务、不阻塞业务，不进入忙等待或立即循环重试；下一次前台 resume 再试。

#### Scenario: 历史不补投

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::历史未读已读删除失权均不补投
- Assertion scope: 建立基线时历史未读、已读、个人删除、失权通知均不产生系统提醒，不创建新事件或补投记录；只有基线完成后新出现的有效未读进入提醒。

### Requirement: 系统通知只反映服务端当前有效通知

#### Scenario: 新通知提醒一次

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::新通知只提醒一次
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::多页新通知合并去重
- Assertion scope: 首次见到的有效未读通知各发布一次系统通知并记录已见；翻页读取多个新 id 时按 id 去重，不重复发布已见条目，不因分页顺序重复。

#### Scenario: 未变化不提醒

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::304不重复提醒
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::读态变化不当作新通知
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::sameRepresentationReturns304WithoutBodyAndRevalidates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::readStateChangeReturns200WithUpdatedRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::processedStateChangeReturns200WithUpdatedRepresentation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationOpenApiContractTest.java::notificationPageDeclaresConditionalRead
- Assertion scope: 304 或已见 ID 集合未变时不发布系统通知，不改写已见集合或应用内读态；仅 `readAt` 变化但通知集合未变时不产生新系统通知。
- Coverage note: 后端定位覆盖实际通知分页的 ETag、无正文 304、状态变化后的新表示及 OpenAPI 声明；系统提醒去重由本场景的 Dart 定位覆盖。

#### Scenario: 删除或失权收束

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::完整核对确认删除失权才取消
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationConditionalHttpMysqlTest.java::visibilityChangeReturns200WithNewRepresentation
- Assertion scope: 只有一次完整分页核对确认已提醒通知被本人删除、目标失权或退出当前有效集合时，才取消对应系统通知；不保留可点击旧入口，不重新发布，不影响其他收件人。
- Coverage note: 后端定位覆盖失权后条件读取返回新的可见集合；对应系统通知的取消由 Dart 定位覆盖。

#### Scenario: 不读取详情、不补历史

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::只读列表摘要不请求详情
- Assertion scope: 只使用通知列表摘要生成系统通知，不请求详情；不为基线前历史创建新事件、收件关系或补发记录。

### Requirement: 已发布通知只在完整分页核对后收敛

#### Scenario: 完整分页核对

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::完整分页核对新未读并复核已发布
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::跨页移动不重复不丢失
  - [X] pandora_actions/test/api_field/notification_api_repository_test.dart::条件分页保留total与notModified
  - [X] pandora_actions/test/api_field/notification_api_repository_test.dart::total缺失或非法抛malformedResponse
- Assertion scope: 全部页成功、`total` 稳定、唯一 ID 数与 `total` 一致时：新出现且未读的有效 ID 各提醒一次；已发布 ID 仍在集合中保留；只有完整集合确实缺失的已发布 ID 取消；跨页移动但仍在集合中的 ID 不重复、不丢失。接口测试断言 `NotificationPageData` 读取真实 `total`/`notModified`，`conditional:true` 走 C 缓存端口而非另建 HTTP；真实 API 的 `total` 缺失/非法抛 `malformedResponse`，不静默为 null。

#### Scenario: 单页缺失不当作删除

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::单页缺失不取消已发布通知
- Assertion scope: 某一页未出现已发布 ID，但页数/唯一 ID 数与 `total` 不一致或仍有页未成功读取时，不取消该通知、不当作删除/失权；保留待下一次完整核对。

#### Scenario: 部分请求失败或 total 变化

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::部分失败或total变化不增不删
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::失败保留pending与已发布状态
- Assertion scope: 任意分页失败、`total` 变化或分页未完成时，本轮不新增、不取消系统通知，已见集合与已发布状态保持不变；部分失败保留待续跑进度，`total` 变化丢弃进度，等待下一次前台 resume 或标准调度重新完整核对，均不得把未完成页当作删除，也不得立即循环重试。

#### Scenario: 高总量跨轮推进

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::高总量跨轮续跑不重复
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::预算耗尽scanCursor继续不重放
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::verify阶段从verifyCursor继续
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::跨轮保存摘要读态
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::账号命名空间状态隔离
- Assertion scope: 单轮预算耗尽时分别保存 scan/verify 游标、必要摘要/读态（含 `readAt`）与页位置，后续轮次从对应阶段继续；每轮至少推进一个请求，不重放全部旧页、不设固定总页数上限、不从零基线重来、不重复提醒；只有完整集合完成后才收敛，最终新未读仍能提醒；状态按账号命名空间隔离，换号不读取旧账号的已见/已发布状态。

#### Scenario: 跨轮恢复摘要复核

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::恢复同页304复用摘要
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::恢复同页200同表示继续
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::恢复同页200变化重启
- Assertion scope: 从 pending 恢复时按原 page/filter/category 发起条件 GET；304 只在当前缓存有效时复用已保存摘要/读态；200 将完整表示与 pending 页逐字段/规范摘要比较，相同则采用新鲜页继续，真正变化才丢弃 pending 并重算/重启扫描，不直接发布旧摘要；不新增 HTTP 接口。

#### Scenario: 进程重启无缓存200同表示继续

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::进程重启无缓存200同表示继续
- Assertion scope: 进程重启或 C 缓存被 LRU 淘汰后，pending 页无缓存，服务端返回 200 且完整表示与 pending 页逐字段相同；采用该新鲜页继续高总量扫描，不从零基线、不把 200 本身判为变化、不重复提醒；后续页完成后才收敛。

#### Scenario: 已读变化

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::已读变化不新增也不单独取消
- Assertion scope: 已发布通知 `readAt` 变为已读但仍在完整有效集合中时，不产生新系统通知，也不仅因已读而取消；删除/失权仍按完整核对规则处理。

### Requirement: 后台检查使用标准 WorkManager 周期任务

#### Scenario: 周期任务与网络约束

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::登录后自动注册唯一15分钟CONNECTED任务
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::Android-only初始化WorkManager
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::callbackDispatcher初始化与取消
  - [X] pandora_actions/android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::registerPeriodicTask15分钟CONNECTED唯一名
  - [X] pandora_actions/android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::inputData包含apiBaseUrl且不依赖RuntimeHandle
  - [X] adb 设备检查：登录并建立基线后执行 `adb shell dumpsys jobscheduler`，确认 `com.example.pandora_actions` 只有一个活动周期任务且带网络约束；重启应用并恢复会话后再次执行，确认没有重复任务
- Assertion scope: 登录成功或恢复会话且基线可用后，只存在一个 `pandora.notifications.periodic` 周期任务，频率 15 分钟、`NetworkType.connected`、`ExistingPeriodicWorkPolicy.update`，inputData 带现有 `apiBaseUrl` 字符串；`callbackDispatcher` 是顶层 entrypoint 并能初始化；`main_field` 仅 Android 初始化；退出时 `cancelByUniqueName`；不使用 `ForegroundServiceConfig`/常驻通知。

#### Scenario: 省电延迟不保证实时

- Test/check:
  - [X] adb 设备检查：`adb shell dumpsys deviceidle force-idle` 后观察任务延后，`adb shell dumpsys deviceidle unforce` 后再执行 `adb shell dumpsys jobscheduler` 确认标准调度继续
- Assertion scope: 不新增状态显示，不承诺实时、不伪造成功或立即补跑；Doze/省电/厂商延迟时任务延后，恢复后按标准调度继续。
- Coverage note: 此系统级行为由宿主 adb 检查；进程内 instrumentation 不执行会终止自身的操作。

#### Scenario: 不使用 FGS、精确闹钟或推流

- Test/check:
  - [X] pandora_actions/android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::Manifest与配置无FGS常驻精确闹钟batteryFCM
- Assertion scope: Manifest/插件配置没有前台服务、常驻通知、精确闹钟权限、忽略电池优化请求、FCM/新推流；只有 WorkManager 周期任务和本地通知。

#### Scenario: Force-stop 尊重系统

- Test/check:
  - [X] adb 设备检查：`adb shell am force-stop com.example.pandora_actions` 后执行 `adb shell dumpsys jobscheduler` 确认没有活动任务；再执行 `adb shell am start -n com.example.pandora_actions/.MainActivity` 并恢复会话，确认已有基线复用且标准调度恢复，不出现自建 BOOT receiver/服务
- Assertion scope: Force-stop 后不自建 BOOT receiver/服务/自动恢复；重新打开应用并恢复会话后由 WorkManager 标准调度恢复并复用已有基线，不伪造实时检查。
- Coverage note: 此系统级行为由宿主 adb 检查；进程内 instrumentation 不执行会终止自身的操作。

### Requirement: 系统通知内容与账号生命周期安全

#### Scenario: 账号不一致丢弃跳转

- Test/check:
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时安全回通知列表
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::账号不一致丢弃系统通知跳转
- Assertion scope: 现有深链用例已断言 `/notifications/:id` 详情路由和返回列表；拟建账号用例断言系统通知携带发布账号，点击前校验当前账号一致，账号不符时丢弃且不显示旧账号标题/正文，不新建平行通知页。
- Coverage note: 现有深链只覆盖路由回退，不覆盖系统通知账号绑定与点击校验。

#### Scenario: 冷启动等待会话恢复与路由就绪

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::冷启动保留payload等待session恢复和router ready后消费
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::冷启动session恢复前不丢弃launch payload
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::热启动onDidReceiveNotificationResponse进入既有路由
  - [X] adb 设备检查：通知存在时先 `adb shell input keyevent KEYCODE_HOME`，再 `adb shell am kill com.example.pandora_actions`，然后用 `adb shell cmd statusbar expand-notifications` 点击通知；热启动路径不 kill 进程重复同一步，核对进入既有 `/notifications/:id` 且账号校验生效
- Assertion scope: 冷启动先保留 launch payload，等 session 恢复和 router ready 后校验 owner 并消费一次，恢复前 session 为 null 不丢弃；账号不符或恢复后仍无 session 才丢弃；热启动走同一 pending/校验/消费链，进入既有详情路由。
- Coverage note: 此系统级行为由宿主 adb 检查；进程内 instrumentation 不执行会终止自身的操作。

#### Scenario: 退出或换号

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::退出换号停止并取消全部通知
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::退出切号取消WorkManager唯一任务
  - [X] adb 设备检查：退出或切换账号后执行 `adb shell dumpsys jobscheduler` 与 `adb shell dumpsys notification`，确认无本应用活动任务、无本能力系统通知；切换前已发出的旧响应不得在切换后发布
- Assertion scope: 退出或换号后取消唯一 WorkManager 任务、取消本应用全部本地通知、清空账号命名空间状态与缓存；未登录不再启动；切换前已发出的轮询响应不得在切换后发布通知。

#### Scenario: 权限撤销与恢复

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限撤销后停止并清理
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::系统设置恢复授权后自动启用
  - [X] adb 设备检查：`adb shell pm revoke com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 后回前台，确认任务与通知被清理；`adb shell pm grant com.example.pandora_actions android.permission.POST_NOTIFICATIONS` 后回前台，确认自动恢复基线/唯一任务且不重复弹框
- Assertion scope: 撤销通知权限时停止任务、取消本应用系统通知并清理本能力状态，不阻塞业务；系统设置恢复授权后由前台 resume 自动建立/恢复并注册唯一任务，不重复请求权限。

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
- Assertion scope: refresh 明确 401 和业务 403 均取消唯一周期任务与本能力本地通知、清空账号通知状态及缓存；前台会话仍保留，403 不登出。
- Assertion scope: 后台由显式 `apiBaseUrl` 创建，不依赖 RuntimeHandle 或新配置；只读 `SecureSessionStore.field`、不写/清；使用真实 `BackendApi`/`BackendApiFieldApi`/`BackendAuthRepository`，业务 401 → refresh 成功后用同一 BackendApi/FieldApi **新建** `NotificationApiRepository` 重试成功，不复用旧仓储 `_authorization` 快照；刷新本身 401 才停止；TLS/网络失败不登出、不忙等待或立即循环重试，结束本轮并在下一次前台 resume 重试一次或由标准调度重试；发布前 owner/generation 不匹配则停止且不发布；`forBackground` 复用同一 BackendApi，无第二 HTTP/仓储。
