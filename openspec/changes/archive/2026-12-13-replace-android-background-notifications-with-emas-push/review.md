# Plan Review

## Review Record

- Change: replace-android-background-notifications-with-emas-push
- Reviewer: 独立最终复审（只读；仅写 review.md）
- Access: read-only; this file is the only write
- Reviewed increment: PR #133 的 package 迁移验收、热点击 listener race、payload/详情定位一致性；同 PR `review-customer-liaison-by-founder` 的对应修改；Java locator 合法性与新增测试映射；另核对已归档的 PR #130（import-customers-from-excel）的收尾记录。
- Verification basis: 有界读取本 change 与 liaison change 的 design/proposal/tasks/test-plan/spec 相关段落，以及归档 `2026-12-11-import-customers-from-excel/review.md`、`tasks.md`；未全仓重查、未重跑 strict/diff、未执行实现或测试；未读取凭据文件。
- Final checks:
  1. **package 迁移：通过。** `design.md:455`、`specs/frontend--field-background-notifications/spec.md:125-128`、`tasks.md:53-54`（7.4/7.5）、`test-plan.md:183-187` 已一致覆盖：旧包已登录且周期轮询已注册 → 卸载旧包并确认包/JobScheduler/旧通知消失、本地假数据随旧包丢弃 → 独立安装 `com.pandora.actions` → 必须重新登录 → 服务端按账号保留并恢复业务数据 → 仅 EMAS 绑定，不读取/迁移旧状态。
  2. **listener race：通过。** `design.md:238-240`、`specs/frontend--field-background-notifications/spec.md:84`、`tasks.md:30`（4.3/4.4）、`test-plan.md:140-151` 已明确：`onNotificationOpened` 先持久写槽；`deliverTap` 只发事件、不直接清槽；bootstrap 安装 listener 后主动 `consumePendingTap` 一次回收监听前事件；EventChannel 后续事件走同一原子读取确认；native 仅在 Dart ack 后清槽；Dart 只导航一次。`test-plan.md:163` 的重复点击断言已改为“bridge 只投递事件、ack 前槽保持可取、ack 后清空且只导航一次”，不再残留 emit 即清空。
  3. **payload 与详情定位：通过。** EMAS 的 `design.md:234/237/241`、`proposal.md:24`、`spec.md:84`、`test-plan.md:80/83` 与 liaison 的 `proposal.md:35`、`tasks.md:49`（6.3）、`test-plan.md:490/493/494` 一致：payload 固定 `ownerUserId:notificationId`；冷/热先校验账号，再打开既有通知详情；Detail 重取 `customerId` 与 `targetId(liaisonId)`，用单条接口定位；owner 不符丢弃且不导航。liaison test-plan 已列 `notification_push_tap_test.dart::客户对接通知owner不符丢弃不导航`，覆盖 owner mismatch。
  4. **跨 change 交接：通过。** liaison `proposal.md` 最后一句已明确“不新建独立通知推送 infra，三事件接入同 PR 的 EMAS 通用 after-commit 调度”，与本 change D6 一致，无冲突。
  5. **Java locator/测试映射：通过。** 本 change test-plan 的 `.java::` 方法名均以合法标识符开头；13 事件 locator 为 `allThirteenNewEventsPushToSavedRecipients`；热点击、迁移等新增项均以 `[ ]` 标记为计划新增，并有对应 tasks/Coverage note，未冒充既有测试。
- PR #130 archive check（供主代理核对，不影响本 change verdict）：
  - `openspec/changes/archive/2026-12-11-import-customers-from-excel/review.md` 最终节结论为 **LGTM**，记录 PR #130 已 APPROVE 并合入 dev（`a5a5d057`）；Jenkins #149 后端 2,247 条、0 失败/0 错误、4 跳过，CustomerImport 与审计目标测试通过；主规格同步与严格校验通过，APK 已构建，任务完成并可归档。
  - 同 change `tasks.md` 全部任务已勾选 `[x]`，完成证据与最终节记录一致；归档记录闭合。历史 `REQUEST_CHANGES` 节保留为走审过程记录，已被后续 LGTM/归档结论覆盖。
- Invalidation scope: 任何 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope、payload/账号校验或迁移语义的改动均使本结论失效。
- Scope limit: planning review for this change；PR #130 仅作归档闭合说明，不修改其 change；实现、任务完成、测试执行与 archive readiness 不在本次结论内。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

## Follow-up Review Record（2026-12-13，PR #137 正式审查）

- Trigger: GitHub 正式审核 `LinSui-dev` 对 `5542b1cf` 给出 `CHANGES_REQUESTED`（2026-12-13T04:52:00Z），提出两个 P1；本节保留上面的历史 Review Record / APPROVE，不把旧结论复用于本轮增量。
- Access: 只读核对 PR #137 正式审核正文与两个 P1 涉及的 `field_app.dart`、`emas_push_coordinator.dart`、`EmasPushBridge.kt`、现有测试与 change 文档；本轮按用户授权修改本 change 的实现与测试，不提交、不推送、不评论 PR、不部署。
- P1-1（换号/恢复未统一排队，重复 start 覆盖在途 Future）：**已修复，待复审。**
  - `field_app.dart` 新增 `_enqueuePushOperation`，登录、前台 resume、退出、换号都在同一 `_pushTransition` 队列中**入队后**执行；旧账号 `stop()` 不再在入队前提前调用，B 的 start/resume 排在 A 的 stop 之后。
  - `emas_push_coordinator.dart` 的 `start()` 先登记并由并发调用复用同一个在途 Future；`stop()` 等待该真实 Future，不再被“忙碌即返回”的空 Future 覆盖。
  - 回归：`field_push_transition_test.dart::A解绑未完成时B登录并resume不提前绑定B` 断言 A 的 `unbind:start` 后、gate 完成前不出现 B 的 bind，gate 完成后首个 B bind 晚于最后一个 `unbind:end` 且最终绑定为 B；`emas_push_settings_test.dart::重复start复用实际在途绑定且stop等待真实bind结束` 断言重复 start 返回同一 Future、bind 未完成时 stop 不结束。
