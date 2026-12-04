# Test Plan

<!-- Mapping only. WorkManager + local notifications are selected; tests are planned and not claimed as executed. -->

## frontend--field-background-notifications

### Requirement: 后台系统通知由用户显式开启且默认关闭

#### Scenario: 默认关闭

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::默认关闭不注册后台任务
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::未启用不注册WorkManager任务
- Assertion scope: 首次进入通知页时开关关闭；不注册 WorkManager、不轮询、不发布本地通知。
- Coverage note: Android 测试尚未创建，不伪称已覆盖。

#### Scenario: 点击开关按顺序建立基线

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::点击开关先请求POST_NOTIFICATIONS
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::权限通过后完整GET建基线再注册
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::基线失败页内重试不注册
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::说明行存在且无额外确认弹窗
- Assertion scope: 点击开关即开启意图；说明行展示 15 分钟/Doze/权限，不弹额外确认；先请求权限，权限通过后普通完整 GET 建立并持久化基线，成功后才注册任务；基线失败不注册，页面内可重试且不阻塞其他业务页。

#### Scenario: 通知权限被拒绝

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::通知权限拒绝不可用且不注册
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::通知渠道work_updates小图标初始化
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::POST_NOTIFICATIONS拒绝不注册任务
- Assertion scope: `POST_NOTIFICATIONS` 拒绝或系统关闭通知时显示不可用、不建立基线、不注册后台任务、不显示已开启；渠道 `work_updates` 和小图标 `ic_stat_notification` 按插件初始化，不以任务已调度代替通知可达。
- Coverage note: 权限后的系统可见性测试尚未创建，不伪称已覆盖。

#### Scenario: 关闭后收束

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::关闭停止并取消通知
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::关闭后清空已见与缓存
- Assertion scope: 关闭后停止后台检查、取消本应用系统通知、清空已见集合和条件读取缓存；之后轮询不再发布通知。

### Requirement: 首次启用以现有通知为基线且不补投历史

#### Scenario: 首次启用只建基线

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::首次启用只建立已见基线
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::基线后新有效未读才提醒
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::重启后从已保存基线继续不重来
- Assertion scope: 首次启用完整读取当前集合只记录已见 ID，包括当前未读；不发布任何系统通知；基线持久化后重启/下一次后台调度从已保存状态继续，不从零基线重来，此后首次出现的有效未读才提醒。

#### Scenario: 历史不补投

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::历史未读已读删除失权均不补投
- Assertion scope: 开启时历史未读、已读、个人删除、失权通知均不产生系统提醒，不创建新事件或补投记录；只有开启后新出现的有效未读进入提醒。

### Requirement: 系统通知只反映服务端当前有效通知

#### Scenario: 新通知提醒一次

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::新通知只提醒一次
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::多页新通知合并去重
- Assertion scope: 首次见到的有效未读通知各发布一次系统通知并记录已见；翻页读取多个新 id 时按 id 去重，不重复发布已见条目，不因分页顺序重复。

#### Scenario: 未变化不提醒

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::304不重复提醒
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::读态变化不当作新通知
- Assertion scope: 304 或已见 ID 集合未变时不发布系统通知，不改写已见集合或应用内读态；仅 `readAt` 变化但通知集合未变时不产生新系统通知。

#### Scenario: 删除或失权收束

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::完整核对确认删除失权才取消
- Assertion scope: 只有一次完整分页核对确认已提醒通知被本人删除、目标失权或退出当前有效集合时，才取消对应系统通知；不保留可点击旧入口，不重新发布，不影响其他收件人。

#### Scenario: 不读取详情、不补历史

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::只读列表摘要不请求详情
- Assertion scope: 只使用通知列表摘要生成系统通知，不请求详情；不为开启前历史创建新事件、收件关系或补发记录。

### Requirement: 已发布通知只在完整分页核对后收敛

