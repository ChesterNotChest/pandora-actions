# Test Plan

本次回溯重建计划；不代表原实施前已有 Anvil 审阅。[X] 仅表示核对源码的映射，不代表运行。未确认的覆盖保持缺口。

## backend--notification

### Requirement: 免审转换产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
- Assertion scope: 真实创建服务保存进行中任务，创建者与有效可见关联人各收到一次通过，无申请或内容更新。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::exemptCreatorPublishesApprovalWithoutReviewRequest
- Assertion scope: 管理员本人创建任务后，内容、关联人和标签实际变化各新增一次通过结果；最终通过通知收件人为变更后 owner/member/added，无申请或内容更新。协作者 mock 用例只证明免审分支通知端口调用，不证明真实职位规则。
- Coverage note: 尚缺最高层操作者编辑低职位创建者任务的三条路径通知联合断言；现有本人任务和 mock 政策不能替代操作者/创建者分离场景。

#### Scenario: 无变化保存不通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
- Assertion scope: 相同内容、相同关联集合及相同标签集合均不增加通过、申请或内容更新事件。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 被驳回后创建者成为免审，内容未变化的重提仍变进行中，只发一次新通过，旧轮次无法处理且无新申请。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
- Assertion scope: 向收件关系仓储注入失败，真实服务创建、编辑和重提均回滚，业务状态/内容、revision、事件和关系不留半成品。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::highestRoleCompletesWithoutReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
- Assertion scope: 管理员和创始人创建后本人验收直接 CLOSED，详情完成时间非空且自审 FORBIDDEN；通知服务单测验证 TASK_CLOSED 正文。
- Coverage note: 尚无任务验收调用链与通知数据库联合断言：自动关闭结果次数、无关闭申请、旧请求失效、收件权限过滤及通知失败整体回滚均未确认；正文单测不能证明这些行为。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::exemptActorApprovesPendingTaskWithoutAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::alreadyPendingDoesNotReplaceExistingNotificationRound
- Assertion scope: 重审协作者单测构造待审核任务，免审操作者条件更新为进行中并且通知端口只调用 approveImmediately；普通待审核编辑不调用通知。
- Coverage note: 使用 mock 政策与通知端口，未验证真实最高层身份/写入事务、旧开放请求失效及普通编辑完整业务组合。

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
- Coverage note: 未新增单一矩阵驱动测试；矩阵是合取合同。待关闭标签增删由 `toBeClosedTagWriteRejected` 覆盖；标签新增免审由 `tagEditOnNoReviewCreatorStaysInProgress` 覆盖；已关闭标签移除/关系保持、内容免审分支仍为部分覆盖，不声称所有转换行均已完整断言。 免审创建者标签移除后状态保持的独立分支尚未直接断言。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::resubmitPreservesOriginalDetailAndRelations
- Assertion scope: 重提保留同一任务 id、原详情与关联；按提交时创建者当前职位进入待审核或进行中；非创建者不能重提，一般编辑不改写已驳回状态。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingContentReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::contentEditAuditUsesReopenedStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
- Assertion scope: 内容、关联人或标签实际变化后，需要审核的创建者回到待审核；免审创建者的内容编辑与标签新增保持进行中；MySQL 用例验证真实事务与审计详情。
- Coverage note: 现有免审用例主要构造最高层创建者本人操作；尚未确认最高层操作者编辑低职位创建者任务的内容/关联人/标签完整矩阵。 免审创建者标签移除后状态保持的独立分支尚未直接断言。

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
- Assertion scope: 关联人集合实际变化后，需要审核的创建者回到待审核，免审创建者的关联人路径保持进行中；`editingTagsReopensReview` 断言任务标签新增和移除都回到待审核，重复增删保持进行中；`tagEditOnNoReviewCreatorStaysInProgress` 断言免审创建者标签新增保持进行中。
- Coverage note: 现有免审分支是免审创建者本人操作，不能证明最高层操作者对低职位创建者的关联人/标签编辑豁免；此操作者与创建者分离的组合仍缺直接断言。 免审创建者标签移除后状态保持的独立分支尚未直接断言。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::unchangedAssigneeSetDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::unchangedContentDoesNotReopenReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::assigneeReorderAndDuplicateReplayDoesNotRejudge
- Assertion scope: 内容未变、空集/同集重放、关联人换序与重复项、标签重复增删都不改变状态；实际变化才触发重审。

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
- Coverage note: 标签移除、403/404 分支与失败后关系保持未在本场景断言，参看“已关闭任务的动作按权限与状态分别失败”的具名映射；不把添加 409 外推为完整标签覆盖。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::contentEditAfterConcurrentApprovalReadsCurrentState
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::editAfterConcurrentDeletionReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::contentEditAfterDeletionReturnsNotFound
- Assertion scope: 内容与关联编辑都在任务行锁内重读当前状态：锁前被审核通过则按进行中重判，锁前被删除返回 NOT_FOUND；锁前已关闭返回 STATE_CONFLICT；关联人并发路径另验成功与冲突分支；服务层另验删除后编辑返回 NOT_FOUND。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::rejudgeRaceIsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackAssigneesAndAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackTagsAndAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailurePreservesCommittedStateAction
- Assertion scope: 条件更新返回 0 时整次内容/关联/标签编辑回滚；同事务成功审计不落库，失败审计按独立事务追加；已提交的审核状态动作不被覆盖。

#### Scenario: 最高层有权编辑免审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::exemptCreatorPublishesApprovalWithoutReviewRequest
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
- Assertion scope: 协作者单测在免审分支只发布通过、不发申请；真实 MySQL 测试构造管理员本人任务，内容/关联/标签变更各增加一次通过并保持进行中。
- Coverage note: 未构造管理员/创始人作为操作者编辑低职位创建者任务的完整三路径矩阵，也未由这些用例证明无权/不可编辑状态均不豁免；mock 免审分支不证明真实身份规则。

