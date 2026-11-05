# 计划审查

## 审查记录

- 变更：journal-edit-within-24h
- 审查人：fresh-context 增量复核（2026-11-05）；保留此前独立全范围审查。
- 原审查：2026-11-04，对 proposal.md、specs/**/spec.md、design.md 与 test-plan.md 的独立全范围 **APPROVE**；阻断项无；原非阻断措辞项本次不重新打开。
- 增量范围：仅审查 `design.md` 的未提交 `git diff`（`:27` 新增段落）与 `test-plan.md`（`:34`、`:132`、`:239-244`、`:278-282`），以及这些改动定位所引用的实际测试断言。未全量重读。
- 访问权限：只读；仅写入本文件。核验方式为检查定位与断言的源码，不执行测试。
- 失效范围：对增量设计段落、改动的 test-plan 行/定位或其映射断言的任何语义修改，只使本次增量复核失效；原全范围批准对其未变更范围继续有效。

## 原批准范围（保留）

原全范围审查的 `VERDICT: APPROVE` 对其未变更的 proposal、specs、design 与 test-plan 内容继续有效。原阻断项：无。其剩余措辞说明保持原状态；此前待确认的切换用例定位（`test-plan.md:281`）现已有效且用例存在，见下文核验。

## 增量核验

### 1. 设计 `:27` —— 历史日期入口与按 ID 编辑

- `design.md:27` 说明历史 `/api/journals/daily` 表示首次补写；锁内发现已有行时，不论标签是否为空都返回冲突；客户端对已知历史日志通过 `PUT /api/journals/{id}` 改写，服务端重新核验目标、权限和 24 小时窗口。
- 实现与此一致：`JournalWriter.java:143-149` 在历史行已存在且未提供已知 id 时拒绝日期入口；`:185-186` 仅由 `rewrite` 传入已知 id；`journal_editor_controller.dart:594-613` 对历史已有日志调用 `rewriteJournal`。
- 新增 `test-plan.md:132` 定位到 `JournalWriteConcurrencyMysqlTest.java:130-142`，其断言两个无标签补写请求中恰好一方得到 `STATE_CONFLICT`、胜者正文保留、仅一条记录。这直接覆盖设计段落所修复的无标签并发覆盖。
- `test-plan.md:34` 删除“按日期再次改写”与实现一致：补写后的服务端测试均使用 `writer.rewrite`（`JournalWritePolicyMysqlTest.java:84-96`、`JournalRecentEditTest.java:91-101`），不再使用日期入口。

### 2. 新增窗口/D-3 与全文定位

- `test-plan.md:241` 定位到 `journal_backfill_policy_test.dart:55-82`。时钟从 `2026-11-04T15:30Z`（+08 23:30）前进一小时到 +08 `2026-11-05 00:30`，目标 `2026-11-02` 此时为 D-3。已有日志的 `createdAt` 在 24 小时内；`submit()` 无需新的确认即返回 `saved` 并更新唯一的存储记录。test-plan 中“业务日期跨到 D-3 后仍可保存”的表述准确。
- `test-plan.md:242` 定位到 `journal_read_policy_test.dart:37-60`：本人历史日志的 `createdAt` 为一小时前，页面渲染“修改日志”与“添加标签”。这与“全文页显示修改和标签入口”一致；覆盖说明正确限定为入口可见，而非标签增删结果。
- `test-plan.md:243` 扩展的断言范围（记录数仍为 1、正文更新、D-3 保存、全文入口）与实际断言一致。关于缺少 `createdAt` 时旧接口兜底的保留说明也准确。

### 3. 切换到已有日志日期用例

- `test-plan.md:281` 将 `field_journal_page_test.dart:1000-1051` 标记为已确认。该用例切换到昨天且日志创建于 2 小时前时，断言正文可编辑、保存按钮与添加标签入口存在；再切换到前天且日志创建于 25 小时前时，断言正文只读、标签文本显示、无添加标签入口，且 `saveCount == 0`。
- 这与断言范围“窗口内可编辑、超窗只读正文与标签”一致；更新后的覆盖说明准确。

## 发现

### 阻断

- 无。

### 非阻断

- 新增 UI 窗口用例断言结果，但未断言按 ID 的传输路径。`FakeJournalRepository.rewriteJournal` 委托给 `saveJournalForDate`（`journal_test_support.dart:305-313`），而 `saveJournalForDate` 不会拒绝历史已有记录。因此控制器若回归到日期入口，仍会通过 `journal_backfill_policy_test.dart:55-82` 与 `:120-164`。此处设计并未被否定，因为服务端测试与 `journal_api_test.dart:118-161` 覆盖了该端点；增加 `rewriteJournal` 调用计数，或在测试替身中加入类似服务端的拒绝，可让这层防御更明确。
- `test-plan.md:260` 与 `:336` 仍称页面级旧 `createdAt` 只读没有自动化覆盖。新确认的 `field_journal_page_test.dart:1000-1051` 现已用 25 小时前的记录覆盖该情形（正文、标签、添加入口）。请交叉引用新用例或更新这两处覆盖说明。
- `journal_backfill_policy_test.dart:55-82` 的 D-3 结论依赖测试业务时区默认 +08。若 `PANDORA_TIME_ZONE` 被覆盖为 UTC，前进一小时后不会跨到 2026-11-05，目标仍为 D-2，但用例仍会通过。传入 `businessTime: BusinessTime.defaults` 或断言当前业务日期，可让 D-3 结论保持明确。这不影响默认测试配置。

## 结论

VERDICT: APPROVE
