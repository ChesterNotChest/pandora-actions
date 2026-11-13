# Plan Review

## Review Record

- Change: `add-task-close-review`
- Reviewer: independent fresh-context reviewer (read-only)
- Access: `git fetch --all --prune` completed with exit 0 before this re-review. Worktree HEAD is `0469af59`; the branch is 2 commits behind and 3 ahead of `origin/dev` (`20ecf7f4`), and the worktree contains unrelated dirty files, so this review is limited to the on-disk change artifacts and test source at HEAD. This file is the only write.
- Reviewed plan: the updated `test-plan.md`, `proposal.md`, `design.md`, and all five `specs/**/spec.md` deltas; checked against actual test source, the current main specs, and the referenced main sidecars.
- Schema note: the change's `.openspec.yaml` still declares `schema: spec-driven`; this review applies the Anvil test-plan/review contract because that is the user's explicit scope. The review is manual; the CLI does not enforce the Anvil gate.
- `openspec validate add-task-close-review --strict` returns “valid” but warns that archive would refuse `backend--task` ADDED (requirement already exists) and `frontend--field-home` MODIFIED (requirement not found). The plan's `--skip-specs` archive note is consistent with those warnings; this review does not judge archive readiness.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.
- This review supersedes the earlier revision request. The updated plan now adds the non-empty待关闭 tag test, the tag-replay assertion, the narrowed pending-delete scope, and the corrected highest-role wording; the field-home and current-main-only distinctions are also explicit.

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:121-125`: “完成率排除未进入执行的任务” says “不显示 0%”, but `TaskCompletionRateTest::onlyPendingOrRejectedMeansNotApplicable` only asserts `executable=0`, `applicable=false`, and `ratePercent=null`. The UI “暂无可统计任务” display is covered on the frontend sidecar, not by this test. Narrow the scope or add a short Coverage note.
- `test-plan.md:317-323`: “按所选自然月呈现完成率” says “页面完成率按所选自然月呈现”, but the listed tests are the stats-model tests (`task_close_review_test.dart` and `ai_objective_stats_test.dart`), not the page/month-selection test. The page behavior is deferred to `openspec/specs/frontend--field-ai/test-plan.md`; say that explicitly or add the page-level check.
- `test-plan.md:262-267`: the test name still says “四种状态” while its body iterates `TaskStatus.values` (now five). The plan's “五种状态” assertion is correct; this is only a stale test name, not a mapping error.
- `test-plan.md:78-79`: the direct non-empty tag test is now correctly mapped. The empty-tag test is still the one used for the generic “标签增删 409” clause; that is acceptable because the non-empty case is separately mapped in this scenario.
- `test-plan.md:176-177`: the pending-delete scenario now accurately says content/relations are not compared and records the partial coverage. This is an honest known gap, not a false mapping.
- `test-plan.md:8,331`: the field-home wording now correctly limits the obsolete block to “首页独立待审核入口” and defers the still-current “公司十大任务” requirement to the sidecar.
- `test-plan.md:127-133`: the “待关闭计入执行阶段分母” scenario is explicitly marked as current-main-only, not an old-delta scenario. That is the right distinction for archive.
- `test-plan.md:206-214`: the deferred existing-scenario list is explicit. The `backend--task` sidecar contains the close requirement/state matrix; the `frontend--field-ai` sidecar is stale on the five-state layout, and the plan already records that follow-up.
- `test-plan.md:222-226`: the `backend--task-user` sidecar gap remains accurately disclosed while the requirement is mapped directly here.

## Scenario Audit

| Capability | Scenario | Result | Evidence |
|---|---|---|---|
| backend--task | 申请后审核通过 | OK with caveat | `TaskCloseReviewTest.java:23-37` asserts pending→closed, completed time, assignee set, and completion-rate movement; the plan now says name/detail are not compared. |
| backend--task | 申请后审核驳回 | OK | `TaskCloseReviewTest.java:39-49` compares full detail before/after rejection and allows another request. |
| backend--task | 禁止越权或重复申请 | OK | Creator self-review is covered by `closureRequires...`; the highest-role test is now correctly described as same-level top-role review, not self-review. |
| backend--task | 完成时间 | OK | `TaskCloseReviewTest` and `TaskLifecycleContractTest.java:71-82` assert pending null and closed fixed-clock completion. |
| backend--task | 取值不越界 | OK | `TaskSchemaContractTest.java:36-43`, `:45-68`, and the query validation test. |
| backend--task | 状态转换矩阵 | OK with sidecar note | Close-specific rows are mapped; the full 18-item matrix is delegated to `openspec/specs/backend--task/test-plan.md`, which contains it. |
| backend--task | 待关闭任务拒绝编辑类动作 | OK | `toBeClosedTagWriteRejected` (empty tags) plus `toBeClosedTagWriteRejectsAndKeepsRelations` (non-empty tags, full detail, tag set) are now both mapped. |
| backend--task | 已关闭任务是生命周期终点 | OK | `TaskClosedLifecycleTest` covers edit/resubmit/review/terminate/assignees and detail equality; `AnnotationMysqlTest` covers tag add/editable. |
| backend--task | 已关闭任务仍可逻辑删除 | OK | `TaskDeletionTest.java:76-91` and `TaskClosedLifecycleSqliteTest.java:148-158`. |
| backend--task | 关联人与标签变更同样重新判定 | OK | `assigneeChangeReopensReview`, `editingTagsReopensReview`, `assigneeReorderAndDuplicateReplayDoesNotRejudge`. |
| backend--task | 原样重放不触发重新判定 | OK | The tag replay test is now mapped; content/assignee replay were already mapped. |
| backend--task | 审核驳回不增加完成任务数 | OK | `TaskCompletionRateTest.java:34-46`. |
| backend--task | 完成率排除未进入执行的任务 | Partial, note needed | Backend zero-denominator/rate-null is asserted; “不显示 0%” is a UI behavior left to the sidecar. |
| backend--task | 待关闭计入执行阶段分母 | OK (current-only) | Backend pending-close executable/completed and frontend stats model; explicitly marked current-main-only. |
| backend--task | 待关闭任务的动作按状态失败 | OK | Edit/resubmit/terminate/replace/disable/duplicate/tag 409 and FORBIDDEN are covered across the named tests. |
| backend--task | 已关闭任务的动作按权限与状态分别失败 | OK | `TaskClosedLifecycleTest` covers 403/404/409; `TaskMutationAtomicityMysqlTest` covers tag distinctions and relation preservation. |
| backend--task | 并发审核只有一个成功 | OK | `losingConcurrentReviewGetsStateConflict`, `opposingConcurrentDecisionsHaveOneWinnerAndOneResult`, `reviewedTaskCannotBeReviewedAgain`. |
| backend--task | 越界取值被拒 | OK | `unknownEnumValueIsValidationFailure` and five-state schema/CHECK assertions. |
| backend--task | 待审核任务不能被删除 | Partial, disclosed | `TaskDeletionTest.java:47-59` asserts status/disabled/readability; the plan now explicitly says content/relations are not compared. |
| backend--task | 已驳回任务不能被删除 | OK | `TaskDeletionTest.java:61-73`. |
| backend--task | 进行中任务仍可删除 | OK | `TaskDeletionTest.java:19-30`. |
| backend--task | 已关闭任务仍可删除 | OK | `TaskDeletionTest.java:75-91` and SQLite relation invalidation. |
| backend--task | 无权者先被权限拒绝 | OK | `employeeCannotDeleteAnotherCreatorsTask` and `missingTaskIsNotReportedAsSuccessfulDeletion`. |
| backend--task-user | 待关闭替换关联人 | OK | `pendingClosureRejectsMutationDeletionAndDuplicateRequest` and `approvalCloses...`; sidecar gap disclosed. |
| frontend--field-task-detail | 创建者申请关闭 | OK | `task_detail_page_test.dart:935-959`. |
| frontend--field-task-detail | 上级审核关闭申请 | OK | `task_close_review_test.dart:29-108`. |
| frontend--field-task-detail | 不按上级账号数量推断审核状态 | OK | Page and API tests. |
| frontend--field-task-detail | 已关闭任务没有后续动作 | OK | Page/controller/delete-entry tests. |
| frontend--field-task-detail | 待审核不冒充进行中 | OK | Page test iterates all five statuses; API test covers suppression. |
| frontend--field-task-detail | 进度不换算百分比 | OK | No `%` and truthful status labels. |
| frontend--field-task-detail | 待审核详情没有删除入口 | OK | Page and close-review tests. |
| frontend--field-task-detail | 已驳回详情没有删除入口 | OK | Page test. |
| frontend--field-task-detail | 进行中与已关闭仍可删除 | OK | Page test and delete action test. |
| frontend--field-task-detail | 服务端状态冲突不当作删除成功 | OK | Page and time/limits tests. |
| frontend--field-ai | 截止任务计数排版 | OK | `field_ai_page_test.dart:466-504`; sidecar stale note retained. |
| frontend--field-ai | 按所选自然月呈现完成率 | OK with scope note | Stats-model tests cover the denominator; page/month selection is in the sidecar. |
| frontend--field-ai | 未在本文件重复的既有场景 | Deferred | Sidecar mapping; two pending cross-spec items are explicitly not claimed as covered. |
| frontend--field-home | 首页独立待审核入口 | Not mapped by design | Superseded by the notification-center requirement. |
| frontend--field-home | 公司十大任务展示本人即将到期任务 | Deferred | Still current; sidecar covers it; the plan's wording is now correct. |

## Verdict

VERDICT: APPROVE
