# Spec Delta

## ADDED Requirements

### Requirement: EMAS 设备注册与账号绑定随登录建立

Android 客户端 SHALL 在有效登录会话（登录成功或恢复会话）且系统通知权限可用后，向 EMAS 注册当前设备并 `bindAccount` 当前应用用户标识。同一设备同一时刻 SHALL 只绑定一个账号；同一账号 MAY 关联多台设备。绑定 SHALL 幂等，重复登录或恢复会话 MUST NOT 产生重复账号或重复设备记录。注册/绑定失败 MUST NOT 阻塞登录、退出或任何业务请求，MUST NOT 反复弹框或忙等待；前台 resume 或下一次启动 SHALL 重试。未登录、权限被拒绝或已解绑的设备 MUST NOT 被声明为可接收系统通知。

#### Scenario: 首次登录完成注册与绑定

- **WHEN** Android 用户登录成功或恢复有效会话，且 `POST_NOTIFICATIONS` 可用
- **THEN** 客户端完成 EMAS 设备注册并把当前用户标识绑定到本设备；不显示开关、状态说明或额外页面

#### Scenario: 同账号重启幂等确认

- **WHEN** 同一账号的进程重启或再次恢复会话
- **THEN** 进程启动重新执行 `PushServiceFactory.init` 与厂商初始化；复用 EMAS 已持久化的 deviceId 与账号绑定，`bindAccount` 幂等，不重复注册新设备、不产生第二套绑定

#### Scenario: 绑定失败不阻塞业务

- **WHEN** EMAS 注册或 `bindAccount` 因网络、配置或服务错误失败
- **THEN** 登录与业务继续可用，不进入忙等待或循环重试；下一次前台 resume 或启动再试，未成功前不宣称系统通知可达

#### Scenario: 一账号多设备

- **WHEN** 同一用户在两台 Android 设备上分别登录
- **THEN** 两台设备各自绑定同一账号，服务端按账号推送时两台均可收到；任一设备退出只解绑该设备，不影响另一台

### Requirement: 中国大陆 Android 使用 EMAS 厂商通道

中国大陆 Android 构建 SHALL 接入 EMAS 4.0.1 主 SDK、厂商公共组件及小米、华为、荣耀、OPPO、vivo、魅族扩展包，并按“主 SDK 初始化 → 厂商通道注册”顺序初始化。厂商参数 SHALL 通过 Manifest 元数据或初始化参数提供；点击 SHALL 经 `PushPopupActivity` 中转并统一进入 `MessageReceiver.onNotificationOpened`。除 FCM 外厂商通道只保证点击回调，实现 MUST NOT 依赖到达/清除回调。渠道 SHALL 固定为 `work_updates`，服务端 `ChannelId` 与客户端一致，且 `VendorChannelActivity` 必须指向该辅助弹窗。

#### Scenario: 厂商离线通知可展示

- **WHEN** 小米、华为、荣耀、OPPO、vivo 或魅族设备上的应用处于后台或进程被杀，服务端向该账号推送通知
- **THEN** 厂商通道展示系统通知，标题/正文来自服务端通知事件，渠道为 `work_updates`

#### Scenario: 厂商通知点击回到应用

- **WHEN** 用户点击厂商通道通知
- **THEN** `PushPopupActivity` 完成中转，`onNotificationOpened` 收到 payload，应用按既有 `/notifications/:id` 进入详情，不额外停留在空白中转页

#### Scenario: 不依赖到达或清除回调

- **WHEN** 厂商通道只回调 `onNotificationOpened` 而未回调 `onNotification` 或 `onNotificationRemoved`
- **THEN** 系统通知展示与点击仍正常，业务不因缺少到达/清除回调而丢事件或重复发布

### Requirement: 推送只由新建通知事件触发且不建立第二套通知语义

服务端推送字段、事务、幂等与凭据合同 SHALL 以 `backend--notification` 的「新建通知事件在事务提交后尽力推送」为准；本条 MUST NOT 重复维护第二份服务端合同。客户端 SHALL 只消费新事件到达提示：系统通知不建立第二套查询，不携带可读列表正文；点击后仍按既有详情接口重新校验权限与账号，不改变已读/处理状态。

#### Scenario: 结案产生结果事件时按新事件推送

- **WHEN** `resolve` 结案时创建新的审核结果通知事件，或 `resolveHandover` 仅更新原事件而不创建新结果通知
- **THEN** `resolve` 的新结果事件按新事件规则对实际收件人 after-commit 推送；`resolveHandover` 因未新建事件不推送；原请求事件不因结案重复推送

