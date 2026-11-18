# Plan Review

## Review Record

- Change: strengthen-backend-core-test-evidence
- Reviewer: independent fresh-context Anvil plan reviewer; no plan-authoring context and no reuse of the earlier review verdict.
- Access: read-only; this file is the only write. `git fetch --all --prune` exited 0 before inspection. No commit, archive, or push was performed.
- Reviewed plan: `proposal.md`, `specs/**/spec.md` (none; `skip_specs: true`), `design.md`, and `test-plan.md`. Relevant main source, the four partition test classes, and the shared evidence were read only to verify locator/assertion feasibility and ownership boundaries.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.
- Review basis: the test plan contains 85 unique locator rows, exactly matching the 85 `@Test` methods in the four classes (19 + 44 + 9 + 13); no locator is missing or extra, and every row is checked. The prior password ambiguity is fixed at `test-plan.md:27` and matches `CoreInputPartitionTest.java:88-107`. The prior parser overstatement is fixed at `test-plan.md:76` and matches `BusinessTimePartitionTest.java:189-233`. The TaskReviewPolicy coverage note at `test-plan.md:90-91` matches `TaskReviewPolicyPartitionTest.java` and `TaskReviewPolicyLevelBoundaryTest.java:22-33`. The Journal assertion scope at `test-plan.md:109` matches the direct assertions at `JournalFacadePartitionTest.java:140-147`. The shared `reproduction_recipe` is explicitly labeled a reconstruction for a future rerun and is not a claim that the historical command was executed as written (`current-run-results.json:560-574`); `test-plan.md:114` references it as future-run material. `openspec validate --strict` passes. This was a source/mapping review, not an execution rerun; the shared 85/85 class result is cited as run evidence, not independently re-executed here.

## Findings

### Blocking

- `proposal.md:12` and `design.md:20` still assign this change the move of the 09394af1 historical artifacts into the shared `evidence/historical/` directory. That conflicts with `test-plan.md:113-115`, which limits this change to the four test classes and 85 locators, and with the shared record's ownership: `current-run-results.json:379-380` assigns the historical split to `complete-backend-core-test-coverage` and says `strengthen-backend-core-test-evidence` owns only its four classes and 85 locators. This is the same shared-evidence ownership contradiction the prior REVISE required correcting, now remaining for the historical split; no coordinated write authorization is recorded. Required correction: either remove the historical-move claim from this change and state that `complete-backend-core-test-coverage` owns that move, or record an explicit coordinated write authorization and align `proposal.md`, `design.md`, `test-plan.md`, and the shared ownership statements consistently.

### Non-blocking

None.

## Verdict

VERDICT: REVISE