#### Scenario: 完整分页核对

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::完整分页核对新未读并复核已发布
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::跨页移动不重复不丢失
  - [ ] pandora_actions/test/api_field/notification_api_repository_test.dart::条件分页保留total与notModified
  - [ ] pandora_actions/test/api_field/notification_api_repository_test.dart::total缺失或非法抛malformedResponse
- Assertion scope: 全部页成功、`total` 稳定、唯一 ID 数与 `total` 一致时：新出现且未读的有效 ID 各提醒一次；已发布 ID 仍在集合中保留；只有完整集合确实缺失的已发布 ID 取消；跨页移动但仍在集合中的 ID 不重复、不丢失。接口测试断言 `NotificationPageData` 读取真实 `total`/`notModified`，`conditional:true` 走 C 缓存端口而非另建 HTTP；真实 API 的 `total` 缺失/非法抛 `malformedResponse`，不静默为 null。

#### Scenario: 单页缺失不当作删除

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::单页缺失不取消已发布通知
- Assertion scope: 某一页未出现已发布 ID，但页数/唯一 ID 数与 `total` 不一致或仍有页未成功读取时，不取消该通知、不当作删除/失权；保留待下一次完整核对。

#### Scenario: 部分请求失败或 total 变化

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::部分失败或total变化不增不删
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::失败保留pending与已发布状态
- Assertion scope: 任意分页失败、`total` 变化或分页未完成时，本轮不新增、不取消系统通知，已见集合与已发布状态保持不变；部分失败保留待续跑进度，`total` 变化丢弃进度后重新核对，均不得把未完成页当作删除。

#### Scenario: 高总量跨轮推进

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::高总量跨轮续跑不重复
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::预算耗尽scanCursor继续不重放
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::verify阶段从verifyCursor继续
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::跨轮保存摘要读态
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::账号命名空间状态隔离
- Assertion scope: 单轮预算耗尽时分别保存 scan/verify 游标、必要摘要/读态（含 `readAt`）与页位置，后续轮次从对应阶段继续；每轮至少推进一个请求，不重放全部旧页、不设固定总页数上限、不从零基线重来、不重复提醒；只有完整集合完成后才收敛，最终新未读仍能提醒；状态按账号命名空间隔离，换号不读取旧账号的已见/已发布状态。

#### Scenario: 跨轮恢复摘要复核

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::恢复同页304复用摘要
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::恢复同页200同表示继续
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::恢复同页200变化重启
- Assertion scope: 从 pending 恢复时按原 page/filter/category 发起条件 GET；304 只在当前缓存有效时复用已保存摘要/读态；200 将完整表示与 pending 页逐字段/规范摘要比较，相同则采用新鲜页继续，真正变化才丢弃 pending 并重算/重启扫描，不直接发布旧摘要；不新增 HTTP 接口。

#### Scenario: 进程重启无缓存200同表示继续

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::进程重启无缓存200同表示继续
- Assertion scope: 进程重启或 C 缓存被 LRU 淘汰后，pending 页无缓存，服务端返回 200 且完整表示与 pending 页逐字段相同；采用该新鲜页继续高总量扫描，不从零基线、不把 200 本身判为变化、不重复提醒；后续页完成后才收敛。

#### Scenario: 已读变化

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_polling_test.dart::已读变化不新增也不单独取消
- Assertion scope: 已发布通知 `readAt` 变为已读但仍在完整有效集合中时，不产生新系统通知，也不仅因已读而取消；删除/失权仍按完整核对规则处理。

### Requirement: 后台检查使用标准 WorkManager 周期任务

#### Scenario: 周期任务与网络约束

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::WorkManager唯一周期任务15分钟CONNECTED
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::Android-only初始化WorkManager
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::callbackDispatcher初始化与取消
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::registerPeriodicTask15分钟CONNECTED唯一名
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::inputData包含apiBaseUrl且不依赖RuntimeHandle
- Assertion scope: 启用后只存在一个 `pandora.notifications.periodic` 周期任务，频率 15 分钟、`NetworkType.connected`、`ExistingPeriodicWorkPolicy.update`，inputData 带现有 `apiBaseUrl` 字符串；`callbackDispatcher` 是顶层 entrypoint 并能初始化；`main_field` 仅 Android 初始化；关闭时 `cancelByUniqueName`；不使用 `ForegroundServiceConfig`/常驻通知。

