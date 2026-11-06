# Plan Review

## Review Record

- Change: `refine-week-three-lane-overlap`
- Review round: 4 (re-review after the author narrowed the two day-view scopes and updated the person-calendar sidecar)
- Prior round: `REVISE` (two blocking findings: the day-view draft/failure claim and the day-view task-list permission/click/pagination claim exceeded their mapped assertions)
- Reviewer: fresh-context reviewer (read-only)
- Access: read-only; this file is the only write. `git fetch --all --prune` still could not be executed because the shell sandbox failed with `SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`; this conclusion is based on the on-disk worktree only and makes no claim about the remote head.
- Reviewed plan: `proposal.md`, `design.md`, both `specs/**/spec.md` deltas, `test-plan.md`; checked against the actual tests and the `frontend--field-calendar` / `frontend--field-person-calendar` sidecars.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, screenshot inspection, and archive readiness are out of scope.

## Findings

### Blocking

None.

Both prior blocking findings are resolved:

1. **Day-view draft/failure.** `test-plan.md:375-376` now limits the assertion scope to saved and empty states and explicitly states that the mapped `dayViewShowsSavedLogSummaryOrNotRecorded` test does not inject a draft or a journal failure into the day-view strip. It also distinguishes `draftOrFailureDoesNotFillDay` as a month-marker/page-failure test, not day-view log coverage. The sidecar at `openspec/specs/frontend--field-person-calendar/test-plan.md:211-212` carries the same narrowed scope and note.
2. **Day-view task-list permissions/click/pagination.** `test-plan.md:384-385` now limits the assertion scope to the shared `CalendarDayView`/`dayList` structure, one visible task in the structural test, three visible tasks at 390×844/1.0, and 396-high/no-exception behavior at 360×800/1.3. The Coverage note explicitly says the mapping does not assert task clicks, permission denial, pagination, or actual delegation of original permissions/navigation. The sidecar at `openspec/specs/frontend--field-person-calendar/test-plan.md:220-221` matches. The mapped tests (`person_calendar_day_log_test.dart:22-78`; `big_brother_person_detail_screenshot_test.dart:218-338`, `:340-383`) support exactly this narrowed scope.

The previously resolved points remain consistent: the calendar sidecar no longer contains the stale `+2` coverage table, the planned partial-overlap/adjacency/all-day/aggregate-name rows remain honest `[ ]` entries with notes, and the all-day wording matches `allDayLaneCount=1`.

### Non-blocking

- `test-plan.md:412` still says the `+n` path’s “列表项/浮窗项进入既有详情”. The month-list click is covered by `person_calendar_navigation_test.dart:35-80`; the compact-week popover test (`person_calendar_week_test.dart:94-163`) only verifies the popover items exist and does not tap one. The shared main-calendar popover click is covered by `calendar_week_overlap_markers_test.dart:246-311`, but it is not mapped under this person scenario. A one-line note or an added locator would make the combined claim explicit.
- The planned `[ ]` tests for partial overlap, aggregate-name hiding, third-column adjacency, and all-day two columns are still not created. This is valid for a plan, but those scenarios must not be treated as complete until the named tests exist and are checked.
- `test-plan.md:358-359` and the sidecar `:191-192` correctly document that the month card’s initial scroll offset is not asserted; keep that note.
- `test-plan.md:307-312` and the sidecar `:139-142` correctly limit the logged-date marker test to the month view and disclose the week/day gap.

## Scenario Audit

| Requirement group | Current result |
|---|---|
| 周视图任务按业务时刻定位 (6) | Locators exist; block-fill scope is narrowed; other mappings match |
| 周视图任务名称按块内高度换行 (4) | First three OK; aggregate-name hiding is a planned `[ ]` with a note |
| 周视图跨天任务按日切分 (6) | Cross-day page scope is narrowed; other five mappings exist |
| 重叠分段排除端点与全天对象 (3) | Partial/normal geometry is a planned `[ ]`; minimum/zero OK; all-day two-column is a planned `[ ]` with a note |
| 聚合块与相邻任务条的连续适配 (2) | Adjacency is a planned `[ ]`; narrow-scale test matches 360/1.3 |
| 重叠段浮窗锚定与尺寸 (2) | Anchoring and close tests are mapped; narrow-scale test matches |
| 重叠段浮窗任务清单 (4) | Four locators exist; D/real-time caveat documented |
| 同日重叠按真实半开边界分段 (2) | Partial geometry is a planned `[ ]`; endpoint test matches |
| 周视图连通组峰值决定列宽 (2) | Both mapping rows match |
| 周视图第三列承载区间总数聚合 (5) | All five rows match |
| 周视图重叠列位保持连续 (1) | Layout + compact-week tests match |
| 同任务相邻直显区间合并 (2) | Layout/widget tests match |
| 共享日志 marker 与日周月任务布局 (14) | All mapped scopes now match; day-view draft/failure and task-list permission/click/pagination are explicitly disclosed as not covered; the remaining `+n` popover-click note is non-blocking |

## Verdict

VERDICT: APPROVE
