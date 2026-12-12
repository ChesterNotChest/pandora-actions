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
