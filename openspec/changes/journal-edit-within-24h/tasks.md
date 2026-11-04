# Tasks

## 1. 规格与台账

- [x] 1.1 写 `backend--journal` 增量：创建窗口 D/D-1/D-2、建后 24 小时编辑、并发唯一、跨日复核、标签与正文同源、历史日志评论边界；验证：`openspec show journal-edit-within-24h --json --deltas-only` 列出对应 ADDED/MODIFIED/REMOVED 需求。
- [x] 1.2 写 `frontend--field-journal` 增量：补写确认文案、成功后按创建时刻保留编辑入口、今天/昨天/前天切换、今天页跨日仍拒绝、月历首页、单一正文；验证：同一命令列出对应需求与场景，且场景均为四个 `#`。
- [x] 1.3 写 `design.md` 与 `test-plan.md`，按 `test-plan.md` 的 `capability → Requirement → Scenario` 逐条映射到真实用例或明确标注缺口；验证：每个 `#### Scenario` 下都有 `- Test/check:` 与 `- Assertion scope:`，缺口写在 `Coverage note:`。
- [x] 1.4 切换 `anvil` 范式：台账并入 `test-plan.md`，删除 `verification.md`（anvil 不设 verify 工件），保留官方 `tasks.md` 跟踪 apply；验证：`.openspec.yaml` 为 `schema: anvil` 且 `openspec validate journal-edit-within-24h --strict` 通过。
- [x] 1.5 收敛规格口径：`日志只有单一正文` 作为 MODIFIED 需求落在 `frontend--field-journal`，补 `日志内容构成` 与 `已有分段内容兼容` 两个场景；验证：`openspec validate` 通过，基线与增量的同名需求不重复插入。

## 2. 服务端

- [x] 2.1 `V39__journal_created_at.sql` 新增 `created_at`（UTC、`NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`）并按 `business_date` 回填；回填偏移由 16 小时修正为 8 小时，与 `+08:00` 业务时区的 UTC 换算一致；验证：`.\mvnw.cmd -o -DskipTests test-compile` 通过，迁移由 CI 的 MySQL 作业实际执行。
- [x] 2.2 `Journal` 记录 `createdAt`（`updatable = false`），`JournalView` 与 `openapi.json` 回传；验证：`pandora_server/openapi.json` 的日志视图含 `createdAt`，读取接口返回该字段。
- [x] 2.3 `JournalAccess.isEditable` 统一为「当前 − 创建 < 24 小时」，`withinBackfillWindow` 限定 D-2..D；`JournalWriter` 创建走创建窗口、更新走编辑窗口；验证：`JournalWritePolicyMysqlTest`、`JournalRecentEditTest` 的窗口用例。
- [x] 2.4 `TargetAccess` 的正文、引用与标签资格复用同一判据，与业务日期和是否补写无关；验证：`AnnotationMysqlTest::journalTagEligibilityUsesCreationWindow`、`::backfilledJournalTagEditsRejectedAfterWindow`。
- [x] 2.5 补并发首写与跨日复核用例，并把与新窗口冲突的旧断言改写为 24 小时语义；验证：`JournalWriteConcurrencyMysqlTest`、`JournalCrossDayPolicyTest`、`JournalRecentEditTest`。
- [ ] 2.6 在具备 MySQL 的环境跑通日志与标注测试类；验证：CI backend 作业日志全绿。本机无可用实例，未预填通过。

## 3. 客户端

