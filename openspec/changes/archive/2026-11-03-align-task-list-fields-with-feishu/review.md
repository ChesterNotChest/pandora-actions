# Plan Review

## Review Record

- Change: align-task-list-fields-with-feishu
- Reviewer: fresh-context independent reviewer (delegated subagent; no authoring context, did not run the implementation or any test suite)
- Access: read-only; this file is the only write
- Reviewed plan: `proposal.md`, `design.md`, `specs/backend--task/spec.md`, `specs/frontend--field-task-overview/spec.md`, `test-plan.md` (all relative to this change directory)
- Context read (read-only, locator feasibility and consistency only): `openspec/specs/frontend--field-home/spec.md`（首页独立待审核入口）与 `openspec/specs/frontend--field-task-overview/spec.md`（既有要求与场景名）；`task_overview_page_test.dart`、`task_table_test.dart`、`task_overview_api_test.dart`、`home_review_entry_test.dart`、`TaskRepositoryQueryContractTest.java`、`TaskRepository.java`、`TaskServiceTest.java`、`TaskApiTest.java` 中仅核对被引用测试的方法名与其实际断言
- Validation: `openspec validate align-task-list-fields-with-feishu --strict` → `Change 'align-task-list-fields-with-feishu' is valid`
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review. The verdict covers the exact plan contents reviewed.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- **`重置条件` 的 Assertion scope 漏掉「全部状态」。** `test-plan.md:211` 只写「清空关键词、恢复默认范围、全部事件类型与不限时间」，而对应 THEN（`specs/frontend--field-task-overview/spec.md:139`）还要求「恢复全部状态」；同一被引测试 `task_overview_page_test.dart:466` 确实断言了 `repo.statusCalls.last == TaskStatus.values.toSet()`（`:517`），且该断言在 `test-plan.md:146` 已被写明。行为无缺口，建议把「全部状态」补进 `:211` 的 scope，避免同一测试在两行里描述不一致。
- **`组合条件与总数同源` 的 scope 写「三个排序键」，THEN 要求「既有四键」。** `test-plan.md:34` 与 `specs/backend--task/spec.md:27` 的措辞不一致；被引的 `TaskRepositoryQueryContractTest::allSummaryQueriesCarryMineAndEventTypeFragments`（`TaskRepositoryQueryContractTest.java:152`）确实逐条反射四条摘要查询的 `value`/`countQuery`，断言我的任务与事件类型片段、关键词、日期交集、逻辑删除，并断言 `effectiveEndTime`/`createdTime`/`id` 三个排序键；第四个键 `t.status = :firstStatus` 位于共享的 `ORDER_BY`（`TaskRepository.java:52`），由未被引用的 `orderByCarriesAllFourComparisonKeys`（`TaskRepositoryQueryContractTest.java:36`）守护。THEN 实际被现有测试满足，只是映射没点名；建议补引该测试或在 scope 注明「首个比较键由 `ORDER_BY` 常量的 `orderByCarriesAllFourComparisonKeys` 覆盖」。
- **主规格中未被本 delta 改写的相邻要求仍写「只含待审核」。** `openspec/specs/frontend--field-task-overview/spec.md:118`、`:128-130`（要求「预选状态下的空态、失败与返回」）以「从首页铃铛进入只含待审核的总表」「已无可见待审核任务」描述空态与失败；本次 delta 与 `frontend--field-home:43/51` 已把铃铛口径改为预选「待审核 + 待关闭」并以「全部可见」打开，同步后该要求会与新口径自相矛盾（主规格 Purpose `:4` 已按新口径描述）。行为与测试都不受影响，建议在本 delta 追加对该要求的 MODIFIED（至少改 GIVEN/THEN 措辞），或在同步记录里明确处理。

## Verdict

VERDICT: APPROVE