#### Scenario: 最高层实际编辑待审核任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::exemptActorApprovesPendingTaskWithoutAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::alreadyPendingDoesNotReplaceExistingNotificationRound
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingCannotBypassReview
- Assertion scope: mock 免审操作者对待审核任务更新为进行中、只发布通过；普通待审核协作器不通知，员工实际内容编辑后仍待审核。
- Coverage note: 尚缺真实最高层身份端到端编辑待审核任务、旧开放请求失效及无变化保存不自动通过的联合断言。

### Requirement: 创建者申请关闭进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 申请后进入待关闭且不写完成时间；严格上级接受后转为已关闭并记录完成时间，任务与关联保留；SQLite 跨事务验证持久化。

#### Scenario: 申请后审核驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 驳回后恢复进行中、完成时间为空、内容与关联不变，可再次申请关闭；SQLite 跨事务验证。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::closureRequiresCreatorAndIndependentStrictSuperior
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
- Assertion scope: 非创建者申请和普通创建者自审 FORBIDDEN；待验收时重复申请以及编辑/重提/关联人/删除 STATE_CONFLICT，任务详情不变。
- Coverage note: 最高层本人免审完成另由同 requirement 的独立场景映射，不能把它写成禁止自动完成。

#### Scenario: 最高层创建者免审完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::highestRoleCompletesWithoutReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::onlyCreatorCanTerminate
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
- Assertion scope: 管理员/创始人本人验收直接 CLOSED、完成时间非空且本人不可再审核；管理员不能替他人验收 FORBIDDEN，普通待验收任务重复申请 STATE_CONFLICT。
- Coverage note: 未直接断言最高层已完成后再次申请的错误码及自动完成通知；普通待验收的重复申请不能替代该分支。

## frontend--admin-organization

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [X] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 组织表单排除无部门、未知身份及高位人员；目录端口账号查询受 allowedPersonIds 交集限制，不返回被排除员工。
- Coverage note: 表单首例未在职工树实际进入其他部门再尝试选入不合格人员，候选交集单测与跨部门 UI 组合覆盖有别。

#### Scenario: 清空可选负责人

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 有初始负责人但无候选时，移除标签后不再有 InputChip，保存回调得到空 leader 字符串。
- Coverage note: 未直接覆盖树内确认空选择/改选后取消仍保留甲的返回合同；本用例仅覆盖表单草稿清空与提交回调。

## frontend--field-task-detail

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::确认对话框：取消不产生请求；确认后待验收且不记录完成时间
- Assertion scope: 取消不产生请求；确认后只调用 `terminate`，页面显示待验收，不显示完成时间。
- Coverage note: 同一用例覆盖取消与确认两个分支。

#### Scenario: 最高层创建者直接完成

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::已完成任务不提供审核重提或终止，不常驻重复规则说明
- Assertion scope: 注入 closed 响应后的页面显示已完成/完成时间，不显示验收、重提、审核、编辑或重复规则提示。
- Coverage note: 没有从最高层进行中任务点击验收到直接完成的交互用例，未断言该次成功提示不称等待上级审核。此用例只覆盖已完成结果的静态呈现。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待验收仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: 待验收仅严格上级出现接受/驳回；接受后状态 closed 且记录完成时间；驳回后状态 ongoing 且无完成时间；成功提示与结果一致。
- Coverage note: 创建者视角同时断言没有审核、删除、编辑或申请关闭入口。

### Requirement: 任务关联人选择复用职工树

#### Scenario: 新建与编辑共享交互

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人：只读展示与编辑态移除、浮层选择（真实交互）
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::新建任务页提交生成真实领域草稿并回到详情回调
- Assertion scope: 详情编辑移除李二后通过共享选择器勾回并确认，人员重新出现；创建页只验证空关联人草稿随 create 提交。
- Coverage note: 未覆盖创建页非空已选标签、跨团队选择/取消回写；详情用例只核对单人移除与确认选回，不能证明完整共享交互矩阵。

## frontend--people-lookup

### Requirement: 职工树选择模式与可移除已选标签

#### Scenario: 跨团队多选及移除

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人：只读展示与编辑态移除、浮层选择（真实交互）
- Assertion scope: 调用方详情页移除一个关联人，再在共享选择器勾回确认后该人员显示。
- Coverage note: 未直接覆盖跨团队多选、移除某标签后其余选择保留、列表勾选同步以及确认只返回剩余人员。

#### Scenario: 单选及取消

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 表单初始负责人标签可移除，保存回调收到空负责人。
- Coverage note: 未覆盖树内甲改乙只剩乙标签、取消保持甲及确认空选择返回调用方的单选模式合同。

#### Scenario: 浏览与选人权限分离

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes
- Assertion scope: 纯浏览明确无权人员灰显、禁用且不弹对话框；allowedPersonIds 仅收窄候选并回调人员摘要，不授予目标数据权限。
- Coverage note: 两例均不是 selectionMode；尚未验证同一无权查看日志人员在选择模式可选且写入仍由服务端授权。

### Requirement: 人员树路径可点击定位祖先层级

#### Scenario: 点击部门路径

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试
- Assertion scope: 逐级进入后通过返回按钮回到团队/部门，限定候选去重；同层旧搜索结果不覆盖新搜索，失败可重试。
- Coverage note: 未点击部门 breadcrumb，未带已选人员跨层返回，也未断言旧团队请求对部门结果的隔离或恢复搜索/滚动位置。
