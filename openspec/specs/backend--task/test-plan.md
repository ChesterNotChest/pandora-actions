# backend--task Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
- Assertion scope: 创建后读回名称、创建者、起止、全天标记与状态；来源随查看者派生；实体与迁移都没有来源存储列。

#### Scenario: 完成时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
- Assertion scope: 关闭审核通过才写入完成时间；驳回恢复进行中且完成时间为空；固定时钟下完成时间取同一 UTC 瞬时。

### Requirement: 任务名称与详情按 UTF-16 单元限长

#### Scenario: 名称 200/201 边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::nameAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::nameUtf16Boundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
- Assertion scope: 创建 200 接受、201 返回 400 并定位 name；编辑与重提共用同一 200/201 上限，超限不进入服务层；代理对按 UTF-16 单元计数。

#### Scenario: 详情 20,000/20,001 边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::detailAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::detailUtf16Boundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
- Assertion scope: 创建 20,000 接受、20,001 返回 400 并定位 detail；编辑与重提共用同一上限；代理对按 UTF-16 单元计数。

#### Scenario: 按 UTF-16 单元而非码点计数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::nameUtf16Boundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::detailUtf16Boundary
- Assertion scope: 100 个 emoji（200 个 UTF-16 单元）按 200 接受；101 个（202 个单元）拒绝，不把代理对按单个码点少算。

#### Scenario: 三个写入入口一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::nameAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTextLimitHttpTest.java::detailAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
- Assertion scope: 创建、一般编辑与驳回重提分别对超限名称/详情返回 400 并定位字段；编辑与重提在控制器校验前即失败，不出现某入口放宽。

### Requirement: 任务的两组取值集合

#### Scenario: 取值不越界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskStatusAndSourceValueSetsAreClosed
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::wrongQueryParameterTypeIsValidationFailure
- Assertion scope: 状态枚举恰为五态、来源枚举恰为两值；任务表 CHECK 覆盖五态；不存在优先级列；查询参数写非法状态返回 400 并定位 status。
- Coverage note: 写请求不暴露原始 status/source 字段，越界取值的最后防线是枚举类型与数据库 CHECK；本条不把查询参数校验当作写接口字段定位。

### Requirement: 来源不是任务的存储列

#### Scenario: 同一条任务两个来源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
- Assertion scope: 同一任务对创建者为 PERSONAL、对上级为 COMPANY；实体与任务表没有来源列。

### Requirement: 进度不由任务承载

#### Scenario: 任务无进度存储列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::effectiveEndTimeIsNotPartOfApiRequestsOrResponses
- Assertion scope: 实体字段、任务表列与详情/摘要响应都没有 progress/progressPercent 字段；进度只能由 status 表达。

### Requirement: 任务的来源是相对当前用户的判定

#### Scenario: 对下级是公司任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::superiorDispatchBecomesCompanyTaskForSubordinate
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
- Assertion scope: 上级派发给下级的任务，下级读取时为 COMPANY；同任务对上级本人为 PERSONAL。

#### Scenario: 对上级本人是个人任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::superiorDispatchBecomesCompanyTaskForSubordinate
- Assertion scope: 上级读取自己创建并派发的任务为 PERSONAL；同一任务对下级仍为 COMPANY，证明来源不是存储值。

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

### Requirement: 完成率分子仅统计已关闭任务

#### Scenario: 审核驳回不增加完成任务数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::rejectionDoesNotCountAsCompleted
- Assertion scope: 驳回后任务为已驳回，completed=0，executable=0，不把驳回算作完成。

#### Scenario: 完成率排除未进入执行的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::onlyPendingOrRejectedMeansNotApplicable
- Assertion scope: 只有待审核/已驳回时分母为零，applicable=false 且 ratePercent=null，不把它们算作未完成。

#### Scenario: 完成率按截止月份归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::tasksAreGroupedByEndTimeNotByCreatedTime
- Assertion scope: 上月创建、本月截止的任务计入本月分母；创建时间不决定归属。

#### Scenario: 不传月份取配置业务时区当前年月

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::defaultMonthIsTheCurrentCalendarMonth
  - [X] pandora_server/src/com/pandora/server/tests/TaskMonthBoundaryTest.java::defaultMonthUsesBusinessDate
- Assertion scope: 不传 month 时取 +08:00 业务时区的当前年月，不用 UTC 月界或滚动 30 天窗口。

#### Scenario: 公司完成率跨创建者且不按可见范围收窄

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
- Assertion scope: 不同创建者的任务都进入公司分母/分子；服务入口不接收调用者，因此不按可见范围收窄。

#### Scenario: 历史月份仍是公司范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
- Assertion scope: 合法 YYYY-MM 历史月仍按全公司聚合，月份变化不改变范围。

