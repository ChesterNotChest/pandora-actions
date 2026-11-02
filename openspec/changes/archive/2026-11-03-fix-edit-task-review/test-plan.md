# Test Plan

## backend--task

### Requirement: 任务状态

#### Scenario: 状态转换矩阵

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 分别断言创建（员工/部门老总/团队长/顶级职位）进入待审核或进行中、待审核接受与驳回、驳回后重提进入待审核或进行中、进行中实际编辑在需要/不需要审核时的两种去向、关闭申请审核通过/驳回、待关闭拒绝编辑类动作与标签增删拒绝、已关闭拒绝后续动作（含已关闭标签写入 409）、无实际上级账号仍按职位判定。
- Coverage note: 未新增单一矩阵驱动测试；矩阵是合取合同。待关闭标签增删由 `toBeClosedTagWriteRejected` 覆盖；标签免审由 `tagEditOnNoReviewCreatorStaysInProgress` 覆盖；已关闭标签移除/关系保持、内容免审分支仍为部分覆盖或 `[ ]`；不声称所有转换行均已完整断言。

#### Scenario: 状态取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::contractIncludesClosureStateAndReviewSemantics
- Assertion scope: 创建用例断言待审核/进行中，审核驳回用例断言已驳回，关闭审批用例断言待关闭与已关闭的实际返回值；契约测试只断言 OpenAPI 文本包含关闭状态语义，不证明运行时返回值。
- Coverage note: 五个状态的实际返回值由前四个用例覆盖；`TaskCloseContractTest` 仅文档文本存在性，不作为运行时状态证明，不再把它算作 CLOSED 的运行时证据。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::pendingTaskCannotBeTerminated
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::peersCannotReviewEachOther
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::subordinatesCannotReviewSuperiors
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingCannotBypassReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associationDoesNotGrantCreatorCriterionActions
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
- Assertion scope: `pendingTaskCannotBeTerminated` 断言创建者终止待审核任务失败且状态仍为待审核；`peersCannotReviewEachOther` 实际断言管理员不能审核创始人创建的任务；`subordinatesCannotReviewSuperiors` 断言下级不能审核上级；`editingCannotBypassReview` 断言一般编辑不改写待审核状态；`associationDoesNotGrantCreatorCriterionActions` 断言关联不产生审核资格；`acceptMovesPendingToInProgress` 断言严格更高职位的上级可以接受。
- Coverage note: 直接审核拒绝、编辑绕过与关联绕过分别由不同用例覆盖；`peersCannotReviewEachOther` 的用例名与实际管理员/创始人构造不完全一致，本台账按实际断言描述；未新增完整审核资格矩阵测试。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::onlyCreatorCanResubmit
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingRejectedTaskKeepsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitPreservesOriginalContentAndRelations
- Assertion scope: 现有用例断言同一任务 id、更新后的名称、待审核或进行中的去向，非创建者不能重提，一般编辑不改写已驳回状态；原文与关联关系保留没有显式断言，计划用例将断言原详情与关联不变。
- Coverage note: “保留原文及关联”的断言尚缺，标为 `[ ]`；不把 id 相同外推为内容与关联保留。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingContentReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::contentEditAuditUsesReopenedStatus
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentEditOnNoReviewCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 内容或关联人实际变化后，需要审核的创建者进入待审核，免审创建者的关联人路径保持进行中；`tagEditOnNoReviewCreatorStaysInProgress` 断言免审创建者的标签编辑保持进行中；MySQL 用例断言返回状态与审计详情记录重审后的状态。
- Coverage note: 标签免审分支已覆盖；内容免审分支仍标为 `[ ]`；本条不把关联人/标签覆盖外推为内容免审覆盖。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeUsesCurrentRoleWhenReviewBecomesRequired
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview
- Assertion scope: `currentRoleAppliesOnlyToLaterSubmissions` 断言职位变化不改写既有任务，只影响后续创建；`contentChangeUsesCurrentRoleWhenReviewBecomesRequired` 断言后续编辑按新职位重判；`resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview` 断言晋升后重新提交按当前职位进入进行中。
- Coverage note: 既有状态不追溯由创建用例断言；重新提交与编辑两条后续路径分别由两个用例覆盖，未把创建用例外推为全部路径。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 关联人集合实际变化后，需要审核的创建者回到待审核，免审创建者的关联人路径保持进行中；`editingTagsReopensReview` 断言任务标签新增和移除都回到待审核，重复增删保持进行中；`tagEditOnNoReviewCreatorStaysInProgress` 断言免审创建者标签编辑保持进行中。
- Coverage note: 关联人需审/免审与标签需审/免审均已覆盖；不再保留标签免审缺口。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::unchangedAssigneeSetDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::unchangedContentDoesNotReopenReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeOrderOrDuplicateDoesNotRejudge
- Assertion scope: 内容未变、关联人集合未变、标签重复增删时保持进行中；关系层用例断言换序重放 `changed=false`、重复项被去重；任务层关联人换序/重复的端到端状态断言尚未创建。
- Coverage note: 空集重放、关系层换序/去重、标签重复增删已覆盖；关联人端到端换序/重复标为 `[ ]`。