#### Scenario: 新建事件按收件人推送

- **WHEN** 任务审核请求、结果、评论、新增关联或交接请求在同一事务内新建事件并保存收件关系
- **THEN** 事务提交后只为本次实际收件人各调用一次 EMAS PushV2，标题/正文与应用内通知一致

#### Scenario: 事务回滚不推送

- **WHEN** 业务事务在保存通知后被回滚
- **THEN** after-commit 不执行，任何收件人都不会收到系统推送

#### Scenario: 重放或关系刷新不重复推送

- **WHEN** 同一通知事件被幂等重放，或组织/任务变化刷新开放请求关系
- **THEN** 不新建事件、不重复推送；已收到推送的用户不因刷新再次收到同一事件

#### Scenario: 推送失败不影响应用内通知

- **WHEN** EMAS 调用超时、返回错误或服务端未配置推送
- **THEN** 业务事务、通知事件、收件关系、已读/处理状态均不受影响；系统提示按 best-effort 丢失，应用内列表仍可读取

#### Scenario: 删除或失权后点击

- **WHEN** 用户个人删除通知或失去目标查看权后，点击此前已展示的系统通知
- **THEN** 进入既有详情路由后按当前权限拒绝或显示通用失败，不显示旧账号/旧目标正文，不恢复已删除通知

### Requirement: 通知点击复用既有详情路由

系统推送 SHALL 携带 `payload=<ownerUserId>:<notificationId>` 以及可选的同值扩展字段。客户端 SHALL 先把 payload 持久写入一次性待消费槽。Flutter bootstrap 安装监听后 SHALL 主动调用 `consumePendingTap()` 一次，回收监听前事件；运行时事件 SHALL 调用同一读取确认。native SHALL 仅在 Dart 确认读取时原子清槽；重复读取最多一个取得 payload，Dart 对同一 payload 只导航一次。冷启动 SHALL 等待 session/router ready 后再校验；热启动走同一链。仅当前账号与 owner 一致才 SHALL 消费一次并进入既有 `/notifications/:id`；不符、非法或无 session SHALL 丢弃。MUST NOT 新增并列详情页或绕过权限。

#### Scenario: 冷启动等待会话恢复

- **WHEN** 应用因点击通知冷启动，session 仍在恢复且 router 尚未 ready
- **THEN** payload 保留在一次性槽中，不因 session 暂时为 null 丢弃；恢复后账号一致才消费并进入既有详情

#### Scenario: 热启动复用同一链

- **WHEN** 应用在前台或后台运行，用户点击通知
- **THEN** `onNotificationOpened` 投递 payload；engine 已附着但 Dart listener 尚未安装时原生槽保留，listener ready/确认读取后才清空并只导航一次；Flutter 校验当前账号后进入既有详情，不重复创建页面或重复消费

#### Scenario: 监听器安装前事件丢失后主动回收

- **WHEN** `onNotificationOpened` 已把 payload 写入槽，但事件在 Dart 安装监听前发出并丢失
- **THEN** Flutter bootstrap 安装监听后主动调用 `consumePendingTap()` 一次取得并原子清空槽；随后只导航一次，不因没有事件回调而永久卡住

#### Scenario: 账号不一致丢弃

- **WHEN** 用户 A 的通知仍存在，用户 B 登录后点击该通知
- **THEN** 客户端丢弃跳转，不打开 A 的详情，也不把 A 的标题/正文显示给 B

#### Scenario: 重复点击只消费一次

- **WHEN** 同一 payload 被连续投递或冷启动与热启动路径同时到达
- **THEN** 只消费一次并导航一次；后续重复 payload 被清空或丢弃，不叠加路由

### Requirement: 旧后台检查机制完全移除

Android 客户端 MUST NOT 再使用 WorkManager 周期任务、`flutter_local_notifications`、后台 poller、账号基线/分页 scan/verify、本地通知发布/取消或后台会话刷新。MUST NOT 保留轮询回退、双写、隐藏开关或“推送失败后改轮询”的分支。MUST NOT 引入前台服务、常驻通知、精确闹钟、忽略电池优化、FCM 或自建长连接。`pubspec.yaml`、Gradle、Manifest、Dart/Kotlin 源码和测试中 MUST NOT 残留旧机制依赖、周期任务、`androidx.work` 运行时或可执行的旧状态机。只有新 EMAS receiver 接收的系统通知 payload 可走既有详情路由；旧 WorkManager/local plugin 的 pending payload 与旧账号状态 MUST NOT 读取、恢复或消费，其残留键只随应用数据清理，不在新代码中迁移。