#### Scenario: 公司聚合与个人 AI 任务统计相互独立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::completionRateRequiresAuthentication
- Assertion scope: 公司完成率接口只做全公司聚合且仍需认证；个人 AI 页统计属于 frontend--field-ai，本规格不新增个人完成率接口。
- Coverage note: 个人 AI 页的「本人有效关联且可查看」统计在前端规格侧验证；本条只确认后端公司接口不按调用者收窄且没有个人变体。

#### Scenario: 非法月份被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::malformedMonthIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::completionRateInvalidMonthDoesNotCallService
- Assertion scope: month 不是合法 YYYY-MM 时返回 400 VALIDATION_FAILED 并定位 month；控制器在调用服务前拒绝，不返回统计结果。

### Requirement: 任务具有 UTC 起止时刻

#### Scenario: 起止时刻保持同一瞬时

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::leavesNormalTasksUntouched
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::successUsesUnifiedEnvelope
- Assertion scope: 非全天任务提交 09:00+08 后读回 01:00Z，表示同一瞬时；接口输出 UTC Z 毫秒。

#### Scenario: 完成时间按 UTC 记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
  - [X] pandora_server/src/com/pandora/server/tests/TimeStorageMysqlTest.java::taskInstantStoresUtcMillis
  - [X] pandora_server/src/com/pandora/server/tests/TaskEffectiveEndTimeMigrationMysqlTest.java::backfillsEffectiveEndTime
- Assertion scope: 关闭通过时完成时间取服务端时钟的 Instant；MySQL 任务时刻按 UTC 毫秒落库；派生截止列回填同样按 UTC。

#### Scenario: 业务日与时区分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskMonthBoundaryTest.java::octoberBoundaryUsesBusinessOffset
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::tasksAreGroupedByEndTimeNotByCreatedTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::spansEveryBusinessDay
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::createsAllDayTaskKeepingRawInstants
- Assertion scope: 业务日 10-24 的全天任务读回 UTC 10-23T16:00Z–10-24T15:59:59.999Z，说明业务日归属按 +08:00、时刻仍以 UTC 表示；跨日任务覆盖每个业务日；月度归属按业务时区边界。

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::statusBoundaryDecidesTheSetBeforeSorting
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
- Assertion scope: 先按状态边界取进行中+已关闭集合，待审核/已驳回不因排序被纳入；排序文本含四项比较键。

#### Scenario: 日历范围只返回相交任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listRangeUsesClosedIntersection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTasksMatchTheirBusinessDay
- Assertion scope: 闭区间相交才进入集合与 total，完全在区间外的不进入；全天任务按业务日归整后判断相交。

#### Scenario: 关键字过滤后分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively
- Assertion scope: 名称/详情/有效关联人命中进入过滤后集合；分页 total 与数据页使用同一谓词。

#### Scenario: 进行中先于已关闭

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::inProgressSortsBeforeClosed
- Assertion scope: 进行中排在已关闭之前，不因已关闭任务截止更近而反转。

#### Scenario: 截止时间与创建时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sameStatusOrdersByEndTimeThenCreatedTime
- Assertion scope: 同状态先按结束时间升序；结束时间相同按创建时间新者先。

#### Scenario: 混合全天与普通任务按对外截止排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::ordersByEffectiveDeadlineAcrossPages
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::listOrdersByEffectiveDeadline
- Assertion scope: 全天任务对外截止为业务日末；同日普通任务（10:00）排在全天任务（23:59:59.999）之前，跨页顺序一致。

#### Scenario: 同日全天任务的有效截止相同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
- Assertion scope: 同一业务日的全天任务有效截止相同，按创建时间新者先、再按 id 兜底；隐藏原始时分不参与排序。

#### Scenario: 稳定兜底

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
- Assertion scope: 结束与创建时间都相同时按 id 升序得到确定顺序；排序文本含 id 兜底，该兜底不产生优先级。

#### Scenario: 排序不使用优先级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
- Assertion scope: 排序文本不含 priority，实体与任务表也没有优先级列。

### Requirement: 对外截止时刻是写入时物化的排序键

#### Scenario: 派生列按业务时区物化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::derivedDeadlineIsMaterializedForCreateAndEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskEffectiveEndTimeMigrationMysqlTest.java::backfillsEffectiveEndTime
- Assertion scope: 创建/编辑全天任务时派生列写为结束业务日末的 UTC 瞬时（15:59:59.999Z），原始 end_time 保持提交值；普通任务派生列等于 end_time。