#### Scenario: 待关闭任务拒绝编辑类动作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: `pendingClosureRejects...` 断言待关闭任务拒绝一般编辑、重提、替换关联人、逻辑删除与重复申请；批准/驳回用例断言关闭审核仍可用；`toBeClosedTagWriteRejected` 断言标签增删返回 409、标签集合为空、状态仍待关闭，但未比较内容/关联人/完成时间或保留非空已有标签。
- Coverage note: 编辑、关联人、删除、审核与标签增删拒绝路径已覆盖；内容/关联人/完成时间不变与非空已有标签保留仍为缺口。

#### Scenario: 已关闭任务是生命周期终点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::closedTaskIsFinal
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 已关闭任务拒绝编辑、重提、审核、终止与关联人变更，内容、完成时间与关系保持不变；标签变更只有 `AnnotationMysqlTest::historicalAndClosedTargetsAllowCommentsButNotTags` 的添加 409/`editable=false` 证据，移除与关系保持尚未断言。
- Coverage note: 标签移除、403/404 分支与失败后关系保持未在本场景断言，见“已关闭任务的动作按权限与状态分别失败”的 `[ ]` 映射；不把添加 409 外推为完整标签覆盖。

#### Scenario: 已关闭任务仍可逻辑删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedTaskCanStillBeLogicallyDeleted
- Assertion scope: 已关闭任务仍可按既有逻辑删除合同标记删除，不被当作编辑或重新打开。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::assigneeEditAfterConcurrentApprovalReadsCurrentStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::taskClosedWhileWaitingForUserLockIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::replaceAssigneesAndTaskDeletionDoNotDeadlock
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::editSeesConcurrentlyTerminatedState
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::editReadsTaskUnderRowLock
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::contentEditAfterConcurrentApprovalReadsCurrentState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editAfterConcurrentDeletionReturnsNotFound
- Assertion scope: 关联人路径断言等锁期间待审核变进行中后按当前状态成功重判、等锁期间关闭时返回 `STATE_CONFLICT` 且关系不变；内容路径断言锁读时已关闭的冲突，`editReadsTaskUnderRowLock` 断言内容编辑和重判都走锁定读取；删除并发用例只断言最终任务逻辑删除、无有效关联，不单独断言编辑读到的错误码。
- Coverage note: 关联人成功/冲突、删除并发清理、内容锁定读取已覆盖；内容成功分支与“删除后编辑返回 `NOT_FOUND` 且无半写”标为 `[ ]`；`replaceAssigneesAndTaskDeletionDoNotDeadlock` 只证明不死锁/关系清理，不是重判或错误码断言。`newActiveAssigneeAfterPreLockReadIsRejected` 与 `assigneeReplayComparesCurrentSetInsideTaskLock` 属于关联集合并发，已移到“关联人实际变化触发重判”。标签锁前状态变化映射在 `backend--tag-target` 下，标为 `[ ]`。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::rejudgeRaceIsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::rejudgeRaceRollsBackSuccessAuditAndAppendsFailureAudit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::assigneeRejudgeRaceRollsBackSuccessAuditAndAppendsFailureAudit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditStateRaceRollsBackSuccessAuditAndAppendsFailureAudit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::rejudgeRacePreservesCommittedStateAction
- Assertion scope: 现有服务层用例只断言条件更新竞争返回 `STATE_CONFLICT`；计划用例分别断言内容、关联人、标签写回滚且无同事务成功审计，失败审计按 `backend--admin-audit-log` 独立追加，以及竞争事务已提交的状态动作仍被保留。
- Coverage note: 条件更新冲突的异常已覆盖；成功审计回滚、失败审计独立追加与“已提交状态动作不被覆盖”均标为 `[ ]`，不声称审计表完全无新增。

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 任务失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::validationFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unexpectedIsInternalErrorWithoutLeaks
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
- Assertion scope: HTTP 层分别断言 400/404/403/409/500 与对应 code、字段定位；`unexpectedIsInternalErrorWithoutLeaks` 断言无堆栈/异常类名，`forbiddenFamily`/`notFoundFamily` 断言两者可区分；服务层断言无权限与不存在可区分且不泄露任务内容。表格触发条件未由单一测试逐行覆盖。
- Coverage note: 错误族与 HTTP 映射已覆盖；表格逐行触发条件分散在任务、标签、关闭等场景，不能把本条单测外推为整表完整证明。