- P1-2（原生 register 超时/退出/换号后晚回调仍可 bind 旧账号）：**已修复，待复审。**
  - 新增 `PushBindingGuard.kt`：单调 generation 表示最新意图；register 成功仅在 generation/desired 仍匹配时进入 bind；timeout 作废当前 generation 并清空 desired；已发出的 bind/unbind 迟到成功后按当前 desired 重放（B 已登录则重绑 B，已退出则重解绑），修正操作沿用同一 generation 避免自我作废/无限重试。
  - `EmasPushBridge.kt` 接入 guard；SDK register/bind/unbind 回调统一派发主线程，与 MethodChannel/timeout 串行；bind/unbind 成功回调先确认 token 仍有效再回复，旧 A 不会假成功并跳过 reconcile；register→bind 沿用同一 generation，不替换 timeout action，避免替换窗口用旧 token 失效；失效分支快速回 `superseded`。
  - 回归：`PushBindingGuardTest.kt` 9/9 通过，覆盖 register timeout、换号、已发出 bind 迟到成功、stop 后迟到成功、旧 unbind 晚完成重绑 B、timeout 不得作废新操作、修正不自我作废。
- 定向执行（2026-12-13）：
  - `flutter test test/field/notifications/push/emas_push_settings_test.dart test/field/notifications/push/field_push_transition_test.dart` → 29/29 passed；随后加入 `emas_push_gateway_test.dart`、`notification_push_tap_test.dart` 四个推送定向文件 → 50/50 passed。
  - `flutter test test/field/navigation/field_session_isolation_test.dart` → 1/1 passed（FieldApp 会话切换回归）。
  - `dart analyze` 上述两个测试与三个实现文件 → No issues found。
  - `gradle :app:testDebugUnitTest --tests "com.pandora.actions.push.PushBindingGuardTest"` → BUILD SUCCESSFUL；结果 XML `tests="9" failures="0" errors="0"`。
  - `git diff --check` 通过；未重跑全量 Flutter/后端/真实设备测试。
- 未完成/边界：
  - 两个 P1 的时序属于静态发现，当前以 Flutter 假网关 + 原生纯状态机回归证明；**未在真实 EMAS SDK/设备上复现** timeout、退出、换号交错，未执行 connectedAndroidTest。
  - APK ABI 仍为历史记录的 `arm64-v8a`/`armeabi-v7a`/`x86_64` 三种，design 写四种；本轮只报告，不修改 ABI/构建需求，待确认最终支持范围。
  - 六厂商离线通知、生产 ECS 联调、真实控制台绑定/解绑仍未验证；PR 未提交/推送，等待复审。

VERDICT（本轮增量）: PENDING RE-REVIEW（上面的历史 APPROVE 仅覆盖此前增量；修复者不自行批准）

## 2026-12-13 主代理验收 P1 修复

- Reviewer: Codex。
- P1-1 已闭合：登录、恢复、退出及换号共用队列；重复 start 复用真实在途 Future。核对了 A 解绑未完成、B 登录并恢复前台的回归及最终绑定顺序。
- P1-2 已闭合：SDK 回调、MethodChannel 和超时在主线程串行；register 与 bind 沿用同一代际；成功回调先判断有效性，失效的 bind/unbind 成功按最新账号或退出状态修正。验收发现的先回复后判断、register/bind 切换超时窗口已一并修正。
- 验证：推送定向 Flutter 50 项及会话隔离 1 项通过；Kotlin 9 项通过，桥接代码 compileDebugKotlin 通过；相关 Dart analysis、change strict validate 与 git diff --check 通过。Kotlin 使用本机缓存 Gradle 9.5.1 离线执行。
- 本轮两个 P1 修复验收通过，提交原 PR 供复审。厂商设备、上线联调继续按现有待办推进，change 保持进行中；APK ABI 范围已由下方用户决策闭合。

VERDICT: APPROVE（本轮 P1 修复）

## 2026-12-13 用户确认 APK 架构范围

- 用户确认：超出当前 Flutter APK 目标范围的架构无需补做，已经完成的实现保留。
- 验收目标统一为 arm64-v8a、armeabi-v7a、x86_64。设计原先把 SDK 支持的 32 位 x86 也列为 APK 必须输出的要求，现已修正。
- 已核对现有 release APK 的 ZIP 内容，三种目标均包含 libflutter.so、libels.so、libjnidispatch.so；此项通过检查包内容验收。设备收取、离线通知与点击仍按设备用例验收。
- 本轮同步 design、tasks、test-plan；实现代码与构建配置保持原样，9.6 已完成，7.2 保留本轮回调修复后的构建及设备验证待办。