#### Scenario: 存量回填与运行时同口径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEffectiveEndTimeMigrationMysqlTest.java::backfillsEffectiveEndTime
- Assertion scope: V36 回填值与 BusinessTime.effectiveEnd 一致；同一 end_time 的存量与新建任务得到同一排序键，且不留下 8 小时偏移。

#### Scenario: 派生列不进入接口契约

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::effectiveEndTimeIsNotPartOfApiRequestsOrResponses
- Assertion scope: 创建/编辑请求与详情/摘要响应都没有 effectiveEndTime 记录分量；实体保留物化列，调用方不能覆盖排序或未过期判定。

### Requirement: 任务集合读取支持关键词过滤

#### Scenario: 关键词跨名称与详情 OR

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
- Assertion scope: 同一关键词对名称/详情/有效关联人姓名或账号做 OR；大小写不敏感、trim 后生效；同一任务多字段命中只计一次。

#### Scenario: 空关键词不搜索

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listBlankKeywordDoesNotFilter
- Assertion scope: 纯空白关键词等价于不搜索，其它过滤条件照常生效。

#### Scenario: 百分号与下划线按字面量

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listKeywordTreatsPercentAndUnderscoreLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::shortSymbolsEmptyAndPhoneTyposDoNotBecomeBroadMatches
- Assertion scope: % 与 _ 只命中真实包含该字符的任务，不作为通配符；单字符符号不扩展为人员模糊匹配。

#### Scenario: 不搜索创建人姓名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listKeywordDoesNotSearchCreatorName
- Assertion scope: 以创建人姓名搜索返回 0；创建人身份本身不成为搜索字段。

#### Scenario: 关联人命中仍须符合权限与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listKeywordStillHonorsViewScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
- Assertion scope: 关联人姓名/账号命中仍受查看范围、状态与日期过滤；失效关联、停用账号不参与；total 与分页同源。

### Requirement: 任务集合读取支持时刻交集

#### Scenario: 时刻闭区间交集

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listRangeUsesClosedIntersection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::associatedOnlyFilterNarrowsVisibilityInSql
- Assertion scope: 任务开始不晚于 rangeEnd 且结束不早于 rangeStart 才进入集合，边界相等算相交；JPQL 与 SQLite 执行使用同一谓词。

#### Scenario: 日期参数成对且顺序合法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listRejectsInvalidRangeParameters
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::malformedRangeStartIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::queryNanosTextIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::queryOffsetOutOfRangeIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rangeWithoutOffsetIsValidationFailure
- Assertion scope: 只给一端、格式非法、缺 offset、超毫秒精度或 start>end 都返回 400 并定位 rangeStart/rangeEnd，不读取集合。

#### Scenario: 全天任务按业务日相交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTasksMatchTheirBusinessDay
- Assertion scope: 同日 18:00–09:00 的全天任务在中午单点查询仍命中且 total=1；按归整后的业务日覆盖整天，不因原始时分倒挂漏查。

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
- Assertion scope: 状态、关键词与日期同时满足才进入集合；SQLite 侧验证关键词/状态/日期/分页使用同一谓词。

#### Scenario: total 与分页同一集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: 带日期、关键词或 associatedOnly 条件翻页时，count 与取页使用同一过滤集合；total 是该集合总数，跨页不重不漏。

### Requirement: 公司成员均可创建任务

#### Scenario: 普通员工创建任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::employeeCreationIsVisibleToAssigneeWithTrueStatus
- Assertion scope: 员工创建被接受并保存为待审核；关联上级读取到真实待审核状态，不伪装成进行中。

#### Scenario: 最高层创建任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 管理员与创始人没有更高职位，创建直接进入进行中。

### Requirement: 上级可向下级无条件派发任务

#### Scenario: 上级派发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::creationWithAssigneesWritesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::superiorDispatchBecomesCompanyTaskForSubordinate
- Assertion scope: 上级创建时保存下级关联，创建即完成、不需要下级确认；是否待审核按创建者当前职位判定。

#### Scenario: 派发产生的任务对下级是公司任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::superiorDispatchBecomesCompanyTaskForSubordinate
- Assertion scope: 上级派发给下级的任务，下级读取时为 COMPANY，且关联人列表包含该下级。

#### Scenario: 本人创建的任务对本人是个人任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
- Assertion scope: 创建者读取自己创建的任务为 PERSONAL；需要审核时仍进入待审核。

### Requirement: 审核范围按创建者当前职位判定

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview
- Assertion scope: 部门老总、团队长与员工创建都进入待审核，不因职位较高而免审。

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 管理员与创始人没有更高职位，创建直接进入进行中。

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
- Assertion scope: 没有更高职位实际账号时，员工/部门老总仍进入待审核，管理员仍进行中；判定不查询账号集合。