#### Scenario: 越界取值被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unknownEnumValueIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::wrongQueryParameterTypeIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::statusWriteOutOfRangeIsValidationFailure
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::statusConstraintRejectsOutOfRange
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::sourceIsNotStoredColumn
- Assertion scope: `unknownEnumValueIsValidationFailure` 发送的是审核决定枚举 `MAYBE`，只断言 400 与 `VALIDATION_FAILED`，不涉及状态/来源且不证明字段定位；`wrongQueryParameterTypeIsValidationFailure` 断言查询参数 `status=NOT_A_STATUS` 返回 400、`VALIDATION_FAILED` 且 `$.error.fields.status` 存在，是查询参数状态的有限证据；`sourceIsRelativeToTheViewer` 断言来源按查看者派生。写入状态越界、写入字段定位、来源不落列及任务/关联未写入均尚无断言。
- Coverage note: 枚举、查询参数与来源派生有有限证据；写入状态校验、状态数据库约束、来源不落列分别标为 `[ ]`。来源由读取上下文派生，不新增来源列，也不把 `statusConstraint...` 解释为来源约束。

#### Scenario: 无权限与不存在相区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::onlyCreatorCanTerminate
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
- Assertion scope: `onlyCreatorCanTerminate` 断言管理员不能终止员工创建的进行中任务，返回 `FORBIDDEN` 且任务仍为进行中；`forbiddenIsDistinctFromMissingAndLeaksNothing` 断言不存在与无权 code 不同且不泄露任务内容；`TaskApiTest` 的 notFound/forbidden 用例只覆盖详情读取的 HTTP 错误映射，不替代终止操作的权限断言。
- Coverage note: 终止权限由 `onlyCreatorCanTerminate` 覆盖，HTTP 错误族由详情读取用例覆盖；没有单一用例同时断言终止 HTTP 403 与文案不泄露，若需端到端逐项证明应新增用例。

#### Scenario: 已关闭任务的动作按权限与状态分别失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskKeepsForbiddenForUnauthorizedCallers
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::missingTaskIsNotFoundForClosedActions
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::closedTaskTagWriteKeepsRelations
- Assertion scope: 生命周期用例断言已关闭任务对编辑、重提、审核、终止与关联人变更的 403/404/409 区分；`historical...` 只断言已关闭任务标签写入返回 409 且 `editable=false`。标签写入的 403/404 分支、移除标签与失败后关系保持尚无断言。
- Coverage note: 生命周期错误分支已覆盖；标签 403/404、移除与关系保持标为 `[ ]`，不把 `editable=false` 外推为完整标签错误族证明。

