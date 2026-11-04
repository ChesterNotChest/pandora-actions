# Plan Review

## Review Record

- Change: journal-edit-within-24h
- Reviewer: 独立只读复核（fresh context，两轮：先完整复核全部场景与基线比对，再对最后 5 处措辞与断言修正做增量复核；复核人未参与设计或实现）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本复核失效；仅重算复选框或外部运行日志变化不会。
- Scope limit: 仅审计划本身，不评估实现完成度、测试执行结果或归档就绪度；已知 `tasks.md` / `review.md` 后补，工序倒置（实现与测试先行、计划与复核后补）已被接受，不计 Blocking。增量复核只覆盖「切换到昨天」「切换到已有日志的日期」「首页近三天摘要按日期状态打开」三个场景块及其 locator，其余场景沿用完整复核结论。

## Findings

### Blocking

- None.

完整复核确认：`backend--journal` 的 1 个 ADDED + 5 个 MODIFIED 需求共 27 个场景、`frontend--field-journal` 的 2 个 ADDED + 10 个 MODIFIED 需求共 46 个场景，在 `test-plan.md` 中均有一字不差的同名条目；12 个 MODIFIED 需求与基线同名需求整块对照，未发现条件、约束或场景被静默删除；后端 REMOVED 的「日志补写窗口与仅当天编辑」在 test-plan 中没有残留条目。

### Non-Blocking

- （已处理）`test-plan.md:272` 原写「出现初始标签入口（补写表单）」，但 `journal-initial-tags` 在今天创建表单同样渲染，不构成补写表单的排他证据，且用例未断言目标业务日。现改为断言切换前后 `journal-header-date` 文本不同、切回后相同，并在 Coverage note 声明不断言该 key。
- （已处理）`test-plan.md:533` 原写「三次点击分别命中今天、昨天与前天的路由」，而第三次只断言 `JournalEditorPage` 出现。现改为「昨天/前天调用 `openJournalRead`，今天点击后出现 `JournalEditorPage`」。
- （已处理）`test-plan.md:280` 原写「首页摘要打开只读全文」，与该行自身「未渲染只读全文」矛盾。现改为「只会调用只读全文路由（`openJournalRead`）」。
- （已处理）`test-plan.md:333` 的过期 note 指向已落地的 `journal_domain_test.dart::旧创建时刻超过24小时时不可编辑`。
- （待处理，措辞）`test-plan.md:272`「页眉日期变为昨天」略强于实际断言：用例只比较切换前后页眉文本不同，未断言等于昨天日期文本。建议改为「页眉日期不再显示今天」。
- （待处理，措辞）`test-plan.md:272` 只写一次 `saveCount` 为 0，实际切换后与切回后各断言一次。
- （待处理，措辞）`test-plan.md:279` 「切换到已有日志的日期」的 Assertion scope 描述的是待新增用例将来要断言的内容，建议显式标注「（计划）」。
- （待处理，可读性）`test-plan.md:534` 「第一行只断言路由调用与编辑器页类型」把两行的分工合写，可拆开说明。

## Verdict

VERDICT: APPROVE