#### Scenario: 审核范围不可配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::reviewPolicyHasNoConfigurableStartLevel
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions
- Assertion scope: TaskReviewPolicy 无配置字段/setter，application.yml 无 review start/level 键；职位变化只影响之后的提交判定。

### Requirement: 上级审核是有状态约束的独立动作

#### Scenario: 上级通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::reviewAcceptPreservesContentAndRelations
- Assertion scope: 接受后原子转为进行中，不写完成时间；内容与任务-user 关联保持不变。

#### Scenario: 上级驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::reviewRejectPreservesContentAndRelations
- Assertion scope: 驳回后原子转为已驳回，原文与关联保留，完成时间为空，不把驳回记为完成。

#### Scenario: 并发通过与驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::reviewedTaskCannotBeReviewedAgain
  - [X] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::concurrentClosureDecisionsHaveOneWinner
- Assertion scope: 真实 MySQL 并发审核/关闭只有一个成功转换，另一个返回 STATE_CONFLICT；已离开待审核后不能被再次改写。
- Coverage note: 并发审核用例经请求通知入口携带轮次；任务锁内状态复核与普通入口共用同一状态机。

#### Scenario: 一般编辑不能代替审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingCannotBypassReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::pendingTaskCannotBeTerminated
- Assertion scope: 待审核任务的一般编辑仍保持待审核，不能直接指定进行中；创建者也不能用终止代替审核完成。

#### Scenario: 没有实际上级账号不改变审核状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::reopenedReviewDoesNotQueryActualReviewerAccounts
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitDoesNotQueryActualReviewerAccounts
- Assertion scope: 按职位需要审核时，即使没有更高职位实际账号也进入/保持待审核；编辑与重提不查询账号集合，不生成缺审核人提示。

#### Scenario: 已关闭任务不能被审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskKeepsForbiddenForUnauthorizedCallers
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::missingTaskIsNotFoundForClosedActions
- Assertion scope: 已关闭任务的审核请求返回 STATE_CONFLICT；无权为 FORBIDDEN、不存在为 NOT_FOUND；任务内容与关联不变。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskStatusAndSourceValueSetsAreClosed
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
- Assertion scope: 状态枚举恰为五态、来源枚举恰为两值，任务表 CHECK 覆盖五态且无优先级列；查询参数写非法状态返回 400 并定位 status。
- Coverage note: 写请求不暴露原始 status/source 字段；越界写入由枚举类型与数据库 CHECK 拦截，本条不把查询参数校验冒充写接口字段定位。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteKeepsRelations
- Assertion scope: 已关闭任务的一般编辑、重提、审核、终止与关联人变更区分 403/404/409；标签写入同样区分 403/404/409，失败后任务、标签关系与可编辑标记不变。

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
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::reviewedTaskCannotBeReviewedAgain
- Assertion scope: 两个真实并发审核请求只有一个成功，另一个 STATE_CONFLICT；只产生一个结果事件，获胜决定不被覆盖；条件更新 0 行分支单独验证。

#### Scenario: 持久化失败不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::creationPersistenceFailureReturnsInternalError
  - [X] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::oneRequestHasSingleTerminalAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unexpectedIsInternalErrorWithoutLeaks
- Assertion scope: 创建写入/关联/标签失败时整体回滚，不留下半写任务；失败审计独立追加；接口返回 500 INTERNAL_ERROR，不泄露异常类名或库信息。

### Requirement: 任务进度以状态表达

#### Scenario: 进度按状态呈现

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::effectiveEndTimeIsNotPartOfApiRequestsOrResponses
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
- Assertion scope: 详情/摘要只返回真实 status，不含 progress/progressPercent；接受待审核任务后返回进行中，不把它伪装成完成。
- Coverage note: 后端不生成进度百分比；进度区域的文字呈现属于前端展示层，本条只核对后端状态与响应形状；具体状态转换由“任务状态”场景覆盖。

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: 服务层与 SQLite 实际查询都保留「我创建且关联我」和「我有效关联」的任务；仅创建未关联、失效关联与未通过状态不进入。

#### Scenario: 关联关系失效后不再出现

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: task_user.disabled=1 后该任务不再进入 associatedOnly 集合，total 同步减少；count 与取页同一谓词。

#### Scenario: 与状态过滤同时生效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: associatedOnly 与 status 同时 AND：进行中/已关闭保留，待审核/已驳回即使有有效关联也被排除。

#### Scenario: 不传参数时行为不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listIncludesTasksAssociatedWithSelfOrSubordinates
- Assertion scope: 不提供 associatedOnly 时仍按「创建者 ∪ 有效关联人」与权限范围返回，不新增收窄。

