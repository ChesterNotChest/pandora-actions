# Plan Review

## Review Record

- Change: `fix-task-tag-surfaces`
- Review round: 2 (re-review after the author updated the test plan, deltas, and sidecars)
- Prior round: `REVISE` (three blocking findings: filtered-empty coverage, unrelated effect-image locator, close-review transition/visibility claim)
- Reviewer: fresh-context reviewer (read-only)
- Access: read-only; this file is the only write. `git fetch --all --prune` still could not be executed because the shell sandbox failed with `SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`; this conclusion is based on the on-disk worktree only and makes no claim about the remote head.
- Reviewed plan: `proposal.md`, `design.md`, the three `specs/**/spec.md` deltas, `test-plan.md`; checked against the actual tests, the current main specs, and the related sidecars.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

The three prior blocking findings are resolved in the current plan:

1. **Filtered-empty state.** `test-plan.md:55` now explicitly states that the two empty-day tests only cover “完全没有任务” or “任务在其它日期” and do not prove exclusion of unassociated/pending/rejected tasks. The Assertion scope is narrowed accordingly. This is the required coverage note.
2. **Effect-image locator.** The unrelated personal-top-tasks self-check is gone. `test-plan.md:67-70` now maps only `calendar_visual_fixture_contract_test.dart` and states that it checks statuses only, not task names or person-detail screenshots. This is accurate.
3. **Close-review transitions/visibility.** `test-plan.md:47` now explicitly says the mapped API tests do not cover “进行中 → 待关闭”, “关闭被驳回 → 进行中”, “审批通过 → 已关闭”, or refreshed month/week/day visibility. The Assertion scope is limited to the static request/response contract.

The planned approval-transition row (`test-plan.md:36`) is correctly `[ ]` and its Coverage note says the named file does not exist. Under the Anvil test-plan rules, a planned locator may remain unchecked when the coverage note states that it is not created; it must not be counted as coverage. The current plan does exactly that.

### Non-blocking

- `test-plan.md:36`: `calendar_approval_transition_test.dart` is only planned. This is acceptable for the mapping, but the change’s task/implementation gate should not claim the scenario is complete until that test exists and is checked.
- `openspec/specs/frontend--field-calendar/test-plan.md:9-46` still contains the legacy “本轮实现证据（2026-10-23）” table with result statuses and old test names. Its rows concern the overlap/removed requirements, not the tag-surface scenarios reviewed here, so it does not invalidate this change’s mapping; however, it is not mapping-only and should be removed or marked historical when the shared sidecar is cleaned.
- `openspec/specs/frontend--field-personal-top-tasks/test-plan.md:1-41` likewise keeps a legacy status table and “历史验证” section before the current mapping at line 42. The current candidate-row mapping is accurate; the legacy section is a sidecar-structure cleanup item, not a claim about this change.
- `test-plan.md:29-30` correctly keeps the association inference note: the fixture sets `creatorId=42` and asserts `associatedOnly=true`, but has no separate association record. No correction needed.

## Scenario Audit (delta to plan)

| Requirement | Scenarios | Current result |
|---|---|---|
| 视图呈现的内容为任务 | 6 | All mapped; approval transition is an honest `[ ]` planned row; filtered-empty, close-review transitions, and creator-association limits have explicit notes |
| 任务名称不拼接展示前缀 | 2 | Real-name test matches; effect-image row is status-only with an explicit name/person-detail coverage note |
| 日视图任务卡整卡使用首标签底色 | 2 | Both mapped tests assert the outer `PaperCard.color` for tagged/untagged cases; the visual test additionally asserts the real day card |
| 人员详情紧凑日卡整卡使用首标签底色 | 2 | The compact loop in `task_tag_surfaces_test.dart:44-75` covers both tagged and untagged colors |
| 人员详情月溢出任务行整行使用首标签底色 | 2 | Both tagged/untagged rows are asserted through `ListTile.tileColor`; the screenshot test adds real-page rendering |
| 候选任务行整行使用首标签底色 | 2 | Both tagged/untagged candidates are asserted through `PaperCard.color`; the visual test adds real-page rendering |

The current test plan no longer makes an unsupported full-coverage claim for any of the modified/added scenarios.

## Verdict

VERDICT: APPROVE
