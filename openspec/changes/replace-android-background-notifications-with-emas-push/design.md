# Design

## Context

现有实现（归档变更 `2026-12-05-add-android-background-notifications`）由四层组成：

1. `background_notification_workmanager.dart`：WorkManager 唯一周期任务、本地通知插件、冷启动 payload、账号状态协调。
2. `background_notification_poller.dart`：约 15 分钟一轮的服务端分页扫描、scan/verify 双游标、已读/删除收敛、本地通知发布与取消。
3. `background_notification_state_store.dart`：账号命名空间基线、已见/已发布、分页摘要与权限请求标记。
4. `background_notification_session.dart`：后台只读会话、内存 refresh、401 重试。

通知业务本身是请求式资源：`NotificationController` 提供列表/未读/详情/标读/设未读/删除；`NotificationOperations` 在任务、评论、关联、交接等业务事务内发布事件并建立收件关系。系统通知只是“新事件到达”的提示，不应成为第二套数据源。

主规格 `frontend--field-notification` 原有“不依赖推送/推流”的表述，本次通过 delta 收窄为“推送只作到达提示和详情入口，列表/详情/统计仍只走请求式接口”；`backend--notification` 原有“通知不是推送/推流制消息”的表述同样收窄为“应用内读取是唯一权威，EMAS 推送只是提交后的尽力提示”。这不是放开推送作为数据源，而是允许系统提示存在。

本次把第 1～4 层整体替换为 EMAS 移动推送：客户端向 EMAS 注册设备并把当前应用账号绑定到设备；服务端在通知事件事务提交后按收件人调用 EMAS Push；系统通知由 EMAS/厂商通道展示；点击回到既有 `/notifications/:id`。通知事件、收件人、已读、处理、权限与目标页面均不改。

## Goals / Non-Goals

**Goals**

- 完全删除 WorkManager 周期检查、后台 poller/state/session、`flutter_local_notifications` 及本地通知派生逻辑，不保留轮询回退或双写。
- Android 登录后完成 EMAS 设备注册与账号绑定；退出/换号/权限撤销正确解绑与清理；失败不阻塞业务，下一次前台恢复重试。
- 中国大陆 Android 接入 EMAS 官方支持的小米、华为、荣耀、OPPO、vivo、魅族厂商通道，厂商离线通知可展示、可点击。
- 服务端只对**新建**通知事件的真实收件人推送；事务回滚不推送；重放/关系刷新不重复推送；推送失败不影响业务。
- 点击走既有 `/notifications/:id`，冷/热启动一致，账号不符丢弃，恢复前不丢 payload。
- 保留标准 `POST_NOTIFICATIONS` 权限提示、通知页界面与既有通知业务语义。

**Non-Goals**

- 不新增通知类型、事件分类、收件人规则、已读/处理语义、通知页 UI 或目标页面。
- 不新增公开 API、请求/响应 DTO、数据库表/迁移、OpenAPI 变更或设备注册接口。
- 不做推送到达率/点击率统计、回执运营看板、消息中心、站内信或 iOS/Web 推送。
- 不引入 FCM、自建长连接、前台服务、精确闹钟、忽略电池优化或后台静默同步。
- 不保证强实时；EMAS、厂商通道、系统省电策略仍可能延迟或丢弃。
- 不修改主规格、不写实现、不执行测试、不提交/推送/PR、不归档。

## Decisions

### D1：以 EMAS Android SDK 4.0.1 为唯一 provider，停止本地轮询