### Requirement: 关联人扩展关键词匹配

#### Scenario: 扩展匹配不改变授权分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::matchesLiteralPinyinInitialsAndPhone
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::acceptsOneCodePointInsertionDeletionOrReplacementInNameAndAccount
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::shortSymbolsEmptyAndPhoneTyposDoNotBecomeBroadMatches
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::matchesPolyphonicReadingsAndInitialsWithoutCombinatorialExpansion
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/LiteralKeywordMysqlTest.java::expandedAssigneeKeywordsPreserveAuthorizationAndPaginationOnMysql
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 全拼、首字母、无声调多音字、姓名插入/替换及账号插入/删除/替换、电话字面匹配通过；单字仍按字面命中，`%`、`_`、空串、电话错字不扩展匹配；MySQL 用例在管理员/外部人员两种身份下断言授权交集、状态/日期交集、total/分页、失效关联与停用账号；SQLite 用例在 `unrestricted=true` 夹具下只证明状态/日期交集与分页一致，不证明授权交集；`keywordMatchesActiveAssignees` 证明失效关联/停用账号不参与；四条摘要 JPQL（含人员查询）的 value/countQuery 含关键词、日期、逻辑删除、我的任务/事件类型片段与排序，但该契约用例未断言 creator/associated 可见范围。
- Coverage note: `LiteralKeywordMysqlTest` 受 `PANDORA_MYSQL_TEST=true` 条件启用；其授权证据来自管理员可见、外部人员 0 结果。姓名删除组合未单列（现有用例覆盖姓名插入/替换与账号插入/删除/替换）。

### Requirement: 全天任务以业务日覆盖

#### Scenario: 创建全天任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::createsAllDayTaskKeepingRawInstants
- Assertion scope: all_day=true 与原始时刻照常落库；响应 allDay=true，开始为业务日 00:00、结束为业务日 23:59:59.999（UTC 16:00/15:59:59.999Z）。

#### Scenario: 跨日全天任务覆盖每一天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::spansEveryBusinessDay
- Assertion scope: 开始日 10-24、结束日 10-26 的全天任务读回覆盖三天，开始为 10-23T16:00Z、结束为 10-26T15:59:59.999Z。

#### Scenario: 编辑不传 allDay 保持原值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::editKeepsAllDayUnlessExplicitlyCleared
- Assertion scope: 编辑请求 allDay=null 时保持 all_day=true，读取仍覆盖整日；显式 false 才取消。

#### Scenario: 只改文本不覆盖库内原始时分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::editingTextOnlyKeepsRawInstants
- Assertion scope: 只改名称并把详情返回的整日边界回传时，库内仍保留 06:30Z–07:30Z 原始时分。

#### Scenario: 只改日期时沿用隐藏时分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::editingDateKeepsStoredMinutes
- Assertion scope: 日期改到 10-26 后，库内写为业务 10-26 的 14:30–15:30，时分不变。

#### Scenario: 全天任务编辑保留秒和毫秒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::allDayDateEditPreservesMillisecondsAndRejectsMicros
- Assertion scope: 全天任务改日期保留 14:30:25.123/15:30:45.987 的秒与毫秒；读取仍按业务日边界归整。

#### Scenario: 全天任务拒绝超过毫秒精度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::allDayDateEditPreservesMillisecondsAndRejectsMicros
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::allDayMicroPrecisionRejectedOnCreateAndResubmit
- Assertion scope: 创建、编辑与重提全天任务时 startTime 含非零微秒都返回 VALIDATION_FAILED 并定位 startTime；创建不留下任务，重提失败后任务仍为已驳回。

#### Scenario: 全天任务同日不同时分合法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::validatesAllDayRangesByBusinessDay
- Assertion scope: 同日 18:00–09:00 的全天任务创建成功，读取按整日归整；不按原始时分判逆序。

#### Scenario: 结束日早于开始日被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::validatesAllDayRangesByBusinessDay
- Assertion scope: 开始日 10-25、结束日 10-24 返回 VALIDATION_FAILED 并定位 endTime，不写入任务。

#### Scenario: 非全天任务原样返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::leavesNormalTasksUntouched
- Assertion scope: 非全天任务 09:00–10:00 读回 01:00Z–02:00Z，与提交瞬时一致，不归整到整日。

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
- Assertion scope: 在现有夹具下只返回目标有效关联且查看者可见任务，状态过滤与分页/`total` 同源；helper 日期参数为空，未构造目标有效关联但查看者不可见任务，日期范围与排序未断言。
- Coverage note: 日期筛选、查看者不可见目标、排序稳定性仍为缺口，不能由本条外推。