#### Scenario: 待关闭任务的动作按状态失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::closureRequiresCreatorAndIndependentStrictSuperior
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: `pendingClosureRejects...` 断言待关闭任务拒绝一般编辑、重提、终止、关联人替换、逻辑删除与重复申请；`approval...` 断言接受关闭申请后转为已关闭并记录完成时间；`rejection...` 断言驳回后恢复进行中且可再次申请；`closureRequiresCreator...` 断言关闭申请仅创建者可发起、创建者本人不能审核自己的申请，但未构造其他同级审核者；`toBeClosedTagWriteRejected` 断言待关闭任务标签增删均返回 409、标签集合为空、状态仍待关闭，但未比较内容/关联人/完成时间，也未验证非空已有标签保留。
- Coverage note: 待关闭编辑/关联/删除、标签增删拒绝与关闭审核接受/驳回已覆盖；标签请求前后的内容/关联人/完成时间保持及非空已有标签保留仍为缺口；严格职位边界未由 `closureRequiresCreator...` 单独证明。

#### Scenario: 并发审核只有一个成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::concurrentReviewHasOneWinnerAndPreservesDecision
- Assertion scope: 现有用例注入条件更新竞争，调用一次审核并断言返回 `STATE_CONFLICT`、任务仍为待审核；未发起两个真实并发审核，也未断言获胜决定被保留。
- Coverage note: 单请求条件更新失败已覆盖；双请求一成功一冲突及获胜决定保留标为 `[ ]`。

#### Scenario: 持久化失败不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::creationPersistenceFailureReturnsInternalError
- Assertion scope: 初始标签关系写入失败时 SQLite 真实事务回滚任务与标签关系；已关闭/非法变更失败后任务与关系不被改写；两者都没有断言创建持久化失败返回 `INTERNAL_ERROR`/HTTP 500。
- Coverage note: 标签关系回滚与失败变更回滚已覆盖；创建持久化失败的错误响应、通用任务/关联提交失败注入均标为 `[ ]`，不把回滚证据外推为错误映射证明。

## backend--task-user

### Requirement: 关系写入不能绕过任务审核

#### Scenario: 无权限修改关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
- Assertion scope: 无任务增改权限时返回 `FORBIDDEN`，已有有效关联人集合不变。
- Coverage note: 该用例只断言错误码与关联人集合，未单独比较任务内容或任务状态；不把“关系未变”外推为任务所有字段均未变。

#### Scenario: 关联写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationWithUnknownAssigneeWritesNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsUnknownAssignee
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeRelationWriteFailureRollsBackTask
- Assertion scope: 创建时关联端不存在返回 `NOT_FOUND` 且任务仓储为空；替换时关联人不存在返回 `NOT_FOUND` 且不写入关系；真实关系保存失败后任务与关系整体回滚尚无断言，计划用例将覆盖。
- Coverage note: 现有两个用例分别覆盖创建前关联端校验与替换前关联人校验；关系保存中途失败的提交边界标为 `[ ]`，不声称已覆盖。

#### Scenario: 关联人实际变化触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::taskClosedWhileWaitingForUserLockIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::assigneeReplayComparesCurrentSetInsideTaskLock
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::newActiveAssigneeAfterPreLockReadIsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::assigneeRejudgeAndRelationCommitAtomically
- Assertion scope: 集合实际变化后，需要审核的创建者回到待审核，免审创建者保持进行中；并发关闭时关系不被半写；`assigneeReplayComparesCurrentSetInsideTaskLock` 断言等锁期间集合被改变后，锁内比较识别为编辑并触发重判；`newActiveAssigneeAfterPreLockReadIsRejected` 断言锁后出现未加生命周期锁的新关联人时整次拒绝并保持并发关系。
- Coverage note: 集合变化、锁内比较与新关联人拒绝已覆盖；同一事务成功提交的显式断言仍未创建，标为 `[ ]`。

