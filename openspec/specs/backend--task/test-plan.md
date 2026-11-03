# backend--task Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 一项任务被创建 - THEN 其名称、创建者、开始时间、结束时间、全天标记与状态均被记录，来源作为由创建者与当前用户派生的返回事实给出而不落列
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 完成时间

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 一项待关闭任务由严格上级审核通过 - THEN 其完成时间被记录为该任务从进行中转为「已关闭」的时刻，审核驳回只记录为已驳回，不记录完成时间
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务名称与详情按 UTF-16 单元限长

#### Scenario: 名称 200/201 边界

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建、编辑或重提任务的名称按 UTF-16 单元为 200，或为 201 - THEN 200 接受，201 返回 `VALIDATION_FAILED(name)` 且不写入任务
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 详情 20,000/20,001 边界

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建、编辑或重提任务的详情按 UTF-16 单元为 20,000，或为 20,001 - THEN 20,000 接受，20,001 返回 `VALIDATION_FAILED(detail)` 且不写入任务
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 按 UTF-16 单元而非码点计数

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 名称包含 100 个代理对字符（共 200 个 UTF-16 单元），或包含 101 个（共 202 个） - THEN 前者按 200 接受，后者按 201 以上拒绝，不把代理对按单个码点少算
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 三个写入入口一致

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建、一般编辑与驳回重提分别收到超限名称或详情 - THEN 三个入口都按同一 200/20,000 口径拒绝并指明字段，不出现某入口放宽
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务的两组取值集合

#### Scenario: 取值不越界

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 写入一项任务的来源或状态 - THEN 取值落在上述集合内，其它取值被拒绝，且不存在优先级取值可写入
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 来源不是任务的存储列

#### Scenario: 同一条任务两个来源

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 同一项上级创建并派发的任务分别对上级与下级求其来源 - THEN 对下级的值为公司，对上级本人的值为个人
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 进度不由任务承载

#### Scenario: 任务无进度存储列

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 检查任务的持久化字段 - THEN 其中没有进度字段
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务的来源是相对当前用户的判定

#### Scenario: 对下级是公司任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 一名下级查看上级派发给自己的任务 - THEN 该任务对其来源为公司
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 对上级本人是个人任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 一名上级查看自己创建并派发出去的任务 - THEN 该任务对其来源为个人
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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

### Requirement: 创建者申请关闭进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者对进行中任务申请关闭，严格上级接受申请 - THEN 状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 申请后审核驳回

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 严格上级驳回待关闭申请 - THEN 状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请关闭
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 非创建者申请关闭、创建者自审或重复处理已结束申请 - THEN 越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 完成率分子仅统计已关闭任务

#### Scenario: 审核驳回不增加完成任务数

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 上级驳回一项待审核任务 - THEN 该任务状态为已驳回，不增加完成率分子
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 完成率排除未进入执行的任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 统计对象只有待审核或已驳回任务 - THEN 分母为零并显示暂无可统计任务，不将这些任务算作未完成
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 完成率按截止月份归属

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 一项任务的截止日在本月而创建时间在上月 - THEN 该任务计入本月分母，并按当前状态决定是否计入分子
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 不传月份取配置业务时区当前年月

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 调用方请求公司完成率但未提供 `month` - THEN 统计月为配置业务时区的当前年月，统计范围仍是全公司
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 公司完成率跨创建者且不按可见范围收窄

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 同一统计月内有多名创建者的任务，且调用者只能看到其中一部分 - THEN 公司完成率仍统计全部未逻辑删除任务，不按调用者可见范围、创建者或关联人收窄
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 历史月份仍是公司范围

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 调用方传入合法的 `YYYY-MM` 历史月份 - THEN 返回该配置业务时区自然月的全公司聚合，不因月份或调用者改变范围
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 公司聚合与个人 AI 任务统计相互独立

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 同一月份同时查看公司完成率与个人 AI 页任务统计 - THEN 公司接口统计全公司，个人 AI 页只统计本人有效关联且可查看任务；两者不互相替代，也不新增个人接口
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 非法月份被拒

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN `month` 不是合法的 `YYYY-MM` - THEN 返回 `VALIDATION_FAILED` 并指明 `month`，不返回统计结果
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务具有 UTC 起止时刻