#### Scenario: 未关联的任务不混入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
- Assertion scope: 目标创建但未关联不出现；另一有效关联任务出现。

#### Scenario: 目标人员无任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 成功空 items、total=0、last=true，不补他人任务。

#### Scenario: 参数冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
- Assertion scope: 服务层对同时传参抛出 `VALIDATION_FAILED` 并定位字段；未发 HTTP 请求，也未断言任务查询不执行。
- Coverage note: HTTP 400 映射与“查询未执行”仍为缺口。

#### Scenario: 旧调用不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::existingListQueriesWithoutTargetRemainUnchanged
- Assertion scope: 控制器在无目标参数时把默认查询参数交给服务层，空分页 mock 原样返回；未验证既有状态/日期/权限/排序行为不变。
- Coverage note: 仅覆盖控制器参数传递；旧调用的完整回归、日期/排序/权限行为仍为缺口。

### Requirement: 目标人员任务的人员级授权

#### Scenario: 本人目标允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::selfTargetIsAllowed
- Assertion scope: 服务层对 target=自己返回成功结果，只含本人有效关联任务；未发 HTTP 请求，也未有 HTTP 200 断言。
- Coverage note: HTTP 200 映射仍为缺口。

#### Scenario: 管理员读取他人目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::adminTargetIsAllowedAndCountMatchesPage
- Assertion scope: 服务层允许管理员读取下属目标；只含目标有效关联任务，count/total 与 TaskViewScope 取页同源、分页稳定；未发 HTTP 请求。
- Coverage note: HTTP 200 映射仍为缺口。

#### Scenario: 除本人外的同级或更高职位人员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::peerOrHigherOtherTargetIsForbidden
- Assertion scope: 服务层对非管理员指定除本人外同级/更高目标抛出 `FORBIDDEN`；未发 HTTP 请求，人员目录可见性未单独断言。
- Coverage note: HTTP 403 映射与人员目录可见性仍为缺口。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 服务层对不存在或停用目标抛出 `NOT_FOUND`，不返回空集合；未发 HTTP 请求。
- Coverage note: HTTP 404 映射仍为缺口。

### Requirement: 目标员工月概览与任务计数

#### Scenario: 上级读取目标概览

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::supervisorReadsOverviewCountsAndAllowedProfileFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::omittedMonthUsesCurrentBusinessMonth
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsTargetEffectiveAssociationsWithinViewerScopeAndMonth
- Assertion scope: 服务层返回姓名/电话/邮箱、month、completed/executable/applicable；计数只来自目标有效关联且查看者可见、截止日在该月的任务；不传 month 时固定业务时钟下按当前业务月查询；不返回 ratePercent；未发 HTTP 请求。
- Coverage note: HTTP 200 与响应序列化映射仍为缺口。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 服务层抛出 `NOT_FOUND`，不返回资料或计数；未发 HTTP 请求。
- Coverage note: HTTP 404 映射仍为缺口。

#### Scenario: 无权查看目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::unauthorizedTargetIsForbidden
- Assertion scope: 服务层在 `canViewPersonCalendar` 不通过时抛出 `FORBIDDEN`；未发 HTTP 请求，人员目录/资料可见性未单独断言。
- Coverage note: HTTP 403 映射与人员目录可见性仍为缺口。

#### Scenario: 非法月份

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::invalidMonthIsValidationFailed
- Assertion scope: 服务层对非 `YYYY-MM` 抛出 `VALIDATION_FAILED` 并定位 `month`；未发 HTTP 请求，也未断言统计查询未执行。
- Coverage note: HTTP 400 映射与“不读取统计”仍为缺口。

#### Scenario: 计数口径与目标关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsOnlyTargetEffectiveAssociationsWithinViewerScope
- Assertion scope: 同月已关闭/进行中/待审核/已驳回/仅他人关联夹具；completed 只计已关闭，executable 只计进行中+已关闭，待审核/已驳回/未关联目标不进入。

#### Scenario: 零分母与最小响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::zeroDenominatorAndNoRatePercent
- Assertion scope: completed=0、executable=0、applicable=false；不返回 0% 或 ratePercent。

#### Scenario: 响应字段最小化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::responseOnlyAllowedFieldsNoIdCardBirthdayMbti
- Assertion scope: 服务层返回对象包含姓名/电话/邮箱、month、completed/executable/applicable，并断言指定敏感字段不存在；未做完整字段白名单或 HTTP 序列化断言。
- Coverage note: 完整字段白名单与 HTTP 响应映射仍为缺口。

### Requirement: 删除受任务状态约束

#### Scenario: 待审核任务不能被删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::pendingReviewTaskCannotBeDeleted
- Assertion scope: 待审核任务逻辑删除返回 STATE_CONFLICT；任务仍可读取、状态仍待审核、内容与关联不变。