#### Scenario: 关联人原样重放不触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::unchangedAssigneeSetDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeOrderOrDuplicateDoesNotRejudge
- Assertion scope: 同一集合原样重放保持进行中；关系层换序重放 `changed=false`，重复项被去重；任务层换序/重复的端到端状态断言尚未创建。
- Coverage note: 关系层换序/去重已覆盖；端到端任务状态断言标为 `[ ]`。

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangesDoNotResubmitPendingOrRejectedTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadCanReplaceAssigneesThroughAssociation
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneesReadAndWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
- Assertion scope: 关系层断言整组替换的关联人与 `changed`；任务层断言集合变化后的状态去向，待审核/已驳回不被隐式重开；`editingAssigneesReopensReview` 断言关联人端点不改写名称、详情、开始/截止时间；`departmentHeadCanReplaceAssigneesThroughAssociation` 断言有增改权限的关联人可整组替换；HTTP 层只断言关联人端点与响应字段。
- Coverage note: `relationWriteDoesNotChangeTaskStatus` 使用免审创建者，只证明最终仍为进行中，不能区分“未执行重判”与“重判后同值”；不能把它当作关系层无审核副作用的证明。内容/起止时间不变已由 `editingAssigneesReopensReview` 覆盖。

#### Scenario: 关联人写入不授予审核资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associationDoesNotGrantCreatorCriterionActions
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationQualificationCannotBeRaisedByAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
- Assertion scope: 成为关联人不能获得超出权限矩阵的编辑/审核资格：团队长在创建者准则下不能越权；部门老总经关联可获得增改权（见 `departmentHeadCanReplaceAssigneesThroughAssociation`）；同一次替换实际改变需要审核创建者的集合时仍按任务规则重判。
- Coverage note: 权限断言覆盖特定角色与准则，不把团队长负例外推为所有角色均不能获得编辑资格；状态断言由其他 rows 覆盖。

#### Scenario: 关联人变化后响应返回重判状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserApiTest.java::assigneesReadAndWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
- Assertion scope: 进行中任务集合实际变化且创建者需要审核时，服务层用例断言关联人与 `PENDING_REVIEW`；MySQL 用例断言返回状态、重放状态及关联人端点不改写名称/详情/起止时间；HTTP 用例使用预设响应，只断言接口形状与状态字段。
- Coverage note: HTTP 用例不能替代服务端重判；MySQL 用例未显式断言关联人集合，关联人字段由服务层用例补足；内容/起止时间不变已由 MySQL 用例断言。

## backend--tag-target

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesTodayOnly
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::closedTaskTagRejectionKeepsRelations
- Assertion scope: `historicalAndClosed...` 断言历史日志与已关闭任务的 `editable=false` 且写入返回 409；`journalTagWrite...` 断言仅有查看资格时写接口 403；`journalTagEligibilityUsesTodayOnly` 断言历史日期失败后日志标签关系数量不变；`viewOnlyUser...` 断言任务/日志只读用户 `tag-editable=false` 且写接口 403。已关闭任务失败后标签关系不变尚无显式断言。
- Coverage note: 403 由查看资格用例覆盖，409 由历史/已关闭用例覆盖；已关闭任务的关系保持不变标为 `[ ]`，不把 `editable=false` 外推为关系未变。

