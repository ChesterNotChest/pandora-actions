# Plan Review

## Review Record

- Change: fix-daily-item-write-consistency
- Reviewer: Independent fresh-context reviewer (no authoring context for this plan)
- Access: Read-only; this file is the only write
- Reviewed plan: proposal.md, specs/frontend--field-daily-plans/spec.md, specs/frontend--field-home/spec.md, design.md, test-plan.md
- Locator check: All listed test names were matched statically against the named test files. No Flutter test was executed; this review makes no pass/fail claim.
- Invalidation scope: Any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: Planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- `openspec/changes/fix-daily-item-write-consistency/test-plan.md:26-28` with `specs/frontend--field-daily-plans/spec.md:17-19`: The new edit/delete-first scenario test (`pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart:39-68`) verifies the rejected move, the request count, and that the in-flight edit/delete completes, but it does not assert the cache after the rejected move. The move-first false/true test now asserts the cache (`:159-160`), and the reverse test exercises the same `_move` guard, so this is shared rather than a missing behavior. Suggest adding `expect(controller.plansOnDay(DateTime.utc(2026, 11, 5)), [plan])` after the rejected move, or a short Coverage note pointing to the move-first cache assertion.

- `openspec/changes/fix-daily-item-write-consistency/test-plan.md:14` with `specs/frontend--field-daily-plans/spec.md:11`: The move-first prompt is now covered by the edit-form widget test and the real gesture test (`daily_plans_drag_test.dart:60-80`), but there is no delete-specific assertion; delete shares the editor's `_failureMessage` display with update. Suggest a one-line Coverage note that the delete prompt is covered by the same editor error surface, to keep the "edit/delete/move" claim explicit.

- `openspec/changes/fix-daily-item-write-consistency/test-plan.md:49-50` with `specs/frontend--field-daily-plans/spec.md:31`: The requirement says content is trimmed before counting and limited to 1–200 UTF-16 units. The tests cover 201 ASCII and 101/100 emoji, but not a whitespace case where trimming changes the count or the 1-character boundary. The Coverage note only discloses the missing edit-over-limit path. Suggest a whitespace-boundary test and a one-character/empty boundary mapping, or extend the Coverage note.

- `openspec/changes/fix-daily-item-write-consistency/test-plan.md:34` with `specs/frontend--field-daily-plans/spec.md:23`: The session test asserts the old date is empty after the old response and the distinct server content at the end, but it does not assert the new-session item is still on the target day immediately after `await oldWrite` (`daily_plans_write_exclusion_test.dart:108-126`). A transient clear followed by the new response would still pass. Suggest asserting the target day still contains the new-session item after the old response completes.

- `openspec/changes/fix-daily-item-write-consistency/proposal.md:12`: The proposal still includes editing the home main-spec Purpose/Scope and another active change's delta (`openspec/changes/add-task-close-review/specs/frontend--field-home/spec.md`), while `design.md` and `test-plan.md` contain no task or mechanical check for those documentation edits. Changing another change's delta can invalidate its earlier verification. Suggest an explicit task/check (for example `openspec validate add-task-close-review --strict` plus a diff review) and a recorded cross-change dependency, or moving that edit into the other change.

## Verdict

VERDICT: APPROVE
