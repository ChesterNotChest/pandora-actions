# Plan Review

## Review Record

- Change: journal-edit-within-24h
- Reviewer: fresh-context 独立只读复核（未参与此前修订）；已逐条复核上一轮 5 处 Non-Blocking 改动的落点，均到位且未引入新矛盾（`test-plan.md:17` 正文口径、`test-plan.md:333` 兜底 Coverage note、`design.md:33` 三处基线行号与 `backend--journal` 手工同步清单、`proposal.md:34` 移除 `AuditTrailMysqlTest`）。
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本复核失效；仅重算复选框或外部运行日志变化不会。
- Scope limit: 仅审计划本身，不评估实现完成度、测试运行结果或归档就绪度；已知 `tasks.md` / `review.md` 为后补，工序倒置（实现与测试先行、计划与复核后补）已被接受，不计 Blocking。

## Findings

### Blocking

- None.

### Non-Blocking

- `openspec/changes/journal-edit-within-24h/test-plan.md:505` locator 名称拼写与真实用例不一致，导致该 `[X]` 行按字面无解析目标。实际用例名为 `homeShowsMonthMarkersTodayBorderAndSelectedState`（`pandora_actions/test/field/journal/journal_calendar_policy_test.dart:57`）。修正：把该行改为 `journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState`，复选框可保持 `[X]`（用例存在且断言「已保存填充 / 今天边框 / 选中态」）。
- `openspec/changes/journal-edit-within-24h/test-plan.md:17` 「今天新建或更新」的 Assertion scope 落下了 THEN 的「创建人不变」：两行用例都断言了 `creatorId`（`pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java:78`、`JournalRecentEditTest.java:68`），但 scope 只写「id 与业务日期不变」。修正：改为「id、创建人与业务日期不变，正文更新为新提交内容且不新增行」，使 Assertion scope 覆盖完整 THEN。
- `openspec/changes/journal-edit-within-24h/test-plan.md:271`、`test-plan.md:278` 「切换到昨天」「切换到已有日志的日期」两行只给了整文件 `flutter test ...` 命令，无法定位到任何断言切换行为的用例（Coverage note 已如实承认「没有针对切换行为的用例」「无直接用例」）。这是本变更唯一的 ADDED 前端需求，建议按 `test-plan.md:255` 的写法补一个具名待建用例（例如 `pandora_actions/test/field/journal/field_journal_page_test.dart::点按「昨天」切到补写表单并保留今天草稿`），使 `[ ]` 行有确定的落地目标；不改也可通过，因缺口已在 Coverage note 显式披露。

## Verdict

VERDICT: APPROVE