- [x] 3.1 `JournalEntry.createdAt` 与 `editableAt(24h)`，`JournalApiRepository` 解析并回传创建时刻；验证：`flutter test test/field/journal` 中读取与补写用例使用该字段。
- [x] 3.2 `JournalEditorController.isReadOnly` 按创建时刻判定、缺失时回退「今天可编辑」，新增 `switchToDate`；验证：`journal_backfill_policy_test.dart::reopenBackfilledDateShowsReadOnlyFullTextWithTags`、`::existingHistoricalEntryHasNoEditOrTagAffordance`。
- [x] 3.3 「今天 / 昨天 / 前天」入口只切换目标业务日并重读该日草稿与日志，不隐式保存；验证：`field_journal_page_test.dart::编辑器内三日切换只换目标日且保留今天草稿`（切到昨天进入补写表单、`saveCount` 不变、切回今天草稿恢复）。
- [x] 3.4 补写确认与成功文案改为「保存后 24 小时内仍可编辑」，月历提示同步；验证：`journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly` 断言「补写成功，已保存。」。
- [x] 3.5 首页改为月历：七列、已保存填充、今天边框、选中态、窗口外空日期不提供创建；验证：`journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState`、`journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写`。
- [x] 3.6 单一正文落地：编辑区不再拆「当天工作 / 后续计划」，旧 v1 两段按顺序合并为一篇且旧计划与引用不丢；验证：`journal_content_codec_test.dart::两段旧原文无损合并为单一正文，plan 与引用都不丢`、`field_journal_page_test.dart::日期只出现一次且实际位于页眉，正文只有一个输入区`。
- [x] 3.7 新增客户端用例 `journal_backfill_policy_test.dart::backfilledEntryStaysEditableWithinWindow`：替身回传创建时刻，断言补写成功后保留正文输入与保存勾，再改一次仍更新同一条；验证：该用例随 `flutter test test/field/journal` 通过（239 项）。
- [x] 3.8 修正补写确认门：`JournalEditorController.submit` 只在「创建缺失日期」时要求 `backfillConfirmed`，已有日志在窗口内更新不再重复确认；验证：`backfilledEntryStaysEditableWithinWindow` 的第二次保存只发一次写入且 id 不变。
- [x] 3.9 补补写确认弹窗正文「保存后 24 小时内仍可编辑」的断言；验证：`confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly` 断言整句正文。
- [x] 3.10 补领域用例 `journal_domain_test.dart::旧创建时刻超过24小时时不可编辑` 与 `::缺少创建时刻或创建时刻晚于当前瞬时都不可编辑`，覆盖「按 `createdAt` 超窗」而不是兜底分支；`JournalEntry.editableAt` 同步补 `0 ≤` 下界与服务端一致。
- [ ] 3.11 补编辑器内切到「已有日志日期」的用例（窗口内载入可编辑正文、超窗载入只读正文与标签）；当前只有首页摘要打开只读全文的路由断言。验证：`field_journal_page_test.dart::编辑器内切到昨天已有日志时载入对应正文` 存在并通过。

## 4. 验证

- [x] 4.1 跑前端日志套件：`flutter test test/field/journal` → 243 项全部通过（2026-11-04 本机）。
- [x] 4.2 跑服务端编译：`.\mvnw.cmd -o -DskipTests test-compile` → BUILD SUCCESS（2026-11-04 本机）。
- [x] 4.3 跑规格校验：`openspec validate journal-edit-within-24h --strict` 与 `openspec validate --specs` → 全部通过（2026-11-04 本机）。
- [x] 4.4 补 `createdAt` 显式断言：`JournalMysqlTest` 断言保存响应与读取视图的创建时刻非空且一致、改写后不变；`JournalCrossDayPolicyTest::backfillStampsServerInstantAndStaysEditableWithinWindow` 断言创建时刻是本次写入瞬时而不是业务日零点，并且窗口内改写成功；同步改写 `test-plan.md` 对应 `Coverage note`；验证：`.\mvnw.cmd -o -DskipTests test-compile` 通过，MySQL 用例待 CI 执行。

## Workflow follow-up

- 合入后在 CI 跑 backend / frontend / contract 作业，MySQL 用例转绿后才算 2.6 完成。
- 归档变更（`openspec archive journal-edit-within-24h`），把增量同步进 `openspec/specs/`，并按 anvil 维护 `backend--journal` 与 `frontend--field-journal` 的 `test-plan.md` sidecar。
- `review.md` 已由独立上下文补出并经两轮复核（2026-11-04，`VERDICT: APPROVE`，Blocking 无）；剩余 4 条措辞建议记录在其 Non-Blocking 中，改动任何场景语义都需重新复核。
- `openspec validate journal-edit-within-24h --strict` 每次改规格后重跑；当前通过。
