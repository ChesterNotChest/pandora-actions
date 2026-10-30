# Plan Review

## Review Record

- Change: fix-person-calendar-window-switching
- Reviewer: 独立重审者（本次复核新增映射与测试断言；未参与计划编写）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/frontend--field-person-calendar/spec.md, design.md, test-plan.md
- Revision: 本次复核 `verticalDragScrollsInnerContentWithoutAdvancingPeriod` 的三模式内部滚动断言、`staleWindowResponseAfterSwitchBack_cannotOverwriteCurrentWindow` 的当前 10 月日志行/内容断言，以及 test-plan/design 同步。此前唯一阻塞已由实际断言解决；除上述新增外，其余计划内容未变，既有非阻塞项保持。
- Read-only cross-check: openspec/specs/frontend--field-person-calendar/spec.md and the cited test files, only to verify mapping; no tests were executed
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. 本审查发生在实现已开始、测试文件已写入之后；只核对计划文本与测试源码的映射，不评价实现完成度，也不声称这是实现前审查。

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:137` 的缺口清单列出日期格点击、日志入口和 `+n`，但没有列“日期轴操作”；`specs/frontend--field-person-calendar/spec.md:71` 明确要求日期格/日期轴操作保持可用。现有目标人员周日期轴测试（如 `person_calendar_week_test.dart::weekDayNumberOpensJournalFullText`、`emptyWeekDayNumberEntersDayView`）未映射到“拖动后不误触”场景。建议补映射/测试，或把日期轴操作列入 Coverage note。
- `test-plan.md:72-73` 的刷新期 403 只覆盖概览/日志源；任务源的下拉刷新 403 未在行或 Coverage note 中单列，而场景 WHEN 覆盖“下拉刷新任一读取”。建议补任务源刷新 403 测试，或明确该分支未覆盖。
- `test-plan.md:30` 写“只覆盖任务先返回、日志先完成、概览后完成”的顺序，但测试没有用 `Completer` 控制任务源，也没有断言任务先返回；应改为“任务返回顺序未受控，只覆盖日志先完成、概览后完成”，或补控制任务源。

## Verdict

VERDICT: APPROVE