#### Scenario: 依赖与 Manifest 无旧机制

- **WHEN** 审查 `pubspec.yaml`、Gradle、Manifest 和最终 APK
- **THEN** 不存在 `workmanager` Flutter 插件、`flutter_local_notifications`、`androidx.work`、WorkManager 周期任务、前台服务、精确闹钟、battery exemption 或 FCM 配置

#### Scenario: 运行期无周期任务

- **WHEN** 登录并保持应用运行，执行系统任务/作业检查
- **THEN** 不存在 `pandora.notifications.periodic` 或任何由本应用注册的周期后台通知任务

#### Scenario: 旧包已登录设备切换到新包

- **WHEN** 设备已安装旧包 `com.example.pandora_actions` 且已登录、周期轮询已注册，现卸载旧包并安装新包 `com.pandora.actions`
- **THEN** 旧包必须卸载且包记录消失，旧 WorkManager/JobScheduler 任务停止，旧系统通知清除，旧本地假数据随旧包应用数据丢弃；新包作为独立安装只运行 EMAS，用户重新登录后按服务端账号数据恢复业务数据并重新绑定推送账号；不读取或迁移旧包状态

#### Scenario: 代码审查无旧路径

- **WHEN** 审查通知相关 Dart/Kotlin 源码
- **THEN** 不存在 `background_notification_*`、`BackgroundNotificationPoller`、本地通知渠道发布/取消、通知基线/scan/verify 状态机；不执行旧任务取消、旧通知清理或旧状态读取

## MODIFIED Requirements

### Requirement: 后台系统通知随登录自动启用且不改变通知页界面

Android 系统通知 SHALL 由阿里云 EMAS 移动推送提供，并在有效登录会话（登录成功或恢复会话）且系统通知权限可用后自动完成设备注册与账号绑定。MUST NOT 提供应用内开关、页面状态说明、页内重试或设置卡片，通知页界面 MUST NOT 因本能力变化。未登录时 MUST NOT 绑定账号或发送系统通知。启用只请求标准 OS 通知权限；权限拒绝 MUST NOT 阻塞任何业务、MUST NOT 反复弹框、MUST NOT 注册或绑定。前台 resume SHALL 检查当前通知权限与绑定状态：系统设置恢复授权后 SHALL 自动注册/绑定；撤销授权后 SHALL 立即尝试解绑并清理本应用通知，离线失败时记录待解绑，下一次 resume/启动重试。

#### Scenario: 登录后自动启用

- **WHEN** Android 用户登录成功或恢复有效会话，且通知权限可用
- **THEN** 后台协调自动完成 EMAS 注册与账号绑定，不显示开关、状态说明、页内重试或设置卡片，通知页保持原界面；仅在需要时请求标准 OS 通知权限，不重复弹框

#### Scenario: 未登录不运行

- **WHEN** 没有有效登录会话（含退出后）
- **THEN** 不绑定账号、不发送系统通知；退出立即尝试解绑，离线失败记录待解绑并在下一次联网 resume/启动重试

#### Scenario: 通知权限被拒绝

- **WHEN** Android 13+ 用户拒绝 `POST_NOTIFICATIONS`，或系统设置中关闭本应用通知
- **THEN** 不阻塞登录后业务、不反复弹框、不注册或绑定账号；通知页不增加权限状态说明，不以“已注册设备”冒充系统通知可用

#### Scenario: 前台恢复检查权限

- **WHEN** 用户离开应用后在系统设置授予或撤销本应用通知权限，再回到前台
- **THEN** resume 只检查当前权限与绑定状态，不重复发起权限请求或弹框；恢复授权时自动注册/绑定，撤销时立即尝试解绑并清理本应用通知，离线失败记录待解绑并在下一次联网 resume/启动重试

### Requirement: 系统通知内容与账号生命周期安全

系统通知标题/正文 SHALL 来自服务端事件，并遵守现有可见权限；锁屏沿用系统默认，不新增隐私级别。点击 SHALL 进既有详情，打开前校验账号，不一致丢弃。冷启动 SHALL 保留 `onNotificationOpened` payload，等 session/router ready 后校验一次；恢复前 null MUST NOT 丢。退出/换号/撤销权限 SHALL 立即 `unbindAccount`、清理本应用通知并记录 pending unbind；无论解绑成功或失败，本应用通知与待消费 payload（含 Dart 内存 pending 与原生槽）MUST 先清理，pending unbind 只代表远端账号解绑重试。在线成功才完成远端解绑，离线/失败 MUST NOT 声称已解绑，旧绑定在下一次联网清理前仍可能收到现有事件文案；resume/启动先重试旧解绑，再绑当前账号，不以本地通知/轮询补偿。推送不携带业务读取凭据；详情请求 SHALL 按现有权限与关系重校验，失败不显示旧缓存正文。MUST NOT 因推送跳过权限判断、写已读或改处理状态。

