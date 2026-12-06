# Plan Review

## Review Record

- Change: add-android-background-notifications
- Reviewer: 独立审查代理（本轮仅复核 test-plan 映射维护）
- Access: 只读 test-plan.md；仅写本 review.md；未全库审查、未自行执行测试、未提交或归档。
- Reviewed plan: test-plan.md 的路径、Coverage note、Kotlin 占位删除、checkbox 重算和宿主 adb 映射；对照既有 spec/design 审查边界。
- Invalidation scope: Scenario、Assertion scope、测试路径或映射范围变化需重审。
- Scope limit: 仅核对映射修订；不审查已有实现或测试代码，不要求计划记录运行结果，也不新增实施要求。

## Findings

### 复核结果

- **Android 路径已修正**：Kotlin 映射统一使用 `pandora_actions/android/app/src/androidTest/kotlin/...`，未再出现旧的 `android/app/...` 路径。
- **占位与系统行为映射已收敛**：test-plan 中已无 `Assume` 占位引用；权限拒绝/撤销恢复、Force-stop、前台恢复、冷启动等系统级行为由宿主 adb 检查承接，未再使用 Kotlin 占位方法。test-plan 中保留的插件测试映射覆盖注册参数、`inputData` 和 Manifest。
- **mapping-only 语义正确**：表头明确执行结果保留在测试日志；Coverage note 不再记录“未执行”状态，计划中也未写入 139 项回归、analyze 或原生重跑的执行结果。checkbox 已按现有映射重算；本轮不将其解释为设备/原生测试已通过的运行日志。
- **范围未漂移**：Scenario、Assertion scope、业务设计和产品范围未变化；新增/保留的映射仍对应原通知能力、分页去重、账号生命周期、权限和点击约束，没有新增功能或额外实施要求。
- **宿主检查覆盖一致**：权限、撤销恢复、Force-stop 重新打开等已由计划中的 adb 检查承接；对应检查项已建立映射，但不把原生测试正在重跑的状态写进计划或写成已通过。
- **无阻断项**：本轮修订属于测试映射维护，未引入需求、设计或范围不一致。

## Verdict

VERDICT: APPROVE

## PR #126 修改意见复核（2026-12-06）

- 原审核：LinSui-dev 对 `aa6e42cf` 的两项 Request changes（审核编号 `6210921550`）。本节记录实施修正，前面的 APPROVE 仍对应原计划映射审查。
- 对接基线：`726e12f8` 已合并 dev `e4a21c5f`，保留 PR #125 客户对接记录、V63 迁移及其契约。
- 服务端修正提交：`d53c2d00`。父代理逐项核对控制器、过滤器、真实 HTTP 测试、两份 OpenAPI 及客户端生成结果。

### 条件请求

- 仅 `GET /api/notifications` 在完成认证、当前权限过滤和分页后，对实际响应正文计算 ETag。同一表示返回无正文 304；读态、处理状态和当前可见集合变化返回 200 与新 ETag。非成功响应保留原状态，不进入 304 匹配。
- 响应设置 `Cache-Control: private, no-cache`，追加 `Vary: Authorization`；ETag 比较覆盖精确值、弱标签列表和 `*`。没有新增接口、资格表或缓存数据库。
- 两份 OpenAPI 来自实际服务导出，新增范围仅为通知列表 200 响应头及无正文 304；ETag 头声明为 string。按既有键序归一化后实际重新生成，生成客户端与原提交内容一致。
- 真实 MySQL/HTTP：新增条件请求 5 项与既有通知 API 9 项，共 14 项通过、0 跳过。最终响应头调整后复跑新增 5 项及 OpenAPI 契约 1 项，6 项通过、0 跳过。记录：`.cache/pr126-backend-tests.log`、`.cache/pr126-backend-final-tests.log`。
- 真实契约导出、生成客户端及全工作区 `flutter analyze --no-pub` 通过；通知 API Dart 定向测试 12 项通过。记录：`.cache/pr126-contract-export.log`、`.cache/pr126-generate-clients.log`、`.cache/pr126-dart-api-test.log`。本轮临时 MySQL 容器已停止。