#### Scenario: 已驳回任务不能被删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::rejectedTaskCannotBeDeleted
- Assertion scope: 已驳回任务删除返回 STATE_CONFLICT；任务仍为已驳回，不被退化为可重提之外的状态。

#### Scenario: 进行中任务仍可删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt
- Assertion scope: 进行中任务逻辑删除成功，从详情与集合消失，状态与完成时间保持原值。

#### Scenario: 已关闭任务仍可删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedTaskCanStillBeLogicallyDeleted
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closedTaskCanStillBeLogicallyDeleted
- Assertion scope: 已关闭任务仍可逻辑删除，终态与完成时间不被改写；SQLite 验证关系行停用而非物理删除。

#### Scenario: 无权者先被权限拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::employeeCannotDeleteAnotherCreatorsTask
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::missingTaskIsNotReportedAsSuccessfulDeletion
- Assertion scope: 无增改权限先返回 FORBIDDEN，不因目标状态不同暴露状态；不存在任务返回 NOT_FOUND，不伪装删除成功。

### Requirement: 创建任务可原子写入初始标签

#### Scenario: 选中已有标签随创建保存并保序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::initialTagOrderDeterminesFirstTagColor
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
- Assertion scope: 创建响应与读取按 B、A 返回标签；首个标签颜色由 B 决定；任务与两条 tag_target 同时存在，选择顺序持久化。

#### Scenario: 重复标识去重且保持首次出现顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
- Assertion scope: 输入 [B,A,B] 只建立 B、A 两条关系，顺序为 B、A；重复标识不报错、不重排。

#### Scenario: 未选标签不建立关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::omittedOrEmptyInitialTagsWriteNoRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::omittedInitialTagsCreatesTaskWithoutRelations
- Assertion scope: 省略或空数组时任务按既有规则创建成功，不建立 tag_target，也不读取/创建标签定义。

#### Scenario: 未知或停用标签整体失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::nonPositiveInitialTagFailsBeforeTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask
- Assertion scope: 不存在、停用或非正整数的 initialTagIds 返回 VALIDATION_FAILED 并定位 initialTagIds；任务与标记关系都不写入。

#### Scenario: 创建权限不因初始标签放宽

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission
- Assertion scope: 无任务创建权限时即使携带有效 initialTagIds 仍返回 FORBIDDEN；不创建任务/关系，标签目录可读不替代创建授权。

#### Scenario: 标签写入失败不留半写任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
- Assertion scope: 标记关系持久化失败时整次创建回滚：任务行与 tag_target 都不留下，客户端得到真实失败而不是成功。

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligiblePendingReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailSerializesReviewEligibility
- Assertion scope: 待审核任务由当前组织范围内严格上级读取时 `reviewEligible=true`；详情 JSON 实际包含该字段。
- Coverage note: 组织范围真实 SQL 由 `OrganizationSubordinateSqliteTest` 覆盖 `canReview`，未直接断言详情投影字段；API 用例只验证序列化。

#### Scenario: 本人不能审核自己的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForCreator
- Assertion scope: 创建者读取自己的待审核任务 `reviewEligible=false`；同一用户直接审核仍返回 `FORBIDDEN`。

#### Scenario: 不可审核状态一律为 false

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForNonReviewableStates
- Assertion scope: 合格上级读取进行中、已驳回与已关闭任务时 `reviewEligible=false`；同一用例逐态读取三种状态。

#### Scenario: 待关闭任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligibleClosureReviewer
- Assertion scope: 员工申请关闭后，当前组织范围内严格上级读取待关闭详情 `reviewEligible=true`。

#### Scenario: 组织范围外或创建者同级更高不授予审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForAssociatedButDeniedReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForPeerOrHigherCreator
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment
- Assertion scope: 关联但组织范围被拒绝的查看者得到 false；创建者同级/更高的关联查看者得到 false；SQLite 用例分别证明团队长拒绝同部门其他团队、部门老总拒绝其他部门时 `canReview=false`。
- Coverage note: 服务层用受控替身模拟两种拒绝；SQLite 覆盖 `canReview` 的部门/团队边界，未直接构造投影字段的 SQLite 断言。

#### Scenario: 权限变化后实时重算

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::leadershipMembershipAndStatusChangesRevokeImmediately
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize
- Assertion scope: 首次读取为 true 后改变职位，再次读取同一任务得到 false；两个 SQLite 用例只断言 `subordinateIds` 随负责人、成员关系、团队/部门状态、部门关系失效与账号停用变化，不断言 `canReview` 或详情投影。
- Coverage note: 账号停用、负责人/成员关系变化的投影级重算尚未直接构造用例；此处明确区分“下级集合 / canReview / 详情投影”三层，不把前者宣称为后者。

