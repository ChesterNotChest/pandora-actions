# Plan Review

## Review Record

- Change: expand-task-assignee-search
- Reviewer: fresh-context independent Anvil reviewer；未参与本计划编写。
- Access: read-only; this file is the only write
- Review basis: `openspec/schemas/anvil/schema.yaml` 的 review artifact instruction 与 `templates/review.md`。本轮未运行测试，也不把 test-plan 的 `[X]` 当作执行、通过或最近运行结果。
- Reviewed plan: `proposal.md`；`specs/backend--task/spec.md`；`specs/frontend--field-task-overview/spec.md`；`design.md`；`test-plan.md`。相关测试与仓储源码只用于核对 locator 和实际断言。
- Prior review status: 上一轮 Blocking 已关闭。`test-plan.md:20` 已加入 `LiteralKeywordMysqlTest::expandedAssigneeKeywordsPreserveAuthorizationAndPaginationOnMysql`（`:38-74`，条件 `PANDORA_MYSQL_TEST=true`）；`:21-22` 已改用 `TaskRepositoryQueryContractTest::allSummaryQueriesCarryMineAndEventTypeFragments`，并明确 SQLite 用例的 `unrestricted=true` 只证明状态/日期/分页，不证明授权；姓名删除缺口也已在 `:23` 的 Coverage note 披露。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- `openspec/changes/expand-task-assignee-search/test-plan.md:22`（配合 `pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java:183`）— 当前映射的 `allSummaryQueriesCarryMineAndEventTypeFragments` 只断言 `LOCATE(LOWER(:keyword), LOWER(t.name))`，没有断言 `t.detail`。`proposal.md:7` 与 `specs/backend--task/spec.md:4` 都要求任务名称和内容保持字面子串；现有 `pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally`（`:157-168`）正好覆盖名称/正文 OR、大小写和 `%/_` 字面量，但没有进入本计划。建议增加该 locator（或保留 `TaskRepositoryQueryContractTest::filteredVisibilityQueryCarriesKeywordAndRange` 的 name/detail 断言并补 Coverage note）。本项是非阻塞的：当前 Scenario 的 THEN 是授权、状态、日期和分页，任务正文不是该 Scenario 的 THEN；但作为变更基线的回归证据，建议补齐。

## Verdict

VERDICT: APPROVE