- 依据当前官方文档：4.0.1 发布说明（2026-11-13 更新、SDK 2026-11-12 更新）、4.x 接入指南、厂商通道/辅助弹窗、4.x 升级指南、4.x 账号管理接口。EMAS 仍在维护，不因旧版 OneSDK/3.x 资料迁移 provider。
- 仓库根目录 `sdk_doc` 是官方 Android SDK 4.x 接入指南，正文示例以 4.0.0 为基线；本计划按 4.0.1 发布说明固定版本，并按 `sdk_doc` 逐条对齐接入步骤。`sdk_doc`/ZIP 可能含凭据行或本地 EMAS 凭据文件，**不读取、不复制、不写入**任何凭据值；计划只写配置键与注入方式。
- **不**保留 WorkManager 作为降级：provider 不可用时，应用内通知仍可通过既有请求式列表读取；系统通知丢失是明确的 best-effort 结果，不以轮询兜底。
- 服务端选择 EMAS 服务端 **PushV2** 而非客户端 SDK 直推：客户端不持有 AccessKey，推送目标由服务端按收件关系计算，避免客户端伪造收件人。官方已发布 [PushV2 接入指南](https://help.aliyun.com/zh/document_detail/2986583.html)与 [Push V1→V2 迁移指南](https://help.aliyun.com/zh/document_detail/2987323.html)；V1 平铺参数且存在历史废弃字段，因此本计划直接采用 V2 结构化 `PushTask`，不保留 V1。
- **ZIP 文件表已确认**（按用户读取的文件表）：`E:\AI\pandora-actions\OneSDK-2026-12-11-10-24-33.zip` 仅含 `alicloud-android-push-4.0.1`、`alicloud-android-els-1.0.0`、`alicloud-android-error-1.1.0`、`alicloud-android-logger-1.2.0`、`alicloud-android-utdid-2.9.0` 五个 AAR；不含厂商扩展 AAR，ZIP 内也没有接入文档。仓库根目录 `sdk_doc` 是官方 Android SDK 4.x 接入指南（示例 4.0.0）；该清单作为 4.0.1 主 SDK/辅助件的输入基线，厂商包与版本仍以官方 4.x 来源为准，不把 ZIP 当作完整集成包。

### D2：Android 依赖、仓库与厂商模块

`pandora_actions/android/build.gradle.kts` 现有 `allprojects { repositories { google(); mavenCentral() } }`；Gradle 默认 `PREFER_PROJECT` 会优先项目级仓库，因此必须在该 `allprojects.repositories` 内追加阿里云、荣耀、华为仓库，保留 google/mavenCentral，**不改为 settings 优先**：

```kotlin
allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://maven.aliyun.com/nexus/content/repositories/releases/") }
        maven { url = uri("https://developer.hihonor.com/repo") }
        maven { url = uri("https://developer.huawei.com/repo/") }
    }
}
```

`pandora_actions/android/app/build.gradle.kts` 依赖固定版本，Maven 主路径不使用 `4.+`、`@aar` 或 `transitive = false`：

```kotlin
implementation("com.aliyun.ams:alicloud-android-push:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push-xiaomi:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push-huawei:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push-honor:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push-oppo:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push-vivo:4.0.1")
implementation("com.aliyun.ams:alicloud-android-third-push-meizu:4.0.1")
```

**ZIP 输入基线与差异**（按用户读取的文件表）：

| 组件 | ZIP 是否提供 | 版本/计划来源 | 与完整 4.x 接入的差异 |
| --- | --- | --- | --- |
| `alicloud-android-push` | 是 | Maven `4.0.1`；ZIP 仅作输入/版本基线 | 主 SDK 通过 Maven 引入 |
| `alicloud-android-els` | 是 | ZIP `1.0.0` 仅作输入基线；实际以 Maven 传递解析为准 | 不放入 `libs`，不 pin 传递依赖 |
| `alicloud-android-error` | 是 | ZIP `1.1.0` 仅作输入基线；实际以 Maven 传递解析为准 | 不放入 `libs`，不 pin 传递依赖 |
| `alicloud-android-logger` | 是 | ZIP `1.2.0` 仅作输入基线；实际以 Maven 传递解析为准 | 不放入 `libs`，不 pin 传递依赖 |
| `alicloud-android-utdid` | 是 | ZIP `2.9.0` 仅作输入基线；实际以 Maven 传递解析为准 | 不放入 `libs`，不 pin 传递依赖 |
| `alicloud-android-third-push` | **否** | 官方 4.x 文档/Maven `4.0.1` | ZIP 缺公共组件，必须另行提供 |
| 小米/华为/荣耀/OPPO/vivo/魅族扩展包 | **否** | 官方 4.x 文档/Maven 各自 `4.0.1` | ZIP 不含任何厂商 AAR，不能声称已含六厂商 |
| 移动推送接入文档 | **ZIP 内否** | 仓库根目录 `sdk_doc`（官方 4.x 指南，示例 4.0.0）/ 官方链接 | ZIP 不含文档；不虚构独立用户文档 |

- **构建策略（仅 Maven）**：按 `sdk_doc` 的明确要求，使用 Maven 固定版本、保留传递依赖；`4.+`、`@aar`、`transitive = false` 均不得使用；**不把 ZIP 的 AAR 放入 `libs`，不使用 `implementation(files(...))`**。`sdk_doc` 明确“单独复制主 SDK 的 AAR 文件不能替代完整接入”，因此 ZIP 五个 AAR 只作为输入/版本基线与核对材料，实际集成由 Maven 引入 4.0.1 及传递依赖。
- **版本核对而非强制 pin**：实施时用 `./gradlew :app:dependencies --configuration releaseRuntimeClasspath` 对照 ZIP 文件表，记录主 SDK 与 `els/error/logger/utdid` 的实际解析版本。主 SDK 固定 4.0.1；辅助件若与 ZIP 文件表不同，只记录差异与官方 Maven 传递关系，**不自动对 Maven 传递依赖加 constraint/exclude 强制成 ZIP 版本**。
- 主 SDK 固定 **4.0.1**；`third-push` 及六个厂商扩展包（小米、华为、荣耀、OPPO、vivo、魅族）使用与主 SDK 配套的 **4.0.1** 线。若 4.0.1 发布说明对某个扩展包单列了不同版本，以发布说明的配套版本为准并在实施记录中写明，不使用 `4.+` 动态解析；这些包均不由 ZIP 提供。
- **覆盖官方支持的大陆 Android 厂商集合**，而不是只取发布说明恰好标出原生版本的三个：小米、华为、荣耀、OPPO、vivo、魅族。发布说明只明确列出小米 7.12.4、荣耀 10.0.31.302、vivo 4.1.7.0 的厂商原生版本；华为/OPPO/魅族原生版本由各自 4.0.1 扩展包传递依赖管理，规划中**不写**未经发布说明确认的版本号。
- 厂商初始化与配置（均须在主 SDK `PushServiceFactory.init` 之后）：
  - 小米：`MiPushRegister.register(context, XIAOMI_APP_ID, XIAOMI_APP_KEY)`，无 Manifest 元数据。
  - 华为：Manifest `com.huawei.hms.client.appid` = `appid=${HUAWEI_APP_ID}`；`HuaWeiRegister.register(application)`。
  - 荣耀：Manifest `com.hihonor.push.app_id`；`HonorRegister.register(application)`；额外荣耀 Maven 仓库。
  - OPPO：`OppoRegister.register(context, OPPO_APP_KEY, OPPO_APP_SECRET)`。
  - vivo：Manifest `com.vivo.push.api_key`、`com.vivo.push.app_id`；`VivoRegister.register(context)`。
  - 魅族：`MeizuRegister.register(context, MEIZU_APP_ID, MEIZU_APP_KEY)`；官方文档明确未配置魅族回执地址将不会下发魅族通道，部署时必须配置。
- 各厂商 AppID/AppKey/Secret 通过 `buildConfigField` 与 Manifest placeholders 注入，不写死；EMAS 控制台还需配置对应厂商密钥，客户端与服务端值必须来自同一厂商应用。
- 开启 R8 时按厂商文档保留必要规则：小米 `com.xiaomi.**`、华为 `com.huawei.**`、荣耀 `com.hihonor.push.**`、vivo `com.vivo.**`、魅族 `com.meizu.cloud.**`、OPPO `* extends android.app.Service`；Maven 集成时 EMAS consumer ProGuard 规则自动合并，不手工拆分 AAR 规则。
- `compileSdk = 37`、JDK 17、AGP 9.1.0、Gradle 9.3.1 已满足 4.x 最低要求（compileSdk 34、JDK 17、AGP 8.1.1、Gradle 8.0）。
- 不设置 `abiFilters`/`splits`，保留 SDK 传递依赖的 `libels.so`、`libjnidispatch.so`；APK 目标 ABI 跟随当前 Flutter 的 arm64-v8a、armeabi-v7a、x86_64，各目标均包含这两个 so。SDK 支持的额外架构按 SDK 原样保留，超出当前 Flutter APK 目标范围的架构无需新增支持。
- 移除 `androidx.work` 全部依赖（含 `androidx.work:work-testing`/`work-runtime`），不保留任何 WorkManager 运行时。`coreLibraryDesugaring` 仅因 `flutter_local_notifications` 引入，移除该插件后复核；无其他依赖需要时删除 desugaring 配置。

### D2.1：与 `sdk_doc` 的逐条对齐

| `sdk_doc` 要求 | 本计划落点 |
| --- | --- |
| Maven 仓库 `https://maven.aliyun.com/nexus/content/repositories/releases/`；固定版本、保留传递依赖；禁止 `4.+`/`@aar`/`transitive=false`；单独复制主 SDK AAR 不能替代完整接入 | D2 使用该仓库；只通过 Maven 引入 `alicloud-android-push:4.0.1` 与厂商包；ZIP 只作输入/版本基线，不放入 `libs` |
| AppKey/AppSecret 可用 `PushInitConfig` 或 Manifest 二选一 | 本项目选择 `PushInitConfig` 代码配置，避免 Manifest 明文；值由 `BuildConfig`/部署注入，计划不写凭据 |
| 自定义 `Application.onCreate()` 主线程 `PushServiceFactory.init`；所有需要接收推送的进程都初始化 | `PandoraApplication.onCreate` 主线程 init；当前单进程；若新增推送进程，在该进程重复 init |
| 登录后且标准 `POST_NOTIFICATIONS` 可用后 `register`；按实际推送进程执行 | 登录后且 `POST_NOTIFICATIONS` 可用后才 `registerAndBind`；不自定义推送进程时在主进程执行。按 `sdk_doc` 公开接入步骤，`PushServiceFactory.init` 在 Application 启动时执行；不引入独立隐私同意状态 |
| 日志等级在 init 后、register 及厂商初始化前设置；上线 `LOG_ERROR` 且关闭 `setDebug` | 调试构建设置 `LOG_DEBUG`/`setDebug(true)`；release 设置 `LOG_ERROR`/`setDebug(false)`；顺序固定 |
| 创建 `NotificationChannel`，服务端 channelId 与客户端一致 | 客户端固定 `work_updates`；服务端 PushV2 使用 `Notification.Android.ChannelId=work_updates` |
| Android 13+ 声明并请求 `POST_NOTIFICATIONS` | Manifest 声明 + `MainActivity` 运行时请求；Flutter 只决定时机 |
| 4.x 回调差异：ACCS/FCM 完整回调，其他厂商仅 `onNotificationOpened` | 只依赖 `onNotificationOpened` 做点击；不依赖厂商 `onNotification`/`onMessage`/`onNotificationRemoved` |
| `MessageReceiver` 回调签名 `onNotificationOpened(Context, String, String, Map<String,String>)` | `PandoraMessageReceiver` 使用该签名，从 `extraMap["payload"]` 取点击目标 |
| Manifest receiver 三个 action | 声明 `com.alibaba.sdk.android.push.RECEIVE`、`com.alibaba.push2.action.NOTIFICATION_OPENED`、`com.alibaba.push2.action.NOTIFICATION_REMOVED` |
| 厂商 `third-push` 与所选扩展包统一固定版本；辅助弹窗 + `onNotificationOpened` 处理点击 | 主 SDK/`third-push`/六个厂商扩展固定 4.0.1（文档示例为 4.0.0，版本以 4.0.1 发布说明为准）；`PushPopupActivity` 中转，服务端 `VendorChannelActivity` 指向它 |
| NDK 传递依赖含 `libels.so`、`libjnidispatch.so`，SDK 支持 arm64-v8a/armeabi-v7a/x86/x86_64 | APK 跟随当前 Flutter 的 arm64-v8a/armeabi-v7a/x86_64，每种目标均保留两个 so；SDK 额外架构保持原样 |
| 开启混淆的 release 包验证；`./gradlew :app:dependencies --configuration releaseRuntimeClasspath`、`:app:assembleRelease` | D8/任务 7.2 验证 release 依赖树、混淆与当前 Flutter APK 三种目标 ABI 的两个 so |
| 凭据行/本地 EMAS 凭据文件不得进入计划、报告或 Git | 本计划只写 `EMAS_APP_KEY`、`EMAS_PUSH_ROLE_NAME` 等配置键与注入方式，不读取/复制任何凭据值 |

### D3：Application、Manifest、通知通道与权限

新增 `pandora_actions/android/app/src/main/kotlin/com/pandora/actions/PandoraApplication.kt`：

```kotlin
class PandoraApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        val config = PushInitConfig.Builder()
            .application(this)
            .appKey(BuildConfig.EMAS_APP_KEY)
            .appSecret(BuildConfig.EMAS_APP_SECRET)
            .build()
        PushServiceFactory.init(config)             // 主进程，先于任何 register
        val pushService = PushServiceFactory.getCloudPushService()
        pushService.setLogLevel(if (BuildConfig.DEBUG) CloudPushService.LOG_DEBUG else CloudPushService.LOG_ERROR)
        pushService.setDebug(BuildConfig.DEBUG)      // release 为 false
        createWorkUpdatesChannel()                  // id 必须与服务端一致
        MiPushRegister.register(this, BuildConfig.XIAOMI_APP_ID, BuildConfig.XIAOMI_APP_KEY)
        HuaWeiRegister.register(this)
        HonorRegister.register(this)
        OppoRegister.register(this, BuildConfig.OPPO_APP_KEY, BuildConfig.OPPO_APP_SECRET)
        VivoRegister.register(this)
        MeizuRegister.register(this, BuildConfig.MEIZU_APP_ID, BuildConfig.MEIZU_APP_KEY)
    }
}
```

- 华为、荣耀、vivo 的 AppID 通过 Manifest placeholders 提供给各自 SDK；小米、OPPO、魅族的 AppID/AppKey/Secret 通过 `BuildConfig` 传入注册方法。所有厂商参数均来自部署注入，不写死。

- AppKey/AppSecret 通过 Gradle `buildConfigField` 从 `local.properties`/环境变量注入；**不使用** Manifest 的 `com.alibaba.app.appkey`/`com.alibaba.app.appsecret` 元数据，改用 `PushInitConfig` 代码配置，避免明文落在合并后的 Manifest。`buildFeatures.buildConfig = true`。这两个值属于可分发应用凭证；服务端不持有该客户端 Secret，也不需要长期 AccessKey，而使用 ECS 实例 RAM 角色。
- `PushServiceFactory.init` 必须在自定义 `Application.onCreate()` 主线程调用，且在所有需要接收推送的进程执行；当前 APK 为单进程，初始化放在主进程即可；若后续新增独立推送进程，必须在对应进程重复 init。
- 日志等级在 `init` 之后、`register` 和厂商初始化之前设置：debug 构建使用 `LOG_DEBUG` 且可 `setDebug(true)`；release 使用 `LOG_ERROR` 并关闭 `setDebug`。不把日志等级放在厂商注册之后，不在 release 保留调试检查。
- 通知渠道固定 `work_updates`，名称“工作通知”，`IMPORTANCE_DEFAULT`；PushV2 服务端使用 `PushTask.Notification.Android.ChannelId=work_updates`，与客户端创建值一致。渠道在 `Application` 创建一次，重复创建幂等。
- `POST_NOTIFICATIONS` 继续在 Manifest 声明；Android 13+ 由 `MainActivity` 通过 `registerForActivityResult(RequestPermission())` 请求，Flutter 只决定“何时请求”，不直接弹系统框。
- `AndroidManifest.xml` 的 `application` 改为 `android:name=".PandoraApplication"`；移除旧 WorkManager 的 `FOREGROUND_SERVICE*`/`SystemForegroundService` `tools:node="remove"` 条目（不再依赖 WorkManager）。EMAS AAR 自行合并其服务、权限与组件。
- 新增 `push/PandoraMessageReceiver.kt`：

```xml
<receiver android:name=".push.PandoraMessageReceiver" android:exported="false">
    <intent-filter>
        <action android:name="com.alibaba.sdk.android.push.RECEIVE" />
        <action android:name="com.alibaba.push2.action.NOTIFICATION_OPENED" />
        <action android:name="com.alibaba.push2.action.NOTIFICATION_REMOVED" />
    </intent-filter>
</receiver>
```

- 新增 `push/PushPopupActivity.kt`，继承 `com.alibaba.sdk.android.push.AndroidPopupActivity`，仅作厂商通道点击中转；Manifest：

```xml
<activity
    android:name=".push.PushPopupActivity"
    android:exported="true"
    android:excludeFromRecents="true"
    android:noHistory="true"
    android:theme="@android:style/Theme.Translucent.NoTitleBar">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="agoo" android:host="${applicationId}" android:path="/thirdpush" />
    </intent-filter>
</activity>
```

- 4.x 厂商通道（除 FCM）**只保证 `onNotificationOpened`**，不保证 `onNotification`/`onMessage`/`onNotificationRemoved`。实现使用 `onNotificationOpened(Context, String, String, Map<String, String>)` 签名，从 `extraMap` 读取点击目标；不得依赖“通知到达”回调做业务。
- `applicationId` 必须与 EMAS 控制台登记包名一致；工作区未提交的 Android 改动（含 `namespace`/`applicationId = "com.pandora.actions"`）是用户已确认的实现前提，本计划以该新包方案为基线。实施验收仍以构建 APK 的 applicationId 与 `adb shell pm list packages` 为准，不能只凭源码字符串或控制台占位配置。
- 不新增前台服务、常驻通知、精确闹钟、忽略电池优化；旧 `ic_stat_notification` 与 `res/raw/keep.xml` 的 keep 规则一并删除。

### D4：Flutter 注册、账号绑定、权限与生命周期

新增 `pandora_actions/lib/field/features/notifications/push/`：

| 文件 | 职责 |
| --- | --- |
| `emas_push_gateway.dart` | `EmasPushGateway` 接口 + `MethodChannelEmasPushGateway`；封装 channel 调用与事件流。 |
| `emas_push_coordinator.dart` | 登录/恢复绑定、退出/换号解绑、权限请求/检查、失败重试、清理通知。 |
| `notification_push_taps.dart` | 一次性 payload 槽、账号校验、冷/热启动统一消费。 |

MethodChannel 合同：

- 通道名 `pandora/emas_push`；事件通道 `pandora/emas_push/taps`。
- `registerAndBind({"account": "<userId>"})` → `{"deviceId": "...", "bound": true}`；权限未授予或注册失败时返回错误码，不抛到业务。
- `unbindAndClear()` → 无论 `unbindAccount` 成功或失败，先/始终执行 `NotificationManager.cancelAll()` 并清空待消费 payload；随后尝试解绑远端账号。解绑失败只返回错误并记录 pending unbind 供以后重试，不撤销本次本地清理。
- `requestPermission()` → `bool`；Android < 33 返回当前通知开关状态。
- `notificationsEnabled()` → `bool`。
- `consumePendingTap()` → `String?`；读取并清空原生一次性槽，保证只消费一次。
- 事件通道只发 `String` payload；Flutter engine 未附着时原生保留在 SharedPreferences，Dart 启动后通过 `consumePendingTap` 取。

所有原生调用 SHALL 带超时（注册/绑定/解绑建议 10 秒），超时或异常按失败返回；Dart 不因等待绑定阻塞登录、退出或页面渲染。退出/换号/权限撤销的协调器 SHALL 同时清空 Dart `NotificationPushTaps` 内存 pending 与原生 payload；即使远端 `unbindAccount` 失败，两者也已清理。

生命周期：

1. **登录成功/恢复会话**：仅在标准 OS `notificationsEnabled()` 为真后进入推送注册；按 `sdk_doc` 公开接入步骤，`PushServiceFactory.init` 已在 Application 启动时执行，`register` 在登录后执行，不新增独立隐私同意门槛。未授权且从未请求过 → 请求一次 `POST_NOTIFICATIONS`（应用级标记存 `SecureKeyValueStore`，键 `pandora.emas_push.permission_requested`）；授权后调用 `registerAndBind(userId)`。`register` 按实际推送进程执行，不自定义进程时在主进程执行。
2. **权限拒绝**：不注册、不绑定、不反复弹框、不阻塞业务；保持旧行为“拒绝时不宣称系统通知可达”。系统设置恢复授权后由 resume 自动注册绑定。
3. **前台 resume**：先检查并重试 pending unbind（若有旧账号），成功清理后再检查当前权限/绑定状态；不重复请求权限；已授权但未绑定 → 重试 `registerAndBind`；已撤销但曾绑定 → 清空 Dart `NotificationPushTaps` 内存 pending 并立即执行 `unbindAndClear`（无论解绑成败都先清本地通知/payload），离线失败只记录 pending unbind；失败只结束本轮。
4. **退出**：清空 Dart `NotificationPushTaps` 内存 pending，并立即调用 `unbindAndClear`（无论解绑成败都清本地通知/payload）并记录 pending unbind；在线成功才声称远端解绑；离线/失败不声称成功，旧绑定保留至下一次联网清理；不清理“已请求权限”标记。
5. **换号**：先清空 Dart `NotificationPushTaps` 内存 pending，立即执行本地清理并尝试解绑旧账号、记录 pending unbind；解绑成功后 `registerAndBind(newUserId)`；离线失败时保留 pending unbind，不绑定新账号，也不声称新账号已绑定；下一次 resume/启动先重试旧账号解绑，再绑定当前账号。EMAS 文档明确同一设备绑定新账号会覆盖旧账号，但不在失败时假装完成。
6. **重启**：进程启动重新执行 init/厂商初始化；先重试 pending unbind，再对当前账号做幂等 `bindAccount` 确认；不轮询、不建立基线。

不新增应用内开关、状态说明、页内重试或设置卡片；通知页 UI 不变。`FieldApp` 的 `_syncSessionScope` 用 `EmasPushCoordinator` 替换 `BackgroundNotificationSessionCoordinator`，`_startBackgroundNotifications`/`_backgroundTransition` 改为幂等的 push 绑定调用；`main_field.dart` 删除 `BackgroundNotifications.bootstrapMain()`，改为 `EmasPushBootstrap.initialize()`（读取冷启动 payload 并挂事件监听）。

### D5：通知点击、payload 与既有路由

- 服务端在 `AndroidExtParameters` 写 JSON：

```json
{"payload":"<ownerUserId>:<notificationId>","notificationId":"123","ownerUserId":"42"}
```

- `payload` 是唯一权威；`notificationId`/`ownerUserId` 仅便于排查。格式复用旧 `BackgroundNotificationTapTarget` 的 owner:id 形式，但只接收**新 EMAS receiver** 从系统通知 `extraMap` 传入的 payload；旧 WorkManager/local plugin 的 pending payload 不读取、不恢复。
- `PandoraMessageReceiver.onNotificationOpened(context, title, summary, extraMap)`：读取 `extraMap["payload"]`，写入 `SharedPreferences("pandora_emas_push")` 的 `pending_tap`（覆盖旧值），再以 `FLAG_ACTIVITY_NEW_TASK | FLAG_ACTIVITY_CLEAR_TOP | FLAG_ACTIVITY_SINGLE_TOP` 启动 `MainActivity`。engine 已附着时，`EmasPushBridge.deliverTap(payload)` **只发送事件，不立即清原生槽**；Dart listener 安装并收到事件后才调用 `consumePendingTap()` 读取并清空，确保 listener 尚未安装时 payload 不丢。engine 未附着时同样保留原生槽，等 Dart 启动后 `consumePendingTap()` 读取并清空。
- `MainActivity` 保持 `singleTop`；`onNewIntent` 调用 bridge 投递；`configureFlutterEngine` 建立 MethodChannel。冷启动时 Dart 主动 `consumePendingTap()`（读取后立即清空原生槽），不依赖 Intent 生命周期。
- Dart `NotificationPushTaps`：Flutter bootstrap 安装事件监听后主动调用 `consumePendingTap()` 一次，回收监听安装前已发出/可能丢失的事件；运行时收到事件后调用同一读取确认方法。`consumePendingTap` 由 native 原子读取并清槽，重复启动读取/事件读取最多一个取得 payload；Dart 对同一 payload 只导航一次。读取后 `hold(payload)` 在内存保留；`consume(currentUserId, sessionRestored)` 在 session 未恢复时继续保留，只有匹配账号并成功导航后才清空 Dart pending；恢复后仍无 session、payload 非法或 owner 不符才丢弃。原生槽只在 Dart 确认读取后清空，engine 已附着但 listener 尚未安装时不会丢失。
- 新包切换不迁移旧包槽/payload：新包首次安装只读取自己 `pandora_emas_push` 命名空间；payload 格式始终为 `ownerUserId:notificationId`，详情再取 customerId/targetId。
- `FieldApp` 在 session 恢复和 router ready 后消费；导航前复核当前 `_session` 与 `_router` 仍是同一账号，再 `router.go('/notifications/$id')`；导航成功后才清空 Dart pending。不新增详情页或深链分支。
- 厂商通道点击由 `PushPopupActivity` 中转后统一进入 `onNotificationOpened`；自有通道同样走该回调。若进程被杀，`pending_tap` 在下次 Dart 启动时消费，保证冷启动不丢。
- 已展示的通知无法由服务端可靠撤回；个人删除/失权后用户仍可能点到旧通知。点击后详情请求按现有权限返回 `FORBIDDEN`/不可用，客户端按既有错误处理，不显示旧正文；这是 provider 推送与本地可取消通知的明确差异。

### D6：后端推送合同（事务提交后、按收件人、best-effort）

**公开合同不变**：不新增 Controller、DTO、数据库表/迁移、OpenAPI 字段；客户端不向业务后端注册 deviceId。账号绑定发生在客户端与 EMAS 之间，服务端只按 `ACCOUNT` 目标推送。

新增内部组件（`pandora_server/src/com/pandora/server/services/NotificationModule/`）：

- `NotificationPushPort`：`void push(NotificationPushMessage message)`。
- `NotificationPushMessage`：`notificationId`、`recipientUserId`、`title`、`body`、`payload`；`body` 复用 `NotificationEventType.resultBody(targetName)`，为空时用 `Notification.bodySummary`，与详情 `displayBody` 同一文案来源。
- `NotificationPushScheduler`：在 `NotificationOperations` 的新事件保存后登记 `TransactionSynchronization.afterCommit`；提交后提交到有界 executor（固定 2 线程），逐个收件人调用 port。
- `EmasNotificationPushAdapter`：使用官方 **PushV2** 结构化请求，依赖 `com.aliyun:push20160801:2.1.10`（[PushV2 接入指南](https://help.aliyun.com/zh/document_detail/2986583.html)指定 `com.aliyun:push20160801`，最新版本以[阿里云 SDK 中心](https://api.aliyun.com/api-tools/sdk/Push?version=2016-08-01&language=java-tea&tab=primer-doc)为准；规划时[阿里云 Maven 元数据](https://maven.aliyun.com/repository/public/com/aliyun/push20160801/maven-metadata.xml) latest/release 为 **2.1.10**、lastUpdated 2026-11-23）。使用 `com.aliyun.push20160801.Client`、`PushV2Request`、`PushTask`，endpoint `cloudpush.aliyuncs.com`，region `cn-hangzhou`。
- **凭据：复用 ECS 实例 RAM 角色，不新增长期 AccessKey**。PushV2 SDK 的 `com.aliyun.teaopenapi.models.Config` 已文档化 `credential` 字段与 `setCredential(com.aliyun.credentials.Client)`；`credentials-java` 的 `Client` 有 `Client(AlibabaCloudCredentialsProvider)` 构造器，可直接接收 `EcsRamRoleCredentialProvider`。官方依据：[管理访问凭据（Java SDK）](https://help.aliyun.com/zh/sdk/developer-reference/v2-manage-access-credentials)、[给 ECS 实例授予 RAM 角色](https://help.aliyun.com/zh/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance)；API 签名由 `tea-openapi` 的 [Config javadoc](https://javadoc.io/static/com.aliyun/tea-openapi/0.3.15/com/aliyun/teaopenapi/models/Config.html) 与 `credentials-java` 的 [Client javadoc](https://javadoc.io/static/com.aliyun/credentials-java/1.0.4/com/aliyun/credentials/Client.html) 交叉确认。仓库 OSS 已用 `EcsRamRoleCredentialProvider.Builder` 并依赖其自动刷新；Push 复用同一模式：

```java
EcsRamRoleCredentialProvider provider = EcsRamRoleCredentialProvider.builder()
        .roleName(props.getRoleName())          // PandoraEcs；角色名必须非空
        .connectionTimeout((int) props.getConnectTimeoutMs())
        .readTimeout((int) props.getRequestTimeoutMs())
        .build();
com.aliyun.credentials.Client credential = new com.aliyun.credentials.Client(provider);
com.aliyun.teaopenapi.models.Config config = new com.aliyun.teaopenapi.models.Config()
        .setCredential(credential)
        .setEndpoint(props.getEndpoint())
        .setRegionId(props.getRegionId());
com.aliyun.push20160801.Client client = new com.aliyun.push20160801.Client(config);
```

- **刷新与部署前提**：`EcsRamRoleCredentialProvider` 经 ECS 元数据服务获取实例角色临时凭证并按有效期刷新，`Client` 每次取用最新凭证；不在启动时缓存一组 AK，也不手写刷新线程。运行容器必须能访问 ECS 元数据服务（`100.100.100.200`）且实例已绑定角色（`PandoraEcs`），角色需最小权限 `mpush:PushV2`。元数据不可达、角色未绑定或权限不足时 Push 失败并按 best-effort 记录，**不回退静态 AccessKey**。
- **为什么不用 Push V1**：官方已发布 PushV2 并给出 [Push V1→V2 迁移指南](https://help.aliyun.com/zh/document_detail/2987323.html)，明确 V1 平铺参数、存在历史废弃参数；本计划复核 [PushV2 API](https://help.aliyun.com/zh/document_detail/2986003.html)与 [PushTask](https://help.aliyun.com/zh/document_detail/2979224.html) 后确认，账号目标、Android 通知渠道/厂商 Activity/扩展参数、幂等 token 均有 V2 字段，**没有必须回退 V1 的缺失字段**。因此不使用 V1，也不保留 V1/V2 双实现。
- `NoopNotificationPushAdapter`：`enabled=false` 时**所有 profile（含 prod）**装配 no-op，不执行推送、不获取角色凭证，也不启动失败；`enabled=true` 时只对确定性静态配置（AppKey/role/endpoint 非空及格式）做启动校验，缺失/非法则启动失败。ECS 元数据/角色不可用不在启动阶段失败，按运行时推送失败 best-effort 记录，不静默降级为 Noop 或静态 AK。

推送登记只发生在以下**新建**路径；`request`、`approveImmediately`、`completeImmediately`、`resolve` 等所有调用 `publishTaskEvent` 的入口均按新建事件合同登记，不因入口名称遗漏：

| 方法 | 推送 |
| --- | --- |
| `publishTaskEvent` 新建事件 | 对本次保存的收件人推送 |
| `informational` 新建事件 | 对过滤后实际保存的收件人推送 |
| `requestHandover` 新建事件 | 对本次保存的收件人推送 |
| `replayInsert` / 已存在事件重放 | 不推送 |
| `resolve` 结案 | 通过 `publishTaskEvent` 新建审核结果事件时，按新事件规则对实际收件人推送；结案动作本身不额外推送 |
| `resolveHandover` 结案 | 只更新原交接事件，不创建新结果通知，因此不推送 |
| `CustomerLiaisonService.create`（员工） | 新建 `CUSTOMER_LIAISON_REQUESTED`，对实际保存的创始人收件人推送；创始人免审查不产生事件、不推送 |
| `CustomerLiaisonService.review` | 新建 `CUSTOMER_LIAISON_APPROVED/REJECTED` 结果事件，对实际保存的作者收件人推送；结案请求本身不额外推送 |
| 组织/任务变化的关系刷新 | 不推送（没有新事件） |

**同 PR 接线**：`review-customer-liaison-by-founder` 的三事件必须调用本 change 的通用 `NotificationPushScheduler`/`EmasNotificationPushAdapter`，不新建独立推送路径；两计划实施与归档必须一起完成。该 change 的 delta 负责保留 `CUSTOMER_LIAISON_*` 三枚举，本 change 不删除、不改写这些枚举。

PushV2 请求映射（只使用官方文档已列字段）：

| PushV2 字段 | 值 |
| --- | --- |
| `AppKey` | `pandora.push.emas.app-key` |
| `IdempotentToken` | 顶层字段；`UUID.nameUUIDFromBytes(("pandora-notification:" + id + ":" + user).getBytes(UTF_8))` 生成的 36 位 UUID |
| `PushTask.Target.Type` | `ACCOUNT` |
| `PushTask.Target.Value` | `String.valueOf(recipientUserId)` |
| `PushTask.Target.Platform` | `ANDROID` |
| `PushTask.Notification.Title` | 事件标题 |
| `PushTask.Notification.Body` | 上述统一正文 |
| `PushTask.Notification.Android.ChannelId` | `work_updates` |
| `PushTask.Notification.Android.VendorChannelActivity` | `com.pandora.actions.push.PushPopupActivity` |
| `PushTask.Notification.Android.ExtParameters` | 上述 payload JSON（Jackson 序列化，不手拼） |

等价 JSON 形状（仅示意已文档化字段）：

```json
{
  "AppKey": 123456789,
  "IdempotentToken": "c8016d13-6e76-4b0a-9bda-769383d11787",
  "PushTask": {
    "Target": {"Type": "ACCOUNT", "Value": "42", "Platform": "ANDROID"},
    "Notification": {
      "Title": "任务审核请求",
      "Body": "张三提交了任务审核",
      "Android": {
        "ChannelId": "work_updates",
        "VendorChannelActivity": "com.pandora.actions.push.PushPopupActivity",
        "ExtParameters": "{\"payload\":\"42:123\",\"notificationId\":\"123\",\"ownerUserId\":\"42\"}"
      }
    }
  }
}
```

- **不写 V1 平铺字段**：不使用 `AndroidNotificationChannel`、`AndroidNotifyType`、`AndroidOpenType`、`AndroidActivity`、`AndroidPopupActivity`、`AndroidPopupTitle`、`AndroidPopupBody`、`StoreOffline`。PushV2 中厂商点击中转字段名是 `Notification.Android.VendorChannelActivity`（迁移指南明确由 V1 `AndroidPopupActivity` 改名而来），不是 `AndroidPopupActivity`。
- **点击处理**：点击业务只依赖 SDK 的 `MessageReceiver.onNotificationOpened` 与 `ExtParameters`（客户端从 `extraMap` 读取 `payload`）；`VendorChannelActivity` 只负责厂商通道中转。不依赖 V1 的打开方式字段，也不在 PushV2 中伪造未文档化字段。
- **通知只发通知消息**：设置 `PushTask.Notification`，不设置 `PushTask.Message`；不设置 `PushTask.Action`，使用默认立即推送。仅当业务确需离线保留时再评估 `PushTask.Options.ExpireTime`（官方文档已列），本计划不把它作为默认行为。
- **长度限制**：PushV2 文档明确 Android 通知标题 50 字符、正文 200 字符；服务端沿用现有标题/摘要，不在客户端改写。若现有文案超限，系统通知按 EMAS 规则截断，应用内正文仍完整；该差异不改变通知业务数据。
- **幂等边界**：`IdempotentToken` 只防 API 调用端重试造成的重复推送，15 分钟内同 token 只推一次，**不能防并发调用**；实现不得把幂等 token 当作业务唯一性保证，仍以“只在新事件路径登记”控制重复。
- **失败处理**：每个收件人独立捕获异常；同一异步任务内最多重试 1 次（同 `IdempotentToken`），之后记录 `notificationId`、`recipientUserId`、EMAS `RequestId`/错误码并结束。不进入无限重试队列。
- **事务语义**：`afterCommit` 不参与业务事务；推送失败不回滚任务/评论/通知，不改变已读与处理状态。进程在提交后、发送前崩溃会丢失该次系统提示，属于 best-effort，不新增 outbox/投递表。
- **配置**（`application.yml`，真实值走环境变量）：

```yaml
pandora:
  push:
    emas:
      enabled: ${EMAS_PUSH_ENABLED:false}
      app-key: ${EMAS_PUSH_APP_KEY:}
      credential-mode: ecs_ram_role
      role-name: ${EMAS_PUSH_ROLE_NAME:PandoraEcs}
      endpoint: ${EMAS_PUSH_ENDPOINT:cloudpush.aliyuncs.com}
      region-id: ${EMAS_PUSH_REGION_ID:cn-hangzhou}
      connect-timeout-ms: ${EMAS_PUSH_CONNECT_TIMEOUT_MS:3000}
      request-timeout-ms: ${EMAS_PUSH_REQUEST_TIMEOUT_MS:5000}
```

`application.yml` 与 `application-prod.yml` 都只使用同一占位符 `pandora.push.emas.enabled: ${EMAS_PUSH_ENABLED:false}`；`application-prod.yml` **不得**固定为 `true`。首次部署保持 `EMAS_PUSH_ENABLED=false`（Noop 可启动、不推送），配置齐全后再在部署环境设为 `true`；回滚只需关闭同一变量，即恢复 Noop 并继续服务。`.env.example` 将 `EMAS_PUSH_APP_KEY` 留空并标为部署必填，角色名、Endpoint 和地域采用与 `application.yml` 一致的示例默认值，**不增加 AccessKey ID/Secret**。`application-test.yml` 使用 fake port，不发真实网络。当前 2.1.10 的传递依赖 `tea-openapi 0.3.20` 已由 javadoc 确认提供 `Config.setCredential(com.aliyun.credentials.Client)`，`credentials-java` 的 `Client(AlibabaCloudCredentialsProvider)` 也可接收 `EcsRamRoleCredentialProvider`；因此不把静态 AK 作为备选，也不留该条件为开放决策。

### D7：文件与组件移动、删除清单

**新增（Flutter）**

- `lib/field/features/notifications/push/emas_push_gateway.dart`
- `lib/field/features/notifications/push/emas_push_coordinator.dart`
- `lib/field/features/notifications/push/notification_push_taps.dart`
- `lib/field/features/notifications/push/emas_push_bootstrap.dart`（入口初始化、读取冷启动 payload、挂事件监听）

**新增（Android）**

- `android/app/src/main/kotlin/com/pandora/actions/PandoraApplication.kt`
- `android/app/src/main/kotlin/com/pandora/actions/push/EmasPushBridge.kt`
- `android/app/src/main/kotlin/com/pandora/actions/push/PandoraMessageReceiver.kt`
- `android/app/src/main/kotlin/com/pandora/actions/push/PushPopupActivity.kt`

**新增（后端）**

- `NotificationModule/NotificationPushPort.java`
- `NotificationModule/NotificationPushMessage.java`
- `NotificationModule/NotificationPushScheduler.java`
- `NotificationModule/EmasNotificationPushAdapter.java`
- `NotificationModule/EmasPushProperties.java`
- `NotificationModule/EmasPushConfiguration.java`（`@Profile("!test")` + `@ConditionalOnProperty`）
- `NotificationModule/NoopNotificationPushAdapter.java`（`enabled=false` 时装配）

**删除**

- `pandora_actions/lib/field/features/notifications/background/background_notification_workmanager.dart`
- `.../background_notification_poller.dart`
- `.../background_notification_session.dart`
- `.../background_notification_state_store.dart`
- `pandora_actions/test/field/notifications/background/background_notification_settings_test.dart`
- `.../background_notification_polling_test.dart`
- `.../background_notification_account_test.dart`
- `.../background_test_support.dart`
- `pandora_actions/android/app/src/androidTest/kotlin/com/pandora/actions/WorkManagerNotificationPathTest.kt`
- `pandora_actions/android/app/src/main/res/drawable/ic_stat_notification.xml`（旧通知图标，随 keep 规则一并删除）
- `pandora_actions/android/app/src/main/res/raw/keep.xml`（仅 `tools:keep="@drawable/ic_stat_notification"`，属旧通知图标规则；删除文件）
- `pandora_actions/pubspec.yaml` 中 `workmanager`、`flutter_local_notifications`
- `pandora_actions/android/app/build.gradle.kts` 中 `androidx.work:work-testing` 与 `androidx.work:work-runtime`
- `pandora_actions/android/app/src/main/AndroidManifest.xml` 中 WorkManager FGS `tools:node="remove"` 条目
- 旧 `flutter_local_notifications`/WorkManager 的 pending payload、账号状态键与旧 SharedPreferences 状态：删除代码引用，不读取、不恢复、不迁移；残留键随应用数据清理

**修改**

- `pandora_actions/lib/main_field.dart`、`lib/field/field_app.dart`
- `pandora_actions/lib/field/splash/field_home_preload.dart`（`_Notifications.page` 删除 `conditional` 参数，直接调用原始仓库的全量 `page`；不保留第二实现分支）
- `pandora_actions/lib/field/features/notifications/notification_repository.dart`（移除仅为后台轮询的 `conditional`/`notModified`，保留 `total`）
- `pandora_actions/lib/field/features/notifications/api/notification_api_repository.dart`（固定 `invokeFull`）
- `pandora_actions/test/api_field/notification_api_repository_test.dart`（移除条件分页用例）
- `pandora_actions/test/api_field/backend_api_field_api_test.dart`（移除仅测后台轮询的用例）
- `pandora_actions/android/build.gradle.kts`、`android/app/build.gradle.kts`、`AndroidManifest.xml`、`MainActivity.kt`
- `pandora_server/pom.xml`、`src/resources/application.yml`、`application-prod.yml`、`application-test.yml`、`.env.example`
- `pandora_server/src/com/pandora/server/services/NotificationModule/NotificationOperations.java`

### D8：IEC 与验收边界

| IEC | 内容 |
| --- | --- |
| Input | 登录成功/恢复会话、前台 resume、权限授予/撤销、退出/换号；EMAS `onNotificationOpened` 的 payload；服务端新建通知事件与收件人集合 |
| Effect | 注册/绑定/解绑；服务端提交后按账号推送；系统通知展示；冷/热点击进入既有 `/notifications/:id` |
| Constraint | 无 WorkManager/轮询/本地通知插件；无 FGS/精确闹钟/battery/FCM；无新公开 API/DB/OpenAPI；推送 best-effort、不可撤回；账号不符丢弃 |

`openspec validate` 只校验规格结构；以下证据需在实现阶段单独记录，未执行前不得写成通过：

- 小米、华为、荣耀、OPPO、vivo、魅族真机（或可用厂商模拟器）的离线通知与点击。
- 权限首次拒绝、系统设置恢复、撤销后的解绑/清理。
- 退出/换号后的在线解绑验证；离线退出记录 pending unbind、不声称远端已解绑，下一次联网 resume/启动先重试旧账号解绑再绑定当前账号，且不以本地通知/轮询补偿。
- 后端 after-commit 在回滚时不推送、重放不重复推送。
- release 验收：`./gradlew :app:dependencies --configuration releaseRuntimeClasspath` 与 `./gradlew :app:assembleRelease` 通过；APK 的 arm64-v8a/armeabi-v7a/x86_64 三种 Flutter 目标 ABI 均含 `libels.so`/`libjnidispatch.so`；release 为 `LOG_ERROR` 且关闭 `setDebug`；无 `libs` AAR、无动态版本。
- ZIP 文件表证据：确认主 SDK 4.0.1 与 `els 1.0.0`/`error 1.1.0`/`logger 1.2.0`/`utdid 2.9.0`；确认 `third-push` 与六厂商扩展不在 ZIP 内，厂商包另行从官方 4.x 来源获取。
- 仓库根目录 `sdk_doc` 是官方 4.x 接入指南；未发现独立于它的额外移动推送接入文档，不声称存在或已审阅额外用户文档，接入步骤以 `sdk_doc` 与官方 4.x 指南/厂商子页为准。

### D9：离线注销与锁屏通知内容

- **现有规格依据**：`frontend--field-background-notifications` 的 `系统通知内容与账号生命周期安全` 明确“标题与正文来自服务端通知事件”，锁屏“沿用系统通知渠道和系统隐私默认”，不新增应用内隐私级别；`frontend--field-notification` 要求事件标题/摘要可见。因此默认允许 PushV2 通知携带业务标题/正文。
- **实际行为**：用户离线退出/换号时 `unbindAccount` 无法完成，EMAS 侧旧账号绑定仍在；服务端按 `ACCOUNT` 的 PushV2 仍可能到达该设备，现有事件标题/正文可能在锁屏按系统默认展示，直到下一次联网 resume/启动成功解绑。当前范围不增加后端设备表/API，无法立即从服务端撤销该设备。
- **决定：采用 A**。保留现有事件标题/正文与锁屏系统默认展示；退出/换号立即调用 `unbindAccount` 并本地记录 pending unbind；在线成功完成远端解绑，离线失败不声称已解绑；resume/下一次启动先重试旧账号解绑，再绑定当前账号；不以本地通知或轮询补偿。不新增通用/脱敏文案，不增加服务端设备能力。
- **不扩展后端**：不新增 device 表、注册接口或账户-设备关系；仅客户端 owner 校验、退出/启动重试解绑和 `unbindAndClear` 清理本应用通知，不把该问题扩大为设备追踪工程。

## Risks / Trade-offs

- **best-effort 丢失**：EMAS 故障、设备离线超时、进程在提交后崩溃会丢失系统提示；应用内通知仍在，用户下次打开列表可见。不引入 outbox 是刻意取舍，避免把本次 provider 迁移扩大为投递可靠性工程。
- **无法撤回**：个人删除/失权后已展示的通知无法可靠取消；点击后由详情权限拒绝兜底，旧正文可能短暂留在系统通知栏。
- **厂商差异**：厂商通道只保证点击回调；到达/清除回调不可依赖。需逐厂商验证通知展示、辅助弹窗和点击。
- **账号绑定窗口**：退出/换号时离线导致 `unbindAccount` 失败，旧账号仍可能收到推送；客户端以 owner 校验丢弃跳转，本地记录 pending unbind，并在下一次联网 resume/启动先重试解绑；窗口内现有事件文案仍可能按系统默认展示。按已选 A 接受该联网清理前的窗口，不新增隐私文案或服务端设备能力。
- **配置耦合**：EMAS 控制台包名、AppKey/AppSecret、厂商平台密钥、`VendorChannelActivity` 必须与代码一致；任一不一致会导致注册/厂商通道失败，属于部署配置风险。
- **服务端 SDK 版本**：`com.aliyun:push20160801:2.1.10` 为规划时阿里云 Maven 元数据最新版本；实施时如升级需单独审查 `PushV2Request/PushTask` 字段兼容性，不使用动态版本。
- **厂商范围**：本计划覆盖 EMAS 4.x 官方支持的小米、华为、荣耀、OPPO、vivo、魅族；其中只有小米、荣耀、vivo 的厂商原生版本在 4.0.1 发布说明中被明确列出，华为/OPPO/魅族原生版本由扩展包管理，实施时以解析结果为准。
- **ZIP 基线已确认**：ZIP 仅提供主 SDK 4.0.1 与四个辅助 AAR；`third-push` 和六个厂商扩展均不在 ZIP 内。厂商接入仍按官方 4.x 文档另行提供，不得把 ZIP 当作完整包。仓库根目录 `sdk_doc` 是官方 4.x 接入指南（示例 4.0.0）；未发现独立于它的额外用户文档，不虚构文档内容。

## Deployment prerequisites / Deferred work

1. **厂商部署前提（已决范围）**：覆盖小米、华为、荣耀、OPPO、vivo、魅族；各厂商控制台密钥、回执与真机验证由部署方提供，魅族未配置回执将不下发。不把华为/OPPO/魅族列为是否接入的开放项。
2. **服务端 SDK（已固定）**：`com.aliyun:push20160801:2.1.10` 为当前版本；升级另建变更，本计划不使用动态版本。
3. **投递可靠性（已接受）**：after-commit best-effort，不建 outbox/投递表；若业务要求进程崩溃也不丢，另建可靠性变更。
4. **离线解绑窗口（已选 A）**：接受联网清理前的旧绑定窗口；不新增服务端设备/会话撤销能力。
5. **通知条件 GET（已决定移除）**：删除通知仓储中仅为后台轮询服务的 `conditional`/`notModified`，保留 `BackendApi.invokeConditional` 给其他合法功能；未来通知页若需条件读取，另建普通读取优化。

## Migration / Rollout

- 新包安装：applicationId 改为 `com.pandora.actions`，安装前执行 `adb uninstall com.example.pandora_actions` 并确认旧包已不存在；卸载随旧包清除其 WorkManager/JobScheduler 任务、旧系统通知及本地假数据，再安装新 APK。新包作为独立安装需重新登录，业务数据保持在服务端并按账号读取；新包无 WorkManager 运行时，不读取/迁移旧状态。验收检查新包的包名、任务、通知、重新登录与 EMAS 绑定。
- 服务端先以 `EMAS_PUSH_ENABLED=false` 发布 Noop 版本，部署配置齐全后再把同一变量设为 `true`；客户端与后端可独立发布，不要求同一时刻。
- 回滚：关闭 `EMAS_PUSH_ENABLED` 即停止服务端推送；客户端不回退到轮询。若必须回滚客户端，只能回滚 APK，不恢复已删除的 WorkManager 代码。