#### Scenario: 投影不是审核授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityDoesNotBypassReviewAuthorization
- Assertion scope: 在 `reviewEligible=false` 的关联查看者上直接调用审核仍返回 `FORBIDDEN`，投影未改变写授权。

### Requirement: 任务审核流转原子产生通知事件

#### Scenario: 六种业务事件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::contentEditRequestsReviewWithoutPrematureApproval
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::mergedAssigneeAndTagEditsPublishNewRequestsOnlyForRealReopen
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 六类人工审核/关闭事件引用各自轮次；内容、关联和标签实际重审发起请求，人工重提不产生内容更新；免审创建、实际编辑及重提产生通过结果而无新请求或内容更新，新增关联通知独立保留。
- Coverage note: 首行同时核对人工重提后的内容更新事件数量；其他行共享实际编辑、免审和关联通知的覆盖。

#### Scenario: 失败和无变化不产生通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::conflictingStateDoesNotLeaveNotification
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
- Assertion scope: 状态冲突不发布通知，收件关系写入失败使业务、事件及关系回滚；内容、关联和标签无变化保存不增加任何事件。
- Coverage note: 尚未逐项核对各类校验和授权失败时不落通知及收件关系的断言。

### Requirement: 每轮请求独立且全部入口处理统一结案

#### Scenario: 驳回后重新提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 审核驳回/重提/通过与关闭驳回/通过产生六类事件，新旧请求不复用。

#### Scenario: 从普通详情处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 核对多个收件人读态独立、普通任务审核结案、共享 APPROVED、实际处理人及时间、单一结果通知。
- Coverage note: 共享用例；精确三名收件人和处理人改名后的快照组合未单独覆盖。

#### Scenario: 无历史请求记录的存量任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients
- Assertion scope: active_request_notification_id 为空的存量任务被合法审核后，仍写结果通知与真实处理人/时间；不补造历史请求，重放不重算收件人。

### Requirement: 通知来源处理必须匹配当前开放轮次

#### Scenario: 两名收件人同时处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
- Assertion scope: 同轮相反处理只有一个成功，任务/共享结果一致且仅一份结果事件。

#### Scenario: 旧链接不能审核新请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::oldRoundCannotBecomeValidWhenTaskIsPendingAgain
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 新轮次不接受旧令牌，旧请求保留历史处理状态。

### Requirement: 查看型任务变化不替代审核状态机

#### Scenario: 审核期间新增关联或评论

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest
- Assertion scope: 待审核任务新增关联或评论分别投递查看型通知，原活动请求保持不变；重复关联不重发，新增关联者能按当前权限查看目标。

#### Scenario: 沿用 dev 的关联人及标签实际重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::mergedAssigneeAndTagEditsPublishNewRequestsOnlyForRealReopen
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::alreadyPendingDoesNotReplaceExistingNotificationRound
- Assertion scope: 关联和标签实际重审各产生新请求，合法审核人可处理；无变化和已待审核不重复建立请求，不发布内容更新。

### Requirement: 任务集合读取支持我的任务与事件类型过滤

#### Scenario: 我的任务只含我创建或我关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 内存假仓储与 SQLite 实际 JPQL 都返回我创建与我有效关联的并集，未关联我且非我创建的任务与失效关联不出现；SQLite 断言 total 与取页同源。

#### Scenario: 事件类型按查看者派生

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: PERSONAL 只含我创建的任务；COMPANY 在全部可见下含他人创建但未关联我的任务，在我的任务下只剩他人创建并关联我的任务；SQL 按 creatorId 派生，不新增存储列。

#### Scenario: 我的任务与事件类型组合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 两个条件的交集只含他人创建并关联我的任务，我创建但未关联我的任务被排除。

#### Scenario: 组合条件与总数同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 状态边界与我的任务取交集，total 等于同谓词条数；契约反射确认四条摘要查询的 value 与 countQuery 都含两个片段，关键词、日期、逻辑删除与排序键未变。

#### Scenario: 未知事件类型被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unknownEventTypeIsValidationFailure
- Assertion scope: eventType=TEAM 返回 400 与 VALIDATION_FAILED，错误字段含 eventType。

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsMineOnlyAndEventType
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listPassesKeywordAndRangeToService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 缺省 mineOnly=false、eventType=null 交服务层；既有 associatedOnly、关键词与日期仍原样转发，associatedUserId 与 associatedOnly 的冲突仍是带两个字段的 400；不传新参数时集合总数不变。