### Android 验收

- 首先将缺少逐场景设备证据的 tasks 3.1、3.2、5.1、6.1 恢复未勾选；补测后 3.1、3.2 按实际证据完成，5.1、6.1 保持待验证。
- 当前同步源码的 Dart 定向回归 131 项通过，记录：`.cache/pr126-android-targeted-tests.log`。
- 生产入口 `lib/main_field.dart` 的 dev debug APK 构建成功，文件为 `.cache/pr126-main-field-debug.apk`，SHA256 为 `F937BFD4989BA7A7BDB5B471C3B898FCC9683B333BE546AD05C979B882DE464E`。构建基线 `726e12f8`；父代理逐文件比较 431 个运行时输入与 `d53c2d00`，内容一致，锁文件版本和包哈希未变。本机构建使用原 Gradle 9.3.1、AGP 9.1.0、compileSdk 37，仅以构建参数关闭跨盘 Kotlin 增量缓存。日志：`.cache/pr126-android-apk-build-clean.log`。
- 设备为 `emulator-5554` / `Pandora_API_36`，Android 16、API 36，fingerprint 为 `Android/sdk_phone64_x86_64/emu64x:16/BE2A.250530.026.D1/13818094:userdebug/test-keys`。生产入口 APK 未登录启动停留登录页，无本应用活动 Job 和通知，见 `.cache/pr126-device-main.log`。
- WorkManager 插件 instrumentation 本次在该模拟器执行，`OK (4 tests)`、退出码 0，覆盖唯一任务 15 分钟/CONNECTED、inputData、未启用不注册和 Manifest 限制，见 `.cache/pr126-instrumentation.log`。使用既有测试 APK（SHA256 `2C9A34210AEF4E5B83C28554F99978CD14B01BCC74100AB74F3D0DBEB352C814`），父代理核实其测试源码自 `4f163915` 至 `d53c2d00` 无差异；本轮测试 APK 重新构建未成功。
- 设备交互使用单独夹具 APK（SHA256 `45FBFF85E3DA8F7BABF9B5ACE9F89C2D827D979AB6A944B6E56CC533193DC31A`）。会话和通知列表为测试输入；FieldApp、后台协调器、WorkManager、系统通知及路由使用当前产品源码。该夹具覆盖系统交互，真实服务端条件请求由前述 MySQL/HTTP 测试覆盖。
- 已核验注册：`adb -s emulator-5554 shell dumpsys jobscheduler` 出现本应用的 `SystemJobService`，带 CONNECTIVITY 约束；`dumpsys notification --noredact` 出现 `work_updates` 渠道、id 501 的通知，见 `.cache/pr126-device-fixture.log`。
- 已核验热点击，以及 `KEYCODE_HOME`、`am kill com.example.pandora_actions` 后的冷点击：进程结束时通知仍在，点击后 MainActivity 恢复并显示既有通知详情。父代理核对热、冷两次详情截图及 `.cache/pr126-device-cold-click.log`。
- 已核验 `am force-stop` 后无活动 Job、重开恢复注册；HOME 后 `pm revoke ... POST_NOTIFICATIONS` 显示 `granted=false`，回前台后任务和通知清理；`pm grant` 后回前台恢复注册；退出后任务和通知清理。父代理核对 `.cache/pr126-device-scenarios.log`、`pr126-device-permission2.log`、`pr126-device-logout.log`。
- 待验证项目：首次通知权限弹框的拒绝交互、设备级账号切换、Doze。当前 AVD 的 `dumpsys deviceidle force-idle` 返回 `Unable to go deep idle; not enabled`；这些项目保留在 tasks 5.1、6.1，不记为通过。
- 本轮已达到原审核要求的 APK 可构建、设备实际注册及通知点击门槛；两项修改意见的修正内容可提交原 PR 复审。