#### Scenario: 待关闭任务不可修改标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: 对待关闭任务添加或移除标签返回 409，标签集合为空、任务状态仍为待关闭；该用例未比较标签请求前后的任务内容、关联人、完成时间，也未验证非空已有标签被保留。
- Coverage note: 标签增删拒绝、空集合与状态保持已覆盖；内容/关联人/完成时间不变及非空已有标签保留仍为缺口。

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesTodayOnly
- Assertion scope: 只有当前业务日日志可增删标签，D-1/D-2 只读；仅有查看资格时写接口 403，但仍可读取已有标签。

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
- Assertion scope: `viewOnlyUser...` 断言今天日志仅有查看资格时 `tag-editable=false`、写接口 403，且读回空集合；`journalTagWriteRequiresTodayAndViewOnlyCanRead` 先建立并标记一个标签，再断言仅有查看资格的用户能读到该标签且写入返回 403。
- Coverage note: 查看资格、403 与非空已有标签只读由两条用例联合覆盖，不再另列计划测试。

#### Scenario: 刚补写的历史日志不可再加标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagAddRejected
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledD2TagEditRejected
- Assertion scope: `backfilledJournalTagEditsRejected` 调用 helper 断言补写后的 D-1 日志资格为 false、移除标签返回 409，原文与已有标签关系不变；添加标签与 D-2 分支没有独立断言。
- Coverage note: `backfilledJournalNormalTagEditsRejected` 与 `backfilledJournalTagEditsRejected` 共用同一 helper，不能计作互补覆盖；添加标签与 D-2 标为 `[ ]`。

#### Scenario: 跨业务日后标签资格立即失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilityRollsBackAcrossMidnight
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilityRollsBackKeepsExistingTag
- Assertion scope: 操作跨到下一业务日后事务内复核拒绝写入，新标签未落库（标签集合为空）且正文不变；该日志初始没有标签，未证明已有非空标签关系被保留。
- Coverage note: 拒绝写入、新标签未落库与正文不变已覆盖；非空已有标签保留标为 `[ ]`。

#### Scenario: 创建任务时随请求建立首次关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask
  - [ ] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::relationWriteFailureRollsBackTask
- Assertion scope: 成功路径断言初始标签有序、去重且任务与关系同时存在；权限用例断言 `FORBIDDEN` 且不写任务/关系；`TaskInitialTagMysqlTest::invalidOrDisabled...` 只证明未知/停用标签在任务保存前被校验拒绝且无新增；`TaskInitialTagSqliteTest::relationWriteFailure...` 注入标签关系保存异常，证明任务与标签关系回滚；MySQL 下写入后失败的回滚尚无断言。
- Coverage note: SQLite 注入失败证明任务与标签关系回滚；MySQL 用例是写入前校验拒绝，不是事务回滚证据；MySQL 写入后失败标为 `[ ]`。内存关系失败用例只断言关系为空，不单独证明任务回滚。“不需要任务先取得 id”由服务层直接创建关系覆盖，未做页面级断言。

#### Scenario: 任务标签实际变化触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditDoesNotRewriteTaskContentRelationsOrReport
- Assertion scope: `editingTagsReopensReview` 断言标签新增/移除后的任务状态、标签关系实际写入与移除、重复增删不重判，并断言名称/详情/起止时间不变；`tagEditOnNoReviewCreatorStaysInProgress` 断言免审创建者标签编辑保持进行中。关联人与 AI 报告不变尚无显式断言。
- Coverage note: 任务状态、标签关系持久化/重放、免审分支与任务文本字段已覆盖；关联人与 AI 报告不变标为 `[ ]`。

#### Scenario: 任务标签原样重放不触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: `editingTagsReopensReview` 断言重复添加已有效标签、重复移除已不存在的标签保持进行中，重放前后标签关系集合不变。
- Coverage note: 任务状态与标签关系集合未变均已覆盖。

#### Scenario: 日志标签不触发任务状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview
- Assertion scope: 对当天日志添加和移除标签后，日志标签关系实际变化，任务仍为进行中，未触发任务重审。
- Coverage note: 日志标签增删对任务状态的负路径由该 MySQL 用例覆盖；不再依赖只证明日志标签写入成功的 `AnnotationMysqlTest` 用例。