#### Scenario: 省电延迟不保证实时

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::状态显示延迟不承诺实时
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::Doze与省电延迟不伪造实时
- Assertion scope: 状态显示最近检查/延迟，不显示“全天在线”；Doze/省电/厂商延迟时任务延后而非伪造成功；恢复后按标准调度继续。

#### Scenario: 不使用 FGS、精确闹钟或推流

- Test/check:
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::Manifest与配置无FGS常驻精确闹钟batteryFCM
- Assertion scope: Manifest/插件配置没有前台服务、常驻通知、精确闹钟权限、忽略电池优化请求、FCM/新推流；只有 WorkManager 周期任务和本地通知。

#### Scenario: Force-stop 尊重系统

- Test/check:
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::forceStop后不自建恢复
- Assertion scope: Force-stop 后不自建 BOOT receiver/服务/自动恢复；用户重新打开应用后由 WorkManager 标准调度恢复；状态如实显示停止/恢复，不伪造实时。

### Requirement: 系统通知内容与账号生命周期安全

#### Scenario: 账号不一致丢弃跳转

- Test/check:
  - [X] pandora_actions/test/field/navigation/notification_deep_link_test.dart::通知详情刷新深链无来源时安全回通知列表
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::账号不一致丢弃系统通知跳转
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::冷启动保留payload等待session恢复和router ready后消费
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::冷启动session恢复前不丢弃launch payload
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::热启动onDidReceiveNotificationResponse进入既有路由
  - [ ] android/app/src/androidTest/kotlin/com/example/pandora_actions/WorkManagerNotificationPathTest.kt::通知点击冷热启动进入既有详情
- Assertion scope: 现有深链用例已断言 `/notifications/:id` 详情路由和返回列表；拟建账号用例断言系统通知携带发布账号，冷启动先保留 launch payload，等 session 恢复和 router ready 后校验 owner 并消费一次，恢复前 session 为 null 不丢弃；账号不符或恢复后仍无 session 才丢弃；热启动走同一 pending/校验/消费链，不新建平行通知页。
- Coverage note: 现有深链只覆盖路由回退，不覆盖系统通知账号绑定与点击校验。

#### Scenario: 退出或换号

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::退出换号停止并取消全部通知
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::退出切号取消WorkManager唯一任务
  - [ ] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::通知权限撤销停止并取消
- Assertion scope: 退出、换号或撤销通知权限后取消唯一 WorkManager 任务、取消本应用全部本地通知、清空账号命名空间状态与缓存；切换前已发出的轮询响应不得在切换后发布通知。

#### Scenario: 认证与网络失败

- Test/check:
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::显式apiBaseUrl注入不依赖RuntimeHandle
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::后台只读field不写回
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::真实401刷新后新仓储重试
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::refresh401停止本能力
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::TLS失败不登出
  - [ ] pandora_actions/test/field/notifications/background/background_notification_account_test.dart::发布前owner或generation不匹配停止
  - [ ] pandora_actions/test/api_field/backend_api_field_api_test.dart::forBackground复用同一BackendApi适配器
- Assertion scope: 后台由显式 `apiBaseUrl` 创建，不依赖 RuntimeHandle 或新配置；只读 `SecureSessionStore.field`、不写/清；使用真实 `BackendApi`/`BackendApiFieldApi`/`BackendAuthRepository`，业务 401 → refresh 成功后用同一 BackendApi/FieldApi **新建** `NotificationApiRepository` 重试成功，不复用旧仓储 `_authorization` 快照；刷新本身 401 才停止；TLS/网络失败不登出；发布前 owner/generation 不匹配则停止且不发布；`forBackground` 复用同一 BackendApi，无第二 HTTP/仓储。
