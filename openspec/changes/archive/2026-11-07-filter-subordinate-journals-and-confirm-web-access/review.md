# Plan Review

## Review Record

- Change: filter-subordinate-journals-and-confirm-web-access
- Reviewer: fresh-context independent Anvil reviewer；未参与本计划编写。
- Access: read-only; this file is the only write
- Review basis: `openspec/schemas/anvil/schema.yaml` 的 review artifact instruction 与 `templates/review.md`。本轮未运行测试，也不把 test-plan 的 `[X]` 当作执行、通过或最近运行结果。
- Reviewed plan: `proposal.md`；`specs/backend--journal/spec.md`；`specs/backend--role-permission/spec.md`；`specs/frontend--field-journal/spec.md`；`design.md`；`test-plan.md`。相关测试、主规格侧文件和现有实现只用于核对 locator 与断言。
- Prior review status: 上一轮 Blocking 已关闭。`test-plan.md:27` 已加入 `AnnotationMysqlTest::subordinateJournalTagsAreBatchedAndFailuresRemainVisible`（`:383-417`，条件 `PANDORA_MYSQL_TEST=true`）；`:28-30` 已把 `TagLabel.id` 映射列为 planned 并明确现有测试只断言 `content`/`hex`；`:17-19` 已把默认十日窗口、空串等价和同日 id 排序列为 planned 并披露；`:57-59` 已为零结果/失败筛选控件补 planned 用例；`:56` 还映射了 `journal_api_test.dart` 的服务端参数测试。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- `openspec/changes/filter-subordinate-journals-and-confirm-web-access/test-plan.md:59` — Coverage note 说“这两项由待创建的计划用例覆盖”，但当前只计划了 `读取失败后筛选控件仍可用` 一个用例；同句前面列出的“日期范围的实际选择/应用、逆序日期提示和分页刷新保留条件”仍没有 planned locator。前述缺口本身已披露，建议把“这两项”改成明确指向失败态控件，并说明日期选择/逆序提示/分页保留仍仅披露、未计划测试；这不会改变当前 Scenario 的映射结论。

## Verdict

VERDICT: APPROVE