#### Scenario: 标签重判按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditAfterConcurrentStatusChangeUsesCurrentState
- Assertion scope: 标签写入等锁期间任务状态变化后，按锁内当前状态判定；仍可编辑则重判，已不可编辑则返回 `STATE_CONFLICT`。
- Coverage note: 锁前状态变化的成功/冲突分支标为 `[ ]`；现有 `AnnotationMysqlTest::tagEligibilityRollsBackAcrossMidnight` 只覆盖跨业务日资格回滚，不覆盖任务状态并发判定，不能替代本场景。

#### Scenario: 标签重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditStateRaceRollsBackSuccessAuditAndAppendsFailureAudit
- Assertion scope: 标签写入后因任务状态并发变化而重判失败时返回 `STATE_CONFLICT`，标签关系与同事务成功审计回滚；失败审计按既有合同独立追加，不留下半写。
- Coverage note: 该测试尚未创建，标为 `[ ]`；现有 `AnnotationMysqlTest::tagEligibilityRollsBackAcrossMidnight` 只覆盖跨业务日资格失败回滚，不覆盖任务状态冲突与审计追加。

## frontend--field-task-detail

### Requirement: 任务详情按变更范围选择写入端点

#### Scenario: 仅修改关联人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：按一般编辑保存，不重提且状态保持已驳回
- Assertion scope: 仅改关联人只调用 `assignees`，不调用内容/重提；页面按服务端返回的已驳回状态显示提示。
- Coverage note: 现有用例只覆盖已驳回返回；待审核与进行中返回由下列场景补齐。

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：进行中保存返回待审核时按返回状态提示
- Assertion scope: 保存后页面主状态区显示待审核、不再显示进行中，提示文案为“已保存关联人，当前状态：待审核。”，且只调用关联人端点。
- Coverage note: 页面状态与提示由同一条用例断言，fake 已支持注入 `assigneeStatus`。

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：原样保存返回进行中时按返回状态提示
- Assertion scope: 服务端返回进行中时页面主状态区仍显示进行中、不显示待审核，提示状态取自响应。
- Coverage note: 页面状态与提示由同一条用例断言，fake 已支持注入 `assigneeStatus`。

### Requirement: 任务详情支持多标签且独立保存标记

#### Scenario: 多标签保存

- Test/check:
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::连续选择多标签，移除首个再添加时排在末尾
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::多标签保存首标签驱动主体颜色
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::标签保存不调用任务内容或重提接口且内容不变
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::标签实际变化后按服务端返回状态提示
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::标签保存失败保留任务编辑草稿
- Assertion scope: `annotation_sections...` 断言多标签选择、移除后重新添加的集合与顺序；`tag_color...` 断言配色函数、任务状态不决定主体底色及文字对比，但两者都没有断言任务主体颜色实际取自所选首标签，也不比较保存前后的任务内容。页面级端点选择、任务内容不变、状态更新、失败保留草稿均未断言。
- Coverage note: 标签集合/顺序与颜色函数已覆盖；首标签驱动主体颜色、页面级端点选择与任务内容不变、状态更新、失败保留草稿标为 `[ ]`。

#### Scenario: 新建任务随创建一次提交标签

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce
  - [ ] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_initialTagsCreateNavigatesToDetail
  - [ ] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_initialTagsCreateDoesNotCallOrdinaryTagEndpoint
- Assertion scope: 现有用例断言 `create` 只调用一次、`initialTags` 按选择顺序携带两个标签、创建回调得到非空 id、没有错误提示；未断言成功后导航到详情页，也未统计普通标记接口调用次数。
- Coverage note: 一次创建携带有序初始标签已覆盖；“成功后进入详情”和“不再补发普通标记请求”标为 `[ ]`；同一事务写入由后端创建合同/`backend--tag-target` 覆盖，不在页面测试中重复断言。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError
  - [ ] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_initialTagFailureDoesNotCreateTwice
- Assertion scope: 现有用例断言创建失败后保留已选标签、任务名称与字段错误；未显式断言 `create` 调用次数仍为一次。
- Coverage note: 表单保留与错误显示已覆盖；“不触发第二次创建”标为 `[ ]`。