#### Scenario: 起止时刻保持同一瞬时

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 客户端以 `2026-10-01T08:00:00.123+08:00` 提交非全天任务的开始时间并读回 - THEN 服务端按 UTC `2026-10-01T00:00:00.123Z` 返回，读回值与提交值表示同一瞬时
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 完成时间按 UTC 记录

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 严格上级审核通过一项待关闭任务 - THEN 完成时间以 UTC 毫秒时刻记录，不由数据库会话时区改写
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 业务日与时区分离

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 配置业务时区为 `+08:00`，任务时刻跨过 UTC 日界但未跨业务日界 - THEN 任务业务日归属按配置时区判定，时刻本身仍按 UTC 返回
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 调用方先按场景过滤出进行中与已关闭的任务集合 - THEN 先得到该集合再排序，待审核与已驳回任务不因排序需要被纳入该集合
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 日历范围只返回相交任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 读取某一闭区间内的日历任务 - THEN 返回与该区间有任意时间交集的可见任务，完全落在区间外的任务不进入分页与总数
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 关键字过滤后分页

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 以关键字读取任务列表 - THEN 名称或详情包含关键字的可见任务进入结果，分页总数与过滤后的集合一致
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 进行中先于已关闭

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 集合中同时存在进行中任务与已关闭任务 - THEN 进行中任务排在已关闭任务之前，不因已关闭任务截止时间更近而反转
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 截止时间与创建时间

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 两项任务同属进行中或同属已关闭 - THEN 结束时间较早者在前；结束时间相同时创建时间较新者在前
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 混合全天与普通任务按对外截止排序

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 同日的一条全天任务（原始 08:00–09:00）与一条普通任务（08:00–10:00），状态相同 - WHEN 读取任务列表并按 `limit` 分页 - THEN 普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 同日全天任务的有效截止相同

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 两条全天任务属于同一业务日而原始时分不同 - THEN 视为同一有效截止，按创建时间新者先、再按 id 兜底，隐藏的原始时分不参与排序
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 稳定兜底

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 两项任务的结束时间与创建时间都相同 - THEN 按任务 id 得到确定顺序，两次查询结果一致；该兜底不产生新的业务优先级
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 排序不使用优先级

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 检查任务查询的比较键 - THEN 其中没有优先级，任务也不因任何优先级取值改变次序
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 对外截止时刻是写入时物化的排序键

#### Scenario: 派生列按业务时区物化

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 一条全天任务，原始时刻为业务日内的 08:00–09:00 - WHEN 创建或编辑该任务 - THEN 派生列写为结束业务日末对应的 UTC 瞬时（默认业务时区 `+08:00` 下为 `15:59:59.999Z`），原始结束时刻仍按提交值保存
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 存量回填与运行时同口径

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 数据库升级为存量任务补齐派生列 - THEN 回填值与运行时按业务时区算出的对外截止相同，同一结束时刻的存量任务与新建任务得到同一排序键
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 派生列不进入接口契约

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 检查任务创建、编辑请求与任务详情响应 - THEN 其中没有该派生列，调用方不能用它覆盖排序与「未过期」判定
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务集合读取支持关键词过滤

#### Scenario: 关键词跨名称与详情 OR

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::集合读取：关键词对名称与详情 OR，大小写不敏感，trim 后生效
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
- Assertion scope: Service 原子串和大小写；SQLite 真实执行 JPQL，断言名称与详情各命中一条。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 空关键词不搜索

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::集合读取：空白关键词等价于不搜索
- Assertion scope: 纯空白关键词返回全部可见任务，未把空串拼进过滤。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 百分号与下划线按字面量

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::集合读取：% 与 _ 是字面量，不充当通配符
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
- Assertion scope: 断言 `%`/`_` 只命中真实包含该字符的任务。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 不搜索创建人姓名

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::集合读取：不搜索创建人姓名
- Assertion scope: 以创建人姓名搜索返回 0；关联人搜索另行覆盖，创建人不单独成为字段。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 关联人命中仍须符合权限与状态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::关联人姓名账号模糊匹配，排除无效关系及停用人员，计数和分页一致
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::集合读取：关键词搜索仍受查看范围约束
- Assertion scope: SQLite 断言姓名/账号、大小写、分页 total/last、失效关联与停用账号、状态交集，以及受限查看分支不因姓名命中扩大范围；Service 断言关键词仍受查看范围约束。SQLite 结果不冒充 MySQL 方言验证。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 任务集合读取支持时刻交集

#### Scenario: 时刻闭区间交集

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 请求 `GET /api/tasks?rangeStart=2026-10-01T00:00:00.000%2B08:00&rangeEnd=2026-10-31T23:59:59.999%2B08:00` - THEN 任务开始时间不晚于 `rangeEnd` 且结束时间不早于 `rangeStart` 的任务进入集合，边界相等也视为相交
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 日期参数成对且顺序合法

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 只提供 `rangeStart`、只提供 `rangeEnd`、时间格式非法、缺失 offset、超过毫秒精度，或 `rangeStart` 晚于 `rangeEnd` - THEN 返回 `VALIDATION_FAILED`（HTTP 400）并定位 `rangeStart`/`rangeEnd`，不返回任务集合
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 全天任务按业务日相交

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 一条全天任务，原始起止为同日 `18:00–09:00`（业务时区 `+08:00`） - WHEN 请求 `rangeStart=rangeEnd=当天 12:00` - THEN 该任务仍在集合内且 `total` 为 1：归整后覆盖整天，不因原始时分倒挂而漏查
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::associatedOnlyFilterNarrowsVisibilityInSql
- Assertion scope: 既有 AND 用例不含 `associatedOnly`；契约测试只断言 JPQL 文本，没有把 `associatedOnly` 与关键词/日期一起执行。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: total 与分页同一集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
- Assertion scope: SQLite 实际执行 `countQuery` 与取页；断言 `total=2` 且结果两页同源。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 公司成员均可创建任务