#### Scenario: 账号不一致丢弃跳转

- **WHEN** 用户 A 的系统通知仍存在，用户 B 随后登录并点击该通知
- **THEN** APP 丢弃该跳转，不打开 A 的通知详情，也不把 A 的标题/正文显示给 B

#### Scenario: 冷启动等待会话恢复与路由就绪

- **WHEN** 应用因点击通知冷启动，session 尚在恢复且 router 尚未 ready
- **THEN** 先保留 payload，不因 session 暂时为 null 丢弃；等现有 session 恢复和 router ready 后校验 owner，一致才消费一次并进入既有详情，账号不符或恢复后仍无 session 才丢弃

#### Scenario: 退出或换号

- **WHEN** 用户退出或切换账号，网络在线或离线
- **THEN** 立即调用 `unbindAccount` 并清理本应用系统通知，同时本地记录 pending unbind；无论解绑成功或失败，本应用通知与待消费 payload 必须先清理；在线成功时远端解绑；离线/失败时不声称远端已解绑，旧绑定在下一次联网清理前仍可能收到现有事件标题/正文；resume 或下一次启动先重试旧账号解绑，再绑定当前账号；账号不一致的旧通知仍丢弃跳转，不改用本地通知或轮询补偿

#### Scenario: 权限撤销与恢复

- **WHEN** 用户在系统设置撤销或恢复本应用通知权限并回到前台
- **THEN** 撤销时立即尝试解绑并清理本应用系统通知，无论解绑成败都先清本地通知/payload，离线失败记录待解绑并在下一次联网 resume/启动重试，不阻塞业务；恢复时 resume 自动注册/绑定，不重复弹框

#### Scenario: 认证与网络失败

- **WHEN** 推送点击后的详情请求遇到业务 401、refresh 明确 401、403，或 TLS/网络无响应/超时
- **THEN** 业务 401 沿用现有会话刷新/重试规则；refresh 明确 401 或 403 时按现有详情错误处理，不显示通知快照或旧 payload；TLS/网络失败保留登录与有效缓存，不当作登出、不忙等待或循环重试；EMAS 注册/绑定失败与业务鉴权相互独立，不因推送通道状态改变登录会话或伪造新通知

#### Scenario: 点击后按当前权限读取详情

- **WHEN** 用户点击通知时仍有账号绑定，但已失去目标查看权或已个人删除
- **THEN** 进入既有详情路由后按当前权限拒绝或显示通用失败，不显示通知快照、旧正文或旧读态

## REMOVED Requirements

### Requirement: 登录后首次以现有通知为基线且不补投历史

**Reason**: provider 推送只对新建事件触发，客户端不再需要读取服务端历史集合建立“已见基线”，也不存在本地补投历史的问题。

**Migration**: 删除 `BackgroundNotificationStateStore` 的基线/已见/分页状态及首次完整 GET；历史通知仍可通过既有请求式列表读取，但不会因首次绑定账号产生系统提醒。

### Requirement: 系统通知只反映服务端当前有效通知

**Reason**: 推送是事件发生时的到达提示，不承诺镜像“当前有效集合”；应用内列表才是当前权限与收件关系的权威结果。

**Migration**: 删除后台列表扫描、候选去重与本地发布；点击详情仍按当前权限重新读取，失权/删除由详情请求拒绝。

### Requirement: 已发布通知只在完整分页核对后收敛

**Reason**: 系统通知由 EMAS/厂商通道展示，客户端不再持有可取消的本地通知集合，也没有分页 scan/verify 与“完整核对后才取消”的机制。

**Migration**: 删除 scan/verify 双游标、pending 页摘要、已发布 ID 集合与本地 `cancel`；已展示通知无法可靠撤回，删除/失权后由点击详情权限兜底。

### Requirement: 后台检查使用标准 WorkManager 周期任务

**Reason**: 用户要求完全移除旧原生/后台轮询机制，改由 provider 推送；不再保留 WorkManager 作为降级。

**Migration**: 删除唯一周期任务、`callbackDispatcher`、`inputData`、`CONNECTED` 约束、Force-stop 后恢复逻辑及 `workmanager` 依赖；不建立替代的定时任务。
