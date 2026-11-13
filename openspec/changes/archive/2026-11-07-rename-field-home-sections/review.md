# Plan Review

## Review Record

- Change: `rename-field-home-sections`
- Review round: 3 (re-review after the author added the repository-contract locator and updated the sidecar)
- Prior round: `REVISE` (one blocking finding: the mapped server tests did not assert the same-deadline id tie)
- Reviewer: fresh-context reviewer (read-only)
- Access: read-only; this file is the only write. `git fetch --all --prune` still could not be executed because the shell sandbox failed with `SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`; this conclusion is based on the on-disk worktree only and makes no claim about the remote head.
- Reviewed plan: `proposal.md`, `design.md`, `specs/frontend--field-home/spec.md`, `specs/frontend--field-navigation/spec.md`, `test-plan.md`; checked against the actual frontend/server tests and the `frontend--field-home` sidecar.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, sync, and archive readiness are out of scope.

## Findings

### Blocking

None.

The prior blocking finding is resolved:

- **Same-deadline id tie.** `test-plan.md:18` now maps `TaskUserRepositoryContractTest.java::upcomingHomeQueriesFilterStatusBeforeOrderingByDeadline`, which exists at `TaskUserRepositoryContractTest.java:40-65` and asserts the exact query order `ORDER BY t.effectiveEndTime ASC, t.id ASC`. The Assertion scope at `test-plan.md:19` now says the service tests cover deadline ordering and truncation, while the repository contract covers the id tie. This matches the actual assertions.
- The same locator was added to the sidecar `openspec/specs/frontend--field-home/test-plan.md:17`, with the same accurate scope at `:18-19`.

### Non-blocking

- `test-plan.md:43` and `:69` still describe the main-spec edits as “尚未提交 / git status modified”. That is planning context, not a test-mapping claim; keep it only if it remains true in the worktree.
- `test-plan.md:97` still uses the old test name containing “主页/视图”, but the plan correctly explains that the assertion body uses 「首页/公司」. No action beyond the eventual test rename.
- `test-plan.md:69` correctly keeps the `maxLines` qualification: the geometry test proves single-line rendering via line height, not a `maxLines` property.
- `openspec/specs/frontend--field-navigation/spec.md:14-16` now uses 「首页、公司…」; the prior main-spec mismatch is resolved.

## Scenario Audit

| Scenario | Current result | Evidence |
|---|---|---|
| 自动取今天与未来 | OK | `home_controller_test.dart:416-446`, `:497-512`; `home_layout_smoke_test.dart:27-49`; `TaskUserServiceTest.java:388-412`, `:437-448`; `TaskUserRepositoryContractTest.java:40-65` |
| 仅进行中 | OK | `home_controller_test.dart:416-446`; `home_layout_smoke_test.dart:27-49` |
| 服务端排除无效项 | OK | `TaskUserServiceTest.java:452-481`; `home_api_test.dart:11-139`, `:141-171`; `home_controller_test.dart:448-462` |
| 标题与数据同源 | OK | `home_page_test.dart:22-45`; `home_api_test.dart:11-139` |
| 按配置展示公司目标 | OK | `home_controller_test.dart:479-495`; `home_page_test.dart:118-127`, `:22-45` |
| 归档目标不补位 | OK | `home_controller_test.dart:479-495` |
| 参考摘要内几何与单行标题 | OK | `home_reference_geometry_test.dart:107-169` |
| 长内容不撑高顶部 | OK | `home_density_test.dart:94-112`, `:114-157`, `:159-190`; `home_reference_geometry_test.dart:343-370` |
| 溢出提示可展开 | OK | `home_density_test.dart:192-221`; `home_expansion_test.dart:44-61`; `home_api_test.dart:11-139` |
| 导航入口构成 | OK | `field_tabs_test.dart:15-21`, `:124-145`; main spec now uses 「首页/公司」 |

## Verdict

VERDICT: APPROVE