#### Scenario: 普通员工创建任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 职位为员工的用户创建任务 - THEN 系统接受并保存为待审核，关联用户可以按查看权限看到真实状态
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 最高层创建任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 职位为管理员或创始人的用户创建任务 - THEN 因其没有更高职位，任务进入进行中
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 上级可向下级无条件派发任务

#### Scenario: 上级派发

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 上级向下级派发任务 - THEN 保存下级关联且不需要下级确认，任务是否待审核按创建者当前职位判定
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 派发产生的任务对下级是公司任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 上级向下级派发一项任务 - THEN 该任务对下级而言来源为公司
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 本人创建的任务对本人是个人任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户创建一项仅供自己的任务 - THEN 该任务对创建者本人而言来源为个人；需要上级审核时仍进入待审核
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 审核范围按创建者当前职位判定

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 职位为部门老总或团队长的用户创建任务 - THEN 任务进入待审核，不因职位较高而免审
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 职位为管理员或创始人的用户创建任务 - THEN 因没有更高职位，任务直接进入进行中
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 系统中不存在职位严格更高的实际账号 - THEN 部门老总、团队长与员工创建的任务仍按职位层级进入待审核，管理员与创始人的任务仍进入进行中，不因账号集合改变
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 审核范围不可配置

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 检查任务的部署配置与运行期入口 - THEN 不存在审核起始层配置或调整入口，每次提交均按创建者当前职位判定
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 上级审核是有状态约束的独立动作

#### Scenario: 上级通过

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 有审核资格的上级接受待审核任务 - THEN 任务原子转为进行中，已有任务—用户关系保持不变
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 上级驳回

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 有审核资格的上级驳回待审核任务 - THEN 任务原子转为已驳回，原文及关联保留，不把驳回记录为完成
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 并发通过与驳回

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 两名上级同时审核同一待审核任务 - THEN 仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 一般编辑不能代替审核

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者通过一般编辑请求将待审核任务设为进行中 - THEN 拒绝该状态变更，不以创建者编辑权限绕过上级审核
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 没有实际上级账号不改变审核状态

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者按当前职位需要审核但系统中没有职位更高的实际账号 - THEN 任务仍按职位层级进入或保持待审核，不自动通过、不降级为无审核流程，也不生成缺少审核人的提示
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已关闭任务不能被审核

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 有审核资格的上级尝试接受或驳回已关闭任务 - THEN 拒绝该状态转换，任务保持已关闭且内容与关联关系不变
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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

### Requirement: 任务进度以状态表达

#### Scenario: 进度按状态呈现

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 任务详情展示进度区域 - THEN 展示真实任务状态及其文字含义，不生成进度百分比
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: 服务层及 SQLite 实际查询断言包含创建且关联本人的任务；仅创建未关联、失效关联、未通过状态仍被排除，total 与取页同源。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 关联关系失效后不再出现

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: SQLite 实际执行：`task_user.disabled=1` 的任务不进入集合；`total` 同步为 2。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 与状态过滤同时生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: 待审核与已驳回即使有有效关联也被排除；进行中与已关闭保留。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 不传参数时行为不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listIncludesTasksAssociatedWithSelfOrSubordinates
- Assertion scope: 服务层验证默认仍按创建者 ∪ 有效关联人返回；未做页面级回归。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 关联人扩展关键词匹配

#### Scenario: 扩展匹配不改变授权分页

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 拼音、首字母、错字或电话命中有效关联人 - THEN 只返回当前用户可查看且符合状态日期的任务，数据和 total 使用相同集合
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 全天任务以业务日覆盖

