# Plan Review

## Review Record

- Change: `add-notify-delivery-correction`
- Reviewer: independent fresh-context reviewer（read-only，code-explorer agent），对照主规格与后端实现现状静态走审，33 次工具调用逐条核实
- Reviewed plan: proposal.md、design.md、test-plan.md、tasks.md、.openspec.yaml 与两份 specs/**/spec.md delta、QUESTIONS.md 新增五条
- Invalidation scope: 任何 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变更；勾选未变更断言的复算、外部运行/日志变化不使本评审失效
- Scope limit: planning only。实现、任务完成、测试执行与归档就绪不在本评审范围

## Findings（初评 VERDICT: REVISE，修订后复验通过）

### Blocking（已修订）

- **B1** MODIFIED「每人已读独立且未读统计不排除已处理」丢弃了主规格场景「已建立未读快照的并发标读」，归档时 READ_COMMITTED 并发语义会消失 → 已将该场景原文补回 MODIFIED 正文。
- **B2** ADDED「修正编排末位统一刷新收件关系」与未修改要求「同一请求的处理结果对全部收件人共享」的场景「从普通任务入口处理…不因此补建处理人的旧收件关系」并存需窄解读 → 已将后者加入 MODIFIED 改写：处理动作本身不补建，补齐仅经修正编排统一入口、仅对仍开放请求；ADDED 正文同步加「补齐仅经本统一入口；公共发布及其重试仍按原口径不补发后来有权者，处理动作亦不补建收件关系」（同时采纳 N1）。
- **B3** design D3 未列全 render `current` 判定条件，按字面实现会误判已替代/已失效请求可处理 → D3 已明确「`resolutionState==OPEN ∧ task.activeRequestNotificationId==n.id ∧ 事件类型与任务状态匹配` 全组条件原样保留，PENDING 内存派生复用同一判定」。

### Non-blocking（已采纳）

- N1 见 B2。
- N2 proposal 将 `standard--backend-data-model-common` 列为 Modified Capabilities 而 delta 全为 ADDED：保留该归属（对既有能力新增 requirement 属规格级行为变化，OpenSpec 语义正确）。
- N3 QUESTIONS.md 三处「ackend--notification」笔误 → 已修正。
- N4 design D1 引用错位 → 改为「规格任务明确要求不新增此类列与对应迁移」。
- N5 「归档任务用普通资源权限」与「归档目标跳过刷新」共用测试 → 拆分为 `archivedTaskNotificationsUsePlainViewRight` 与 `archivedTargetsAreSkipped` 两个独立用例。
- N6 「日志或评论不可用」未覆盖 UNAVAILABLE 变体 → test-plan 补映射：契约用例覆盖停用变体，存量 `NotificationJournalMaskingMysqlTest` 改写后承接删除/评论不可用变体（已确认该文件存在）。

### 复验结论

修订按评审建议逐条落地并自查：MODIFIED/REMOVED/ADDED 的 requirement 名与主规格逐字匹配；并发标读场景保留；「同一请求的处理结果对全部收件人共享」改写后与修正补齐分工明确（动作不补建、编排入口才补齐、仅开放请求）；D3 保留 `current` 全组条件；无范围越界（负责人顺延、审核资格重算、组织模型均显式排除）；QUESTIONS 五条与 design D1/D3/D4/D5 一致。

## VERDICT: APPROVE

## 收敛复验（2026-11-22）

规格 delta 已由 PR #87（align-task-department-organization-permissions）承载，本变更收敛为分工 C 纯实现变更（skip_specs，delta 目录移除，规格依据指向 #87 变更目录）。对照收敛后的工件复核原评审结论：

- B1/B2 涉及的 delta 文字已随 delta 移除而失效，其实现约束（READ_COMMITTED 并发标读语义、处理动作不补建关系）由 design.md D3/D4 承接，并有对应测试（`NotificationApiMysqlTest::concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient`、`losingReadSeesCommittedFirstTimeAndCountAfterEarlierSnapshot`；补齐仅经修正入口由 `NotificationCorrectionServiceTest` 与 `TaskNotificationServiceTest::replayDoesNotRecomputeOrBackfillRecipients` 分工验证）。
- B3 的 `current` 全组条件保留于 design D3，实现与测试核对一致（`losingProcessingRightKeepsVisibleTargetButDisablesReview` 的降级拒绝、PENDING 复用同组判定）。
- N5 提到的两个契约用例名随实现收敛调整：归档跳过与普通资源权限由 `NotificationDeliveryMysqlTest::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies` 单点覆盖（refresh 跳过段 + 普通资源权限段），映射见 test-plan.md。
- test-plan.md 已按 #87 实际 Requirement/Scenario 与真实测试方法名重写并随 CI（run 44978313841：backend/contract/contract-skeleton/specs 全绿）核实勾选。
- 范围复核：无越界（负责人顺延、审核资格重算、组织模型仍显式排除，Q5/Q6）；QUESTIONS Q7 记录 dev 基线前端失败为跨分工事项。

收敛复验结论：工件与 #87 规格依据一致，无第二套规格，归档就绪。
