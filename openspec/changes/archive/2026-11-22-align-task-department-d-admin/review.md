# Plan Review

## Review Record

- Change: align-task-department-d-admin
- Reviewer: independent fresh-context subagent `/root/admin_plan_review`; did not author the plan. Reviewed the final mapping wording and read the newly declared tests only to validate assertion scope.
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, all three specs/**/spec.md, design.md, latest test-plan.md; relevant actual controller/personnel test declarations as read-only mapping context.
- Planning root: D:/AIData/CodexHome/worktrees/moyi-feat-fronted-admin/openspec/changes/align-task-department-d-admin, resolved by OpenSpec; schema anvil. Pre-work git fetch --all --prune succeeded; origin/dev remains 7a4f3459.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. Reading actual test assertions validates mappings, not execution or delivery. Unconfirmed A/B contracts, backend side effects and the explicitly documented team-leader menu widget gap remain outside confirmed coverage; [ ] is retained and does not claim full assertion confirmation.

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## Supplemental Review: personnel mapping and restore contract alignment

- Reviewer: independent reviewer `/root/admin_plan_review`; the pre-apply record above is preserved. Access remains read-only with this archived review.md as the sole write.
- Reviewed additions: the archived test-plan.md regression mappings for “重置他人密码是独立授权动作” and “人员页按用户上下文进入并刷新”, the matching main personnel sidecar rows, and the archived design.md restore-route clarification. These are mapping/transport-contract maintenance, not new business-spec requirements.
- Location: D:/AIData/CodexHome/worktrees/moyi-feat-fronted-admin/openspec/changes/archive/2026-11-22-align-task-department-d-admin; same planning home as the prior review. Pre-work git fetch --all --prune succeeded.
- Evidence: inspected the renamed creation credential and edit-form cases, response initialPassword assertions in `backend_personnel_repository_test.dart::roleReadOnly`, organization callback assertions in `admin_organization_page_test.dart::人员详情进入与返回`, personnel initialUserId/list-refresh assertions in `personnel_membership_flow_test.dart::singleAffiliationDetail`, and the real router return-refresh case. The replacements retain the declared password-delivery, independent-reset and contextual-refresh assertions. The explicit split-flow coverage note is preserved; checked mappings do not establish test execution or full end-to-end coverage.
- Restore contract: inspected `origin/feat-organization-personnel-backend` at e887791b, `pandora_server/src/com/pandora/server/controller/OrganizationPersonnelController.java`. Its `/api` class mapping and `POST /users/{userId}/restore` operation explicitly establish POST /api/users/{userId}/restore, authenticated through the existing permission actor and returning ApiResponse<Void>. Updating the adapter transport and its request assertion to this route, without reinstate fallback, is coherent with the unchanged lifecycle requirement. Backend branch availability does not establish deployment or successful production integration.
- Invalidation: the same semantic-change rules in the original record apply to this supplement. Any subsequent change to these locators, declared scopes, coverage notes or the reviewed transport decision needs review; execution/log changes alone do not.
- Scope limit: mapping and plan coherence only. No implementation-completion, execution, deployment, commit or archive-readiness judgment is made.

### Supplemental Findings

None.

### Supplemental Verdict

VERDICT: APPROVE