#### Scenario: 创建全天任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 业务时区为 `+08:00` - WHEN 客户端以 `2026-10-24T14:30:00+08:00`、`2026-10-24T15:30:00+08:00` 与 `allDay=true` 创建任务 - THEN 存储保持原始时刻且 `all_day=true`，响应返回 `allDay=true`，开始为 `2026-10-23T16:00:00.000Z`、结束为 `2026-10-24T15:59:59.999Z`（即业务 10-24 全天）
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 跨日全天任务覆盖每一天

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 全天任务的开始日为 `2026-10-24`、结束日为 `2026-10-26` - THEN 读取返回的开始为该业务日 `00:00:00.000`，结束为 `2026-10-26` 业务 `23:59:59.999`，覆盖三天
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 编辑不传 allDay 保持原值

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 一条 `all_day=true` 的任务 - WHEN 编辑请求只改名称、不带 `allDay` - THEN 任务仍为全天任务，读取仍返回覆盖整日的时刻
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 只改文本不覆盖库内原始时分

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 业务时区 `+08:00`，全天任务库内起止为 `2026-10-24T14:30`–`15:30` - WHEN 客户端读取详情后只改名称，并把详情返回的整日边界原样回传 - THEN 库内开始仍为 `2026-10-24T06:30:00Z`、结束仍为 `2026-10-24T07:30:00Z`
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 只改日期时沿用隐藏时分

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 编辑把日期从 10-24 改到 10-26，仍传当天 `00:00` 与 `23:59:59.999` - THEN 库内写为业务 10-26 的 `14:30`–`15:30`，时分不变
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 全天任务编辑保留秒和毫秒

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 全天任务库内的原始业务时间含 `14:30:25.123` - WHEN 编辑或重提将其业务日期改为另一日 - THEN 库内写入新日期与原有 `14:30:25.123`，读取时仍按业务日边界归整
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 全天任务拒绝超过毫秒精度

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建、编辑或重提全天任务的起止时刻含非零微秒 - THEN 返回定位到对应字段的 `VALIDATION_FAILED`，不写入任务
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 全天任务同日不同时分合法

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 全天任务以开始 `2026-10-24T18:00:00+08:00`、结束 `2026-10-24T09:00:00+08:00` 创建 - THEN 创建成功（同一业务日），读取按整日归整
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 结束日早于开始日被拒绝

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 全天任务的开始日为 `2026-10-25`、结束日为 `2026-10-24` - THEN 返回 `VALIDATION_FAILED` 并定位 `endTime`，不写入任务
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 非全天任务原样返回

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建非全天任务并以 `09:00–10:00` 读回 - THEN 返回时刻与提交瞬时一致，不归整到整日
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 有任务增改权限的操作者对待审核任务请求逻辑删除 - THEN 请求以状态冲突失败，任务仍可读取，状态仍为待审核，内容与关联关系不变
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已驳回任务不能被删除

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者对自己的已驳回任务请求逻辑删除 - THEN 请求以状态冲突失败，任务仍为已驳回，不因删除退化为可重新提交之外的状态
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 进行中任务仍可删除

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 有任务增改权限的操作者对进行中任务请求逻辑删除 - THEN 任务被标记为已删除并从集合与详情中消失，状态与完成时间保持原值
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已关闭任务仍可删除

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 有任务增改权限的操作者对已关闭任务请求逻辑删除 - THEN 删除成功，终态与完成时间不被改写，该操作不被当作编辑或重新打开
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 无权者先被权限拒绝

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 对任务没有增改权限的用户对任一状态的任务请求逻辑删除 - THEN 返回无权，不因目标状态不同而暴露任务状态或是否存在
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 创建任务可原子写入初始标签

#### Scenario: 选中已有标签随创建保存并保序

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户有任务创建权限，标签 A、B 均为有效标签 - WHEN 用户创建任务并提交 `initialTagIds=[B, A]` - THEN 创建响应与随后读取均按 B、A 返回标签，任务首标签颜色由 B 决定，任务与两条标记关系同时存在
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 重复标识去重且保持首次出现顺序

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户提交 `initialTagIds=[B, A, B]` - WHEN 服务端校验并写入初始标签 - THEN 只建立 B、A 两条有效关系，顺序为 B、A，不因重复标识报错或重排
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 未选标签不建立关系

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建任务省略 `initialTagIds` 或提交空数组 - THEN 任务按既有规则创建成功，不建立任何标签关系，也不读取或创建标签定义
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 未知或停用标签整体失败

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户选择的标签不存在、已停用或标识不是正整数 - WHEN 用户提交创建任务请求 - THEN 返回 `VALIDATION_FAILED` 并定位 `initialTagIds`，任务与标记关系都不写入
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 创建权限不因初始标签放宽

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户没有任务创建权限 - WHEN 用户携带有效 `initialTagIds` 请求创建任务 - THEN 仍返回 `FORBIDDEN`，不创建任务、不建立标记关系，也不以标签目录可读代替创建授权
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 标签写入失败不留半写任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 任务行已写入，但标记关系持久化失败 - WHEN 创建事务提交 - THEN 整次创建回滚，任务、关联人与标记关系都不留下，客户端得到真实失败而不是创建成功
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 上线前已待审核或待关闭的存量任务后来被合法处理 - THEN 按当前相关性发送结果通知，允许没有关联请求通知；不补造历史请求或给新负责人补发旧事件
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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
