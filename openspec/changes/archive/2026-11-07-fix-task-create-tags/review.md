# Plan Review

## Review Record

- Change: `fix-task-create-tags`
- Reviewer: independent fresh-context reviewer (read-only)
- Access: `git fetch --all --prune` completed with exit 0 before this re-review. Worktree HEAD is `0469af59`; the branch is 2 commits behind and 3 ahead of `origin/dev` (`20ecf7f4`), and the worktree contains unrelated dirty files, so this review is limited to the on-disk change artifacts and test source at HEAD. This file is the only write.
- Reviewed plan: the updated `test-plan.md`, `proposal.md`, `design.md`, and all three `specs/**/spec.md` deltas; checked against actual test source and the current main specs. `tasks.md`/`verification.md` were not used as mapping evidence.
- Schema note: the change's `.openspec.yaml` still declares `schema: spec-driven`; this review applies the Anvil test-plan/review contract because that is the user's explicit scope. The review is manual; the CLI does not enforce the Anvil gate.
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.
- This review supersedes the earlier revision request on the table-form plan. The rewrite now uses the Anvil mapping structure and addresses the stale audit row, the missing `backend--tag-target` section, the first-tag-color test, and the missing frontend flow assertions.

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:107-113`: the scenario says `POST /api/tasks`, but its listed tests are service-level (`TaskInitialTagTest`, `TaskLifecycleContractTest`, `TaskInitialTagMysqlTest`). `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createPassesInitialTagsToService` is the HTTP pass-through test and is currently only implied. Add it to this scenario, or say “服务层 create” and leave the controller pass-through to the auxiliary evidence.
- `test-plan.md:86-91`: the Assertion scope says today's journal creator “可增删标签”, but the listed `journalTagWriteRequiresTodayAndViewOnlyCanRead` only adds a tag. `journalTagEligibilityUsesCreationWindow` removes and re-adds (within the window) and is mapped under the previous scenario. Narrow this scope to “可添加” or add the removal test here.
- `test-plan.md:128-132`: “任务内容不被日志标签端点改写” is not asserted by `TaskEditReviewMysqlTest::editingJournalTagsDoesNotReopenTaskReview`; that test asserts journal tag relations and task status only. Narrow the scope or add a content assertion.
- `test-plan.md:93-98`: the `[X]` row for “刚补写的历史日志不可再加标签” maps only the post-window test. The Coverage note correctly says the old “刚补写即不可再加” wording is superseded; keep that note so the check is not read as the old scenario having passed.
- `test-plan.md:100-105`: the `[ ]` row for “跨业务日后标签资格立即失效” correctly records an obsolete rule contradicted by the current 24-hour-window tests. It is not an uncovered current requirement.
- `test-plan.md:134-139`: the `[ ]` row for “标签重判按锁内当前状态判定” correctly records a current, tag-specific coverage gap. The content/assignee lock tests are not extrapolated to tags.
- `test-plan.md:219-224`: the auxiliary evidence correctly removes the stale `AuditDetailPolicyTest`/`initialTagCount` mapping and notes that the screenshot and contract-string checks are not behavior assertions.

## Scenario Audit

| Capability | Scenario | Result | Evidence |
|---|---|---|---|
| backend--task | 选中已有标签随创建保存并保序 | OK | `TaskInitialTagTest.java:32-54` asserts order/relations; `TaskLifecycleContractTest.java:263-274` asserts first-tag color; MySQL asserts persisted order. |
| backend--task | 重复标识去重且保持首次出现顺序 | OK | Service test `[B,A,B]` and MySQL selection order 1/2. |
| backend--task | 未选标签不建立关系 | OK | `omittedOrEmptyInitialTagsWriteNoRelations`; MySQL `omittedInitialTagsCreatesTaskWithoutRelations`. |
| backend--task | 未知或停用标签整体失败 | OK | `unknownOrDisabledInitialTagFailsBeforeTaskWrite`, `nonPositiveInitialTagFailsBeforeTaskWrite`, MySQL `invalidOrDisabledInitialTagRollsBackTask`. |
| backend--task | 创建权限不因初始标签放宽 | OK | `initialTagsCannotBypassTaskCreatePermission` asserts `FORBIDDEN` and no task/relations. |
| backend--task | 标签写入失败不留半写任务 | OK | Service test only checks relations; SQLite test proves task + relation rollback; Coverage note says exactly this. |
| backend--tag-target | 查看不等于标记资格 | OK | `journalTagWriteRequiresTodayAndViewOnlyCanRead`, `viewOnlyUserHasFalseTagEditableAndForbiddenWrite`, `historicalAndClosedTargetsAllowCommentsButNotTags`. |
| backend--tag-target | 待关闭任务不可修改标签 | OK | Both empty-tag and non-empty-tag MySQL tests; non-empty case checks full detail and tag set. |
| backend--tag-target | 日志正文与标签使用相同修改窗口 | OK, old D-1 ban superseded | Current tests cover within-window and post-window behavior; Coverage note says the delta's absolute D-1/D-2 ban was replaced by the 24-hour model. |
| backend--tag-target | 当天日志正文与标签使用同一编辑状态 | OK (minor scope note) | View-only 403/readable and owner add are asserted; “可增删” is not fully asserted by the listed test. |
| backend--tag-target | 刚补写的历史日志不可再加标签 | OK for post-window only | `backfilledJournalTagEditsRejectedAfterWindow`; the old “immediately cannot add” wording is explicitly marked superseded. |
| backend--tag-target | 跨业务日后标签资格立即失效 | Expired | `[ ]` with `tagEligibilitySurvivesMidnightWithinWindow` and `journalTagEligibilityUsesCreationWindow` showing the current 24-hour rule; correctly not claimed as current coverage. |
| backend--tag-target | 创建任务时随请求建立首次关系 | OK (minor scope note) | Service + lifecycle + MySQL tests; HTTP pass-through is implied but `TaskApiTest::createPassesInitialTagsToService` is not listed. |
| backend--tag-target | 任务标签实际变化触发重判 | OK | `editingTagsReopensReview` and `tagEditOnNoReviewCreatorStaysInProgress`. |
| backend--tag-target | 任务标签原样重放不触发重判 | OK | `editingTagsReopensReview` asserts add → replay → remove → replay. |
| backend--tag-target | 日志标签不触发任务状态 | OK (minor scope note) | `editingJournalTagsDoesNotReopenTaskReview` asserts log relations and task status; task content is not compared. |
| backend--tag-target | 标签重判按锁内当前状态判定 | Uncovered | `[ ]`; no tag-specific concurrent-state test exists. The content/assignee tests are correctly not counted as tag coverage. |
| backend--tag-target | 标签重判条件更新失败整体回滚 | OK | `rejudgeFailureRollsBackTagsAndAudit` asserts tags/status rollback and audit split. |
| frontend--field-task-detail | 多标签保存 | OK | `task_detail_annotation_flow_test.dart:173-234` and `:236-264` cover order, first-tag color, server status, only-mark requests, and draft retention; Coverage note admits no field-by-field content comparison. |
| frontend--field-task-detail | 新建任务随创建一次提交标签 | OK | `task_create_tags_test`, `task_create_tags_flow_test.dart:27-119`, and API POST test. |
| frontend--field-task-detail | 初始标签失败不产生重复任务 | OK | `task_create_tags_flow_test.dart:121-180` asserts one create, no success, no retry, no mark call; Coverage note admits detail/assignees were not fixture-filled. |
| frontend--field-task-detail | 入口与选中效果 | OK | Component test plus flow test assert chip color, name, and reopening the picker; screenshot is correctly auxiliary only. |
| frontend--field-task-detail | 只选已有标签且无管理入口 | OK | `newTask_tagPickerOnlySelectsExistingTags`. |
| frontend--field-task-detail | 目录读取失败仍可无标签创建 | OK | `newTask_tagCatalogFailureCanRetryAndCreateWithoutTags`. |
| frontend--field-task-detail | 创建失败保留选择并定位字段 | OK | Component + flow tests; Coverage note admits detail/assignees not asserted. |
| frontend--field-task-detail | 提交中不可修改标签 | OK | `newTask_submittingDisablesTagChanges`. |
| frontend--field-task-detail | 编辑与重提不带初始标签 | OK | PUT and resubmit API tests both assert no `initialTagIds`. |
| auxiliary | Contract/screenshot/stale audit | OK | Contract string and screenshot are correctly demoted to auxiliary evidence; old audit locator is called out as stale. |

## Verdict

VERDICT: APPROVE
