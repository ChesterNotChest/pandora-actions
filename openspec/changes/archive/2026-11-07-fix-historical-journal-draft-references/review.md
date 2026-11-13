# Plan Review

## Review Record

- Change: `fix-historical-journal-draft-references`
- Reviewer: independent fresh-context reviewer (read-only)
- Access: `git fetch --all --prune` completed with exit 0 before review. Worktree HEAD is `06b625e5`; `origin/dev` is `20ecf7f4` (two commits ahead) and the worktree contains unrelated dirty files, so this review is limited to the on-disk change artifacts and test source at HEAD. This file is the only write.
- Reviewed plan: `proposal.md`, `design.md`, the `frontend--field-journal` delta, and `test-plan.md`; checked against the actual journal test source and the current main spec/sidecar.
- Schema note: this change has no change-local `.openspec.yaml`; this review applies the Anvil test-plan/review contract because that is the user's explicit scope. The review is manual; the CLI does not enforce the Anvil gate.
- `openspec validate fix-historical-journal-draft-references --strict` returns “valid” but warns that archive would refuse the MODIFIED `近三天已有日志修改` block because that requirement no longer exists in the main spec. The plan's `--skip-specs` archive note is consistent with the warning; this review does not judge archive readiness.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:15-22`: the first scenario's `THEN` includes “窗口外不显示修改入口”, but none of the three listed tests asserts that historical/future/other logs hide the edit entry. `journal_recent_edit_test.dart:45-68::历史/未来/他人日志不提供修改` does assert it. Add that row, or make the Coverage note name this THEN explicitly. The current note says the old three-day window is not proven, which is close but does not identify the missing UI boundary behavior.
- `test-plan.md:18-22`: the first scenario also says “保存同一条正文与原引用”. `journal_backfill_test.dart:175-214` preserves the body draft only; `field_journal_page_test.dart:603-632` is the today-editable entry; `journal_recent_edit_test.dart:127-167` saves a today entry with the original `t1` reference. No listed test saves a read-only historical log and checks the original references. Add a note (or map the today-entry test as adjacent evidence) so the successful-save path is not implied by the baseline/cancel tests.
- `test-plan.md:24-30`: the `[X]` row is `journal_editor_controller_test.dart::跨日刷新：昨日 dirty 与今日本机草稿并存时不切日覆盖`, a cross-day refresh test. The direct load-path test named at line 28 is still absent, and the Coverage note at line 30 correctly says so. Keep the `[ ]`; do not let the `[X]` row be read as direct coverage of the load-path correction.
- `test-plan.md:32-39`: the third scenario's Coverage note correctly discloses that the submit path has no separate reference assertion. Keep that note; the mapped cross-day cancel and backfill tests do cover the body/draft and rejection behavior they claim.
- `test-plan.md:7-9`: the archive口径 is outside the test-plan mapping and is accurate for this obsolete delta, but it should not be read as an implementation or archive verdict. The main spec no longer contains `近三天已有日志修改`, and the plan's direct gap is explicit.

## Scenario Audit

| Scenario | Result | Evidence |
|---|---|---|
| 历史正文修改 | Partial, disclosed | `journal_backfill_test.dart:175-214` covers body-draft isolation/refresh/save failure; `journal_editor_controller_test.dart:437-479` covers cancel baseline restoration; `field_journal_page_test.dart:603-632` is today-editable, not read-only historical. Window-outside edit suppression is directly covered by `journal_recent_edit_test.dart:45-68` but unmapped. The old three-day boundary itself is obsolete and is not claimed as proven. |
| 历史日志恢复当天未保存的引用草稿 | Gap, disclosed | `journal_editor_controller_test.dart:771-828` covers cross-day refresh and cancel-to-baseline; the direct “reopen read-only historical log, correct extra references to server baseline” test is explicitly `[ ]` at `test-plan.md:28` and does not exist. |
| 补写编辑期间跨日 | Partial, disclosed | `journal_editor_controller_test.dart:701-740` covers cross-day cancel; `journal_backfill_test.dart:132-173` covers submit-once/reject-outside-window and draft retention; `journal_backfill_test.dart:216-259` covers read-only history and the today-page cross-day refusal. The submit-path reference correction is not separately asserted and is disclosed at `test-plan.md:39`. |

## Verdict

VERDICT: APPROVE
