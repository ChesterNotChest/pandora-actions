# Proposal

## Why

员工端当前的后台通知是归档变更 `2026-12-05-add-android-background-notifications` 引入的本地机制：唯一 WorkManager 约 15 分钟周期任务、账号基线/分页扫描/复核、`flutter_local_notifications` 本地系统通知和冷热启动 payload。该机制能在无推流的前提下提醒新通知，但依赖轮询与本地派生通知，存在固有延迟，也无法复用厂商系统通道。

用户目标已明确：**完全移除旧的原生/后台通知机制，改由阿里云 EMAS 移动推送提供系统通知**；中国大陆 Android 使用 EMAS 厂商通道；既有业务通知语义、通知列表/详情/已读/处理能力和目标页面跳转保持不变。

本计划以当前官方文档和仓库根目录的 ZIP 文件表为基线；ZIP 是 4.0.1 的本地输入基线，不是完整厂商集成包，也不替代官方接入指南：

- [Android SDK 4.0.1 发布说明](https://help.aliyun.com/zh/document_detail/434659.html)，更新于 2026-11-13，SDK 更新于 2026-11-12；其中小米 7.12.4、荣耀 10.0.31.302、vivo 4.1.7.0。
- [Android SDK 接入（4.x）](https://help.aliyun.com/zh/document_detail/3174361.html)，当前 4.x 接入指南：Maven 依赖、初始化/注册、通知通道、`MessageReceiver`、厂商通道与辅助弹窗。
- [厂商通道集成](https://help.aliyun.com/zh/document_detail/434676.html)及小米/华为/荣耀/OPPO/vivo/魅族子页，以及[辅助弹窗接入（4.x）](https://help.aliyun.com/zh/document_detail/3174372.html)。
- [Android SDK 4.x 升级指南](https://help.aliyun.com/zh/document_detail/3035053.html)：4.x 账号绑定、厂商点击统一到 `onNotificationOpened`、厂商通道仅支持点击回调等差异。
- [账号管理接口（4.x）](https://help.aliyun.com/zh/document_detail/3174364.html)：`bindAccount` / `unbindAccount`，一设备一账号、一账号多设备。
- [PushV2 接口接入指南](https://help.aliyun.com/zh/document_detail/2986583.html)、[PushV2 API](https://help.aliyun.com/zh/document_detail/2986003.html)、[PushTask](https://help.aliyun.com/zh/document_detail/2979224.html) 与 [Push V1→V2 迁移指南](https://help.aliyun.com/zh/document_detail/2987323.html)：服务端采用结构化 PushV2，不使用 V1 平铺参数。
- 仓库根目录 `sdk_doc`：官方 Android SDK 4.x 接入指南（正文示例以 4.0.0 为基线），用于客户端接入步骤逐条对齐；实际版本仍按 4.0.1 发布说明固定。该文档可能含凭据行，本计划不读取、不复制、不写入任何凭据值，仅引用其公开接入步骤。

**输入基线**：`E:\AI\pandora-actions\OneSDK-2026-12-11-10-24-33.zip` 已存在。按用户已读取的 ZIP 文件表，仅含 5 个 AAR：`alicloud-android-push-4.0.1`、`alicloud-android-els-1.0.0`、`alicloud-android-error-1.1.0`、`alicloud-android-logger-1.2.0`、`alicloud-android-utdid-2.9.0`；**不含** `alicloud-android-third-push` 或小米/华为/荣耀/OPPO/vivo/魅族厂商扩展 AAR。因此：主 SDK 与四个辅助 AAR 的版本只作输入/核对基线；实际实现仅通过 Maven 4.0.1 及官方传递依赖，不把 AAR 放入 `libs`；厂商公共组件和六个厂商扩展按官方 4.x 接入文档另行提供，不能声称 ZIP 已含六厂商。`sdk_doc` 与 ZIP 可能含凭据行或本地 EMAS 凭据文件，本计划不读取、不复制、不写入任何凭据值，只写配置键与注入方式。仓库内未发现独立于 `sdk_doc` 的移动推送接入文档；官方接入指南与 `sdk_doc` 仅作为公开步骤来源，不虚构额外用户文档。EMAS 4.0.1 与 PushV2 仍在维护，不因旧版 OneSDK/3.x 资料提出 provider 迁移或回退 Push V1。

## What Changes

- **客户端注册与账号生命周期迁到 EMAS**：Android 自定义 `Application` 完成 `PushServiceFactory.init` 和厂商通道初始化；登录成功/恢复会话后，在通知权限可用时调用 `register` 并 `bindAccount(当前用户 id)`；退出/换号立即调用 `unbindAccount`、清理本应用通知并在本地记录 pending unbind；在线成功才声称远端解绑，离线失败不声称成功，旧绑定在下一次联网清理前仍可能收到现有事件文案；resume/下一次启动先重试旧账号解绑，再绑定当前账号，不以本地通知/轮询补偿。采用 A：保留现有事件标题/正文与锁屏系统默认展示，不新增通用文案或服务端设备能力。
- **系统通知改由服务端触发 EMAS PushV2**：后端在通知事件与收件关系事务**提交后**，按实际收件人逐个调用 EMAS PushV2（`PushTask.Target.Type=ACCOUNT`），标题/正文复用现有事件文案，通过 `Notification.Android.ExtParameters` 附加 `payload=<ownerUserId>:<notificationId>`；推送失败只记录日志，不回滚业务、不重试循环、不建立投递表。
- **点击复用既有通知详情**：原生 `MessageReceiver.onNotificationOpened` 把 payload 存入一次性待消费槽并唤醒/复用 `MainActivity`；Flutter 侧等待 session 恢复和 router ready 后校验账号，进入既有 `/notifications/:id`。冷启动、热启动、进程被杀后点击走同一条链，不新增页面或导航分支。
- **中国大陆厂商通道**：接入 EMAS 4.0.1 主 SDK、厂商公共组件及小米/华为/荣耀/OPPO/vivo/魅族扩展包；配置各厂商初始化/元数据与 `PushPopupActivity` 辅助弹窗；服务端 PushV2 使用 `Notification.Android.ChannelId` 和 `Notification.Android.VendorChannelActivity`。覆盖 EMAS 官方支持的大陆厂商集合；只有小米、荣耀、vivo 的厂商原生版本在 4.0.1 发布说明中明确列出，其余不写未经确认的版本号。
- **完全删除旧机制**：移除 WorkManager 周期任务、后台 poller/state/session、`flutter_local_notifications`、通知基线/分页 scan/verify、本地通知发布/取消、相关测试与 Android instrumentation；不保留轮询回退、`androidx.work` 运行时、开关或双写。新包安装前卸载旧包 `com.example.pandora_actions`，随旧包清除旧任务、旧通知与本地假数据；新包 `com.pandora.actions` 作为独立安装需重新登录，业务数据保持在服务端按账号读取，新代码不读取/迁移旧状态。
- **保留既有业务语义与 UX**：通知事件、收件人计算、已读/未读、待处理/结果、个人删除、权限校验、通知列表/详情/目标入口均不变；仍只请求标准 `POST_NOTIFICATIONS`，不新增应用内开关、状态说明或设置页；通知页界面不变。
- **规划状态**：本文件是待实施计划，不写实现代码；实施阶段删除 `workmanager`/`flutter_local_notifications` 时必须执行 `flutter pub get` 让 `pubspec.lock` 自然更新，并断言 lock 不再包含旧依赖。提交/推送/PR 按用户授权执行，不属于规划内容。

## Capabilities

### New Capabilities

无。变更落在既有通知能力内，不新增并列通知模型或第二套查询。

### Modified Capabilities

- `frontend--field-background-notifications`：从“WorkManager 轮询 + 本地通知”整体替换为“EMAS 注册/账号绑定 + provider 推送 + 点击进入既有详情”；删除基线、分页收敛和周期任务要求。
- `frontend--field-notification`：明确通知列表仍以请求式接口为唯一数据源；EMAS 推送只是系统到达提示和进入详情的入口，不携带列表正文，不另建查询旁路。
- `backend--notification`：应用内事件/收件关系仍是权威；新增“新建通知事件在事务提交后尽力推送”的内部合同，公开 API、DTO、数据库与 OpenAPI 不变。

## Impact

- **Android 依赖/构建**：`pandora_actions/android/build.gradle.kts` 的 `allprojects.repositories` 保留 `google()`/`mavenCentral()` 并增加阿里云、荣耀与华为 Maven 仓库；`android/app/build.gradle.kts` 以 ZIP 的 `alicloud-android-push:4.0.1`、`els:1.0.0`、`error:1.1.0`、`logger:1.2.0`、`utdid:2.9.0` 仅作输入/版本基线，实际只通过 Maven 引入 4.0.1 及传递依赖，不把 AAR 放入 `libs`、不使用 `implementation(files(...))`；并另行增加 `alicloud-android-third-push:4.0.1` 与小米/华为/荣耀/OPPO/vivo/魅族扩展包，ZIP 不提供这些厂商包。移除 WorkManager 测试与运行时依赖；启用 `buildConfig` 注入 EMAS/厂商参数（经 `PushInitConfig` 使用，不写 Manifest 明文）。
- **Android 组件**：新增 `PandoraApplication.kt`、`push/PandoraMessageReceiver.kt`、`push/PushPopupActivity.kt`、`push/EmasPushBridge.kt`；`MainActivity.kt` 接入 MethodChannel/Intent；`AndroidManifest.xml` 增加 Application、Receiver、PopupActivity、华为/荣耀/vivo 厂商元数据、通知渠道相关配置，移除 WorkManager 的 FGS 移除声明。
- **Flutter**：`main_field.dart` 改为初始化 push 桥并读取冷启动 payload；`field_app.dart` 用 EMAS 协调器替换后台协调器；新增 `notifications/push/` 下 gateway、coordinator、taps；删除 `notifications/background/` 全部文件；移除通知仓储中仅为后台轮询服务的 `conditional`/`notModified` 分支。
- **后端**：`pandora_server/pom.xml` 增加官方 PushV2 Java SDK `com.aliyun:push20160801:2.1.10`；新增 `NotificationModule` 下的 push port/scheduler/message/EMAS adapter；`NotificationOperations` 只在新事件创建路径登记 after-commit 推送；`application.yml`/profile 与 `.env.example` 增加 EMAS AppKey、ECS RAM 角色配置。凭据复用 ECS 实例角色，不新增长期 AccessKey。无数据库迁移、无 Controller/DTO/OpenAPI 变更。
- **后端配置现状与实施差异**：当前 `pandora_server/src/resources/application.yml` 与 `application-prod.yml` **没有 `pandora.push.emas.enabled` 键**；文件中出现的 `enabled: true` 分别是 `spring.flyway.enabled`（application.yml）与 `pandora.holiday.remote.enabled`（application-prod.yml），不是 EMAS，不能当作已目标化。实施时必须在两个文件都新增/统一为 `pandora.push.emas.enabled: ${EMAS_PUSH_ENABLED:false}`，`application-prod.yml` 不得保留 `true` 硬编码，并由同一环境变量控制启用/回滚。
- **测试**：删除 4 个后台通知 Dart 测试文件及 `WorkManagerNotificationPathTest.kt`；新增 push 生命周期、点击、Manifest/组件与后端 after-commit/payload 映射测试；设备项使用真机或厂商模拟器验证，未执行前不记为通过。
- **运维/配置**：EMAS 控制台 AppKey/AppSecret、厂商平台 AppID/AppKey/Secret 与辅助弹窗 Activity 由部署方配置；客户端 AppSecret 属可分发应用凭证。服务端不配置 AccessKey ID/Secret，使用 ECS 实例 RAM 角色（如 `PandoraEcs`）及最小权限 `mpush:PushV2`；容器需能访问 ECS 元数据服务。
- **不涉及**：新的通知类型、通知内容/收件人规则、已读/处理语义、通知页 UI、数据库表、公开 API、推送统计/回执运营看板、iOS、Web、后台静默数据同步。
