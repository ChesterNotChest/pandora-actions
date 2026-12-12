# Plan Review

## Review Record

- Change: `task-tags-handover-notification-timing`
- Reviewer: Independent fresh-context Anvil reviewer for the revised scenario mappings
- Access: read-only; this file is the only write
- Reviewed plan: `proposal.md`, `specs/**/spec.md`, `design.md`, `test-plan.md`
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

# Implementation Review

## Review Record

- Change: `task-tags-handover-notification-timing`
- Reviewed commit: `292eb6407ca73d0c870cc1adcbd102c34641c386` (`feat-field-workflow-polish`), diff against `7900973e`
- Reviewer: DSH implementation review, independently checked and supplemented by Codex
- Access: read-only; this file is the only write
- Reviewed implementation: `proposal.md`, all five delta specs, `design.md`, `tasks.md`, `test-plan.md`, the complete PR diff, and the corresponding changed source/tests
- Evidence: static source/test inspection; all 46 `file::test` locators in `test-plan.md` resolve to existing files and matching test names. Codex also ran the handover Flutter capture test and the tag reorder, handover, and notification polling tests; all passed. Android-device verification was not performed; task 3.3 remains open.
- Plan review record above is preserved unchanged.

## Verification Notes

- Tag order is persisted through one relation order field. Creation still binds initial tags in the create transaction, and the reorder endpoint locks the target relation rows, requires the submitted ID set to equal the current active set, writes the full permutation, rechecks edit permission, and returns the server order. Task reorder deliberately does not reopen review or rewrite journal content.
- Existing-target drag is offered only when the server says the target is editable and the repository implements the reorder capability; creation drag follows the selector's enabled state. A failed or stale reorder leaves the last confirmed order and exposes a retry path; no optimistic write is committed.
- Handover submission now rejects only `PENDING_REVIEW`; idempotent replay is still checked first, existing pending requests remain reviewable, and the frontend hides only the new-request entry while retaining review actions.
- The foreground timer is one minute and is stopped outside `resumed`; resume requests an immediate check. Foreground and Worker both acquire the OS file lock before reading persisted poll state and release it after writing; account cleanup takes the same lock. Lock-busy foreground work is retried without treating network failures as lock contention.

## Findings

### Blocking

None.

### Non-blocking

1. **A resume-time immediate check can be dropped if an earlier `checkNow: false` start is still busy.** `BackgroundNotificationSessionCoordinator.start` returns immediately when `_busy` is true (`background_notification_workmanager.dart:766`). If the app is resumed while the initial baseline/permission start is still in flight, `_startBackgroundNotifications(checkNow: true)` is a no-op and the next check is the one-minute timer. This is a narrow race rather than a correctness break; a minimal improvement would record a pending check and consume it when the in-flight start finishes, instead of relying on the timer.
2. **The cross-isolate lock is tested through an injected lock, not the real OS lock.** `background_notification_poll_lock_test.dart` injects `acquireLock` and verifies coordinator serialization, but does not create or contend the Android `flock` file. `background_notification_settings_test.dart` likewise uses the non-Android stub. This is consistent with the test-plan Coverage note and open task 3.3; foreground/Worker contention, process death, and notification-shade behavior still need the planned Android-device check before archive.
3. **Creation atomicity is referenced by the plan but not mapped to a locator.** The creation scenario in `frontend--field-task-detail` says the transaction is covered by `backend--tag-target`/creation contract, but the test plan lists no locator for the existing `TaskInitialTagMysqlTest`/`JournalInitialTagMysqlTest` (or the SQLite creation tests). The create path itself is unchanged and those tests exist, so this is a mapping/documentation gap, not an implementation failure.

### Verdict

VERDICT: APPROVE
