# Plan Review

## Review Record

- Change: move-home-notification-to-header (archive `2026-11-06-move-home-notification-to-header`)
- Reviewer: independent fresh-context Anvil plan reviewer (re-review against the final e109 test source; not the plan author)
- Access: read-only; this file is the only write
- Reviewed plan: `proposal.md`, `specs/frontend--field-home/spec.md`, `specs/frontend--field-daily-plans/spec.md`, `design.md`, and the archive `test-plan.md`; read-only context: e109 commit `e109a93b` test sources and the updated main specs
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. The e109 test source is used only to verify locators and actual assertions; no implementation changes, test execution, task completion, or archive readiness claims are made here.

## Findings

### Blocking

- `openspec/changes/archive/2026-11-06-move-home-notification-to-header/test-plan.md:14-23`: the corrected plan accurately marks the 8 e109 header-audit home rows `[ ]` and records 8/8 failures, but the e109 source still asserts the old summary-card position at `pandora_actions/test/core/ui/header_visual_audit_test.dart:263` (`topRect.contains(bellRect.topLeft)` on `HomeSummaryStrip`). No passing test therefore verifies the required 360×800/390×844, light/dark, 1.3-scale header-right position or non-overlap with the date content. The plan's own Coverage note says the repaired header test was not committed, so the archive cannot be accepted as verified. Correction: fix/relocate the header audit test or record the archive as unverified and do not claim this scenario is covered; because e109 non-OpenSpec files must remain unchanged, a follow-up test change or explicit scope reduction is required.

- `openspec/changes/archive/2026-11-06-move-home-notification-to-header/test-plan.md:55-57`: the plan correctly marks the e109 geometry row `[ ]`, but `pandora_actions/test/field/home/home_reference_geometry_test.dart:107,126` still uses the old name `390x844 摘要卡内部几何与右标题双行` and only asserts `maxLines=2`. It does not assert the spec's single-line heights (17/24), right-title 17/600, or title/preview non-overlap required by `specs/frontend--field-home/spec.md:21,26`. The e109 test cannot be counted as single-line coverage; add a passing single-line geometry assertion/test or explicitly leave the requirement unverified.

- `openspec/changes/archive/2026-11-06-move-home-notification-to-header/test-plan.md:143-144`: the corrected daily-plans spec requires an empty result to preserve the calendar and create entry but not display empty-state hint text (`specs/frontend--field-daily-plans/spec.md:5,37`). The e109 test `pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart:196-202` only asserts that the old exact phrase `本月还没有每日事项` is absent, that the calendar/add button remain, and that no `重新读取` appears; it does not assert the absence of any other empty-state hint or status text. The plan's Coverage note discloses this, but the archive remains partially unverified; add a `[ ]` planned/no-hint assertion (for example `DailyPlansKeys.status` absent) or explicitly accept the gap.

- `openspec/changes/archive/2026-11-06-move-home-notification-to-header/test-plan.md:90-98,126-135`: the plan's `[ ]` rows for refresh-failure edit/retry and network-failure `每日事项` copy remain uncreated. The e109 source at `pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart:178-194` does not click the old entry or assert a retry entry, and `:163-176` does not assert `每日事项`. The corresponding scenario THEN parts are therefore unverified; create those tests/assertions or record the archive as incomplete.

### Non-blocking

- `openspec/changes/archive/2026-11-06-move-home-notification-to-header/test-plan.md:82-88,100-106,146-153`: the plan explicitly discloses the remaining partial coverage for the slow-load same-frame state, the refresh-in-progress old bar/`+n`, and page-level bad-data `+n`. These are honest coverage notes, but they mean the archive cannot claim full scenario coverage.

## Verdict

VERDICT: REVISE
