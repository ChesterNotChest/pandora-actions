# Proposal

## Why

员工端目前只有请求式应用内通知，离开 APP 后没有系统提醒。用户已确认 Q2：接受约 15 分钟检查及省电延迟，只要求符合主流 Android 方案；因此本变更选择标准 WorkManager 周期任务（约 15 分钟、网络可用）加本地系统通知，不使用前台服务、常驻通知、精确闹钟、忽略电池优化、FCM 或新的服务端推流。目标仍是后台检查和新通知提醒，但不承诺实时；Force-stop、Doze 和厂商策略造成的延迟或暂停是正常结果。

## What Changes

- 在既有员工端加入一个唯一 WorkManager 周期任务，约 15 分钟、`CONNECTED` 约束；仅 Android 初始化，注册 `inputData` 带现有 `apiBaseUrl` 字符串，worker 解析后复用现有 `BackendApi`/`AuthRepository`/`FieldApi`/C 条件 GET，不依赖 UI `RuntimeHandle`、不新建第二 HTTP 或通知模型。
- 后台只读 `SecureSessionStore.field`；刷新后的 `AuthSession` 只在内存维护，不写/清前台凭据。业务 401 允许一次正常 refresh 后新建 `NotificationApiRepository` 重试；只有 refresh 明确 401 才停止本能力，TLS 不登出；发布前复核 owner 与 enableGeneration。
- Android 登录成功或恢复会话后自动启动，长期存在；不提供开关、页面状态说明、页内重试或设置卡片，通知页界面保持不变。未登录不运行；只请求标准 OS `POST_NOTIFICATIONS` 权限，拒绝不阻塞业务、不反复弹框，前台 resume 检查权限，恢复授权自动启用、撤销后清理。首次授权后普通完整 GET 建立基线，成功才注册唯一周期任务；已有基线跨重启复用，网络失败等待下次 resume 重试，不忙等待。此后仅提醒新出现、当前有效且未读通知；完整分页后才收敛，单页缺失/部分失败不当作删除，预算耗尽用 scan/verify 游标跨轮推进。
- 本地通知使用标准 `flutter_local_notifications`：固定渠道、小图标、`POST_NOTIFICATIONS` 权限；冷启动保留 launch payload，等现有 session 恢复和 router ready 后校验 owner 并消费一次，热启动走同一链，进入既有 `/notifications/:id` 路由。
- 退出、换号或权限撤销时取消唯一任务、清理本应用通知与账号命名空间状态；权限恢复后由前台 resume 自动重新启用；不新增任何前端入口、开关或设置页；无产品选项/过滤器/数据库/检查脚本/部署/运维改造。
- 仅规划，不写实现、不提交、不推送、不修改主规格、`QUESTIONS.md` 或 `pubspec.lock`。

## Capabilities

### New Capabilities

- `frontend--field-background-notifications`: 员工端 WorkManager 周期检查、基线/分页收敛、本地系统通知、账号生命周期和会话边界。

### Modified Capabilities

- 无。现有请求式通知、通知页和首页未读数合同保持不变。

## Impact

- 依赖：`workmanager: ^0.10.10`、`flutter_local_notifications: ^23.0.4`（当前 Flutter 3.47.5 满足插件要求）；实施时更新 `pubspec.yaml`，本轮不改 `pubspec.lock`。
- Android：`AndroidManifest.xml` 的通知权限/插件条目、`build.gradle.kts` desugaring、`ic_stat_notification` 小图标；`main_field.dart` 初始化 WorkManager；不新增前台服务或常驻通知。
- Flutter：登录/恢复会话与前台 resume 的后台生命周期接线、后台 poller/state/session/WorkManager 桥接，通知仓储与 API 适配器的 `total`/`notModified`/`conditional` 扩展；点击复用既有 `/notifications/:id` 路由；通知页 UI 不新增内容。
- 测试：Dart 自动生命周期/轮询/分页/账号/点击测试，Android WorkManager 唯一任务/约束/取消/权限/冷热启动/Force-stop 的 adb 设备检查（未执行前不记为通过）。
- 不涉及：FGS/常驻通知/精确闹钟/忽略电池优化/FCM/新推流/新数据库/前端开关或设置入口/部署运维。
