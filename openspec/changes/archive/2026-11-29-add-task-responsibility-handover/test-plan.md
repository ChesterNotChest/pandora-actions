# Test Plan

勾选表示已核对测试定位及实际断言；测试执行结果保留在测试日志中。一个场景可由所列多个测试组合覆盖。

## backend--admin-audit-log

### Requirement: 动作覆盖现有业务写接口

#### Scenario: 人工交接动作准确留痕

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/TaskHandoverAuditMysqlTest.java::人工交接动作准确留痕
- Assertion scope: 每次真实请求恰好有一条对应 TASK_HANDOVER_REQUEST 或 TASK_HANDOVER_REVIEW 审计，目标 TASK 和真实操作者准确；成功时申请及决定可追溯，失败时记录错误原因及实际已知信息，不补造尚未生成的申请或决定；人工交接不记为系统顺延，不重复记录一次请求，不保存正文或完整人员名单
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 个人与组织写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::profileOrganizationGoalActionsUseFixedCodes
- Assertion scope: 分别记录个人/用户、部门成员、团队成员、部门、团队动作；成员动作带目标组织与关联用户 id，并按白名单带可用详情
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 任务与个人偏好写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::taskAndPersonalPreferenceActions
- Assertion scope: 分别记录固定任务动作或顺序动作，目标任务/用户准确，详情只保存有界标题/状态/计数/摘要，不保存完整名单或正文
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 日志写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::journalActionsUseCreateUpdateBackfill
- Assertion scope: 记录 JOURNAL_CREATE、JOURNAL_UPDATE 或 JOURNAL_BACKFILL，目标为该日志；详情带业务日与有界内容摘要；初始标签不额外拆成多条事件
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 标签与评论写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::tagAndCommentActionsUseRelatedTargets
- Assertion scope: 记录标签、标签关系或评论创建动作，目标为标签、任务/日志或评论，并按需带关联标签或资源 id；详情只保存有界名称/摘要
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 权限拒绝、校验、冲突与服务错误均产生失败动作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failureActionsUseStableCodesAcrossFamilies
- Assertion scope: 每次失败按其固定动作码追加一条失败记录，带对应稳定错误族与可用详情，不写成功记录
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

## backend--notification

### Requirement: 交接请求按当前任务权限和审核资格读取

#### Scenario: 交接请求仅给当前审核人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::交接请求仅给当前审核人
- Assertion scope: 仅为具备当前查看权的 B 建立该交接请求关系，不因被提名给 X 授权，不向全部上级或关联人建立关系
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 审核人变化沿用原交接请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 同一交接请求为 C 补齐缺失关系，B 按当前候选条件失效；保留历史关系及个人读态，不重建结果、评论或关联事件关系
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 驳回后集合与计数一致收束

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::驳回后集合与计数一致收束
- Assertion scope: 交接请求不再进入列表、total、未读或待处理集合，任务无待交接标记，不新发驳回结果；后台请求与处理审计保留且不改写他人读态
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 不混用其他轮次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::不混用其他轮次
- Assertion scope: 拒绝错误来源，负责人、任务状态及两类申请均不变；正确处理交接不自动通过任务审核或验收
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 归档不做交接自动工作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::归档不做交接自动工作
- Assertion scope: 普通 getter 排除目标，交接通知全部读取形态按同一资格排除，不新增事件、不刷新关系、不清理申请或改写归档任务
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 公共发布与业务变更原子且去重

#### Scenario: 通知写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::recipientWriteFailureRollsBackTaskResolutionAndResultTogether
- Assertion scope: 整次事务回滚，任务、请求结案、结果事件和关系均不留下半成功记录
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 重试已存在事件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::secondRefreshWritesNothingForExistingRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
- Assertion scope: 返回原事件；仅开放审核/验收/交接请求按当前规则补齐新合格审核人的缺失关系，结果、评论和历史关联事件不补建关系。不再合格者退出当前可见集合但历史行不改；不重复关系、不重置读态/个人删除/处理结果、不改变原发生时间
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 产生对应的一条结果事件，引用该轮请求；审核通过不当作成功关闭，关闭驳回不当作审核驳回
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 结果无需再次处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
- Assertion scope: 可阅读结果和访问当前仍可见的任务，没有该结果通知的同意或驳回动作
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 人事与任务变化刷新收件关系并保留读态

#### Scenario: 人事变化新增当前审核人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingAcceptanceSuccessionFounderRejectsThenNewResponsibleEditsAndCloses
- Assertion scope: 该任务相关的开放审核/验收/交接请求按当前唯一审核人规则为其补建缺失收件关系；结果、评论和历史关联事件不因该人员变化重建收件关系；已读与处理状态不被重置。
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 任务变化刷新关联通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 仅相关开放审核/验收/交接请求为新合格审核人补齐缺失关系；新事件按发布时的权限和事件候选建立关系，既有结果、评论及历史关联事件不重建关系；各类既有通知在请求时按当前权限和事件细筛排除不再合格者，重复触发不产生重复关系
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 旧审核人移出有效集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
- Assertion scope: 其当前请求事件细筛不通过，不再出现在列表、未读与处理入口；历史关系行、`readAt`、个人删除及处理结果不改写
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人顺延切换现有请求收件资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::crossDepartmentMoveSucceedsTaskToOriginalDepartmentHead
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorDepartureSucceedsToDepartmentHeadAndFounderCompletes
- Assertion scope: 同一开放请求按当前查看和当前唯一审核人筛选，新审核人未个人删除时获有效关系，旧审核人退出；不新建审核轮次、不改状态、不因新审核人同时是关联人而自动处理
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 通知交集条件逐项生效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::targetRightsNeverReplaceRecipientRelationship
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::ineligibleRecipientsGetNoRelation
- Assertion scope: 该用户不进入当前可见集合；只有查看、事件候选、在职和本人存在且未删除的关系同时满足才可请求读取，不写入派生资格状态
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 个人删除不被刷新复活

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead
- Assertion scope: `deletedAt` 保留，不因重新具备资格而恢复可见；其他收件人不受影响
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 幂等重放

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::secondRefreshWritesNothingForExistingRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
- Assertion scope: 每个通知与用户至多一条关系，当前可见集合按同一权限与事件规则幂等收敛，不改变已读时间、个人删除或结案结果
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 归档免补投

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies
- Assertion scope: 归档不触发新通知或历史补投，不触发普通负责人顺延；所有人读取既有通知均沿用资源查看与事件候选判断，不额外返回归档通知脱敏详情
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 日志作者和评论者人事变化刷新收件关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::resultAndHistoryEventsAreNeverRebuiltForUsers
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::日志人事变化不串入同号任务
- Assertion scope: 历史日志评论通知不重建收件关系，读取时按日志当前查看、事件候选、在职与未个人删除筛选；保留原关系、读态、个人删除与共享处理历史，不新增事件或轮次，不修改同号任务，不对日志执行任务负责人顺延或部门锚点授权
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 历史通知收件关系按当前权限刷新

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership
- Assertion scope: 历史关系行与读态保留，当前事件细筛不通过而退出列表、未读与处理入口；不写资格字段或个人删除时间，不返回任务正文、名称、人员或目标入口
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::rejectedTaskSuccessionDoesNotRebuildHistoricalResultOrCommentRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::resultAndHistoryEventsAreNeverRebuiltForUsers
- Assertion scope: 仅仍开放的审核/验收/交接请求可按当前唯一审核人规则为其补建缺失收件关系；旧审核人移出当前有效集合；审核/验收结果、任务评论、日志评论和历史关联事件不因该任命重建关系；不得新建事件、重置旧读态/个人删除或伪造处理结果；归档任务不补建关系。
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
- Assertion scope: 保留历史行与读态，当前请求的资源权限判断不通过即排除列表、total 与未读，详情与标读拒绝；不返回通知详情或本人读态，不以历史行或旧内容替代权限判断
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

## backend--task

### Requirement: 任务状态与动作约束

#### Scenario: 状态转换矩阵

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::acceptMovesPendingToInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::待验收交接不改变验收
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::founderWithoutAffiliationRequiresExplicitDepartment
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorWithoutAffiliationCreatesTaskReviewedByFounder
- Assertion scope: 系统仅允许下表所列转换
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 状态取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::taskStatusValueSetIsClosed
- Assertion scope: 其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingTaskCannotBeTerminated
- Assertion scope: 拒绝该状态转换，审核动作仍须由当前唯一审核人执行
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::resubmitPreservesOriginalDetailAndRelations
- Assertion scope: 保留同一任务标识、原文、部门与关联，按提交时审核人解析进入待审核或即时进行中
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
- Assertion scope: 当前负责人重新判定；本人是当前审核人时即时通过，否则回到待审核；不再按操作者职位免审
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
- Assertion scope: 该任务既有状态保持不变；只有未完成且未归档任务的失效负责人才触发顺延，之后的重新提交、实际编辑或权限修正按变化后的当前事实重算
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::editingCannotBypassReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
- Assertion scope: 写入成功后按当前审核人重新判定；本人是审核人则即时通过，否则进入待审核
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::assigneeReorderAndDuplicateReplayDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::unchangedContentDoesNotReopenReview
- Assertion scope: 按幂等成功处理，不触发重新提交判定，也不改变任务状态或通知
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 待验收任务拒绝编辑类动作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 先判维护资格，无权返回 `FORBIDDEN`；具备维护资格者返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；验收仍可由当前审核人接受或驳回
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已完成任务是生命周期终点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::closedTaskIsFinal
- Assertion scope: 拒绝请求并保持已完成，负责人、内容、完成时间、关联关系、标签和历史均不变
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已完成即逻辑删除终点且保留记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::closedIsLifecycleStateNotDeleteState
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 任务按已完成状态和当前查看权限正常读取；再次删除被拒绝，不设置删除标记、不停用关联、不清空个人名单顺序；部门归档才清空该部门任务的个人顺序
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCurrentFactsMysqlTest.java::oldTeamLeaderCannotApproveAfterCommittedHrChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
- Assertion scope: 按锁内当前状态判定，已完成或其他不可编辑状态返回 `STATE_CONFLICT`；完成不返回任务已删除，也不把负责人顺延到完成之后
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackAssigneesAndAudit
- Assertion scope: 整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务审核/通知回滚，不留下半写
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 最高层不因职位免审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorWithoutAffiliationCreatesTaskReviewedByFounder
- Assertion scope: 不再因职位层级自动免审；仅当其就是当前解析出的审核人时即时自审通过，否则仍进入或保持待审核
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 最高层编辑待审核任务按当前审核人判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingEditByCurrentSelfReviewerImmediatelyApproves
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::contentEditRequestsReviewWithoutPrematureApproval
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorWithoutAffiliationCreatesTaskReviewedByFounder
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::approveImmediatelySupersedesActiveRequestBoundary
- Assertion scope: 转为进行中并发布自动通过结果、失效旧开放请求；不是当前审核人则保持待审核，旧请求不因此结案
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
- Assertion scope: 其名称、创建者、所属部门、当前负责人、开始时间、结束时间、全天标记与状态均被记录，当前负责人等于创建者
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 完成时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
- Assertion scope: 其完成时间被记录为该任务从进行中转为已完成的时刻，驳回只恢复进行中且不记录完成时间
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务负责人申请验收进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 申请后审核驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::closureRequiresCreatorAndCurrentReviewer
- Assertion scope: 越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据；当前审核人就是负责人时按自审规则处理
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 最高层创建者免审完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 直接 CLOSED、记录完成时间并发送自动完成结果；否则进入待验收；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 顺延后的负责人可申请验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingAcceptanceSuccessionFounderRejectsThenNewResponsibleEditsAndCloses
- Assertion scope: 新负责人按当前审核人规则进入待验收或自审完成，旧创建人不能以一个已失效的历史身份抢先或重复申请
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务固定部门与负责人初始化

#### Scenario: 创建固定部门与负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::创建固定部门与负责人
- Assertion scope: 任务所属部门仍为 D、负责人仍按系统事实决定，创建者历史字段不变，任务不随人移动
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 负责人初始为创建人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::createRequiresEffectiveDepartment
- Assertion scope: `responsible_user_id` 与 `creator_id` 相同，客户端不能通过创建载荷覆盖
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 编辑不能改部门或负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::编辑不能改部门或负责人
- Assertion scope: 请求按只读/非法字段拒绝，任务部门、创建者、当前负责人及既有关系不变
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 无部门普通人员被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 返回 `VALIDATION_FAILED(departmentId)`，不创建任务，也不写入空部门或空负责人
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务旧归属与旧创建者契约退役

#### Scenario: 编辑携带归属字段被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 整单返回 400，不写入任何字段；任务部门、负责人、创建人与状态保持原值
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 创建人与负责人均可筛选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::creatorAndResponsibleFiltersIntersectVisibleScope
- Assertion scope: 分别按历史创建人、当前负责人过滤，组合时取交集；筛选只收窄当前普通可见集合，分页与 total 使用相同条件
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 筛选不恢复历史创建人权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::identityFiltersDoNotGrantVisibility
- Assertion scope: 即使筛选 creatorId 为本人或 responsibleUserId 为历史负责人，普通 getter 也不返回无权或归档任务，不因参数获得额外权限
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 旧事件筛选参数被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 返回 400 并定位参数；不把合法的 creatorId 或 responsibleUserId 查询参数视为任务写入字段
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 详情不返回旧数组

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::detailUsesSingleDepartmentAndCurrentOwnerWithoutLegacyArrays
- Assertion scope: 只含单个 departmentId、creatorId、responsibleUserId；不返回 departments、teams、负责人数组或旧关系集合
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 客户端无旧调用

- Test/check:
  - [X] python scripts/ci/check_task_client_contract.py
- Assertion scope: 普通写请求不发送禁止的归属/负责人字段，人工交接只走专用申请及审核操作；列表支持 creatorId 与 responsibleUserId 筛选，不再发送 eventType
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 当前任务负责人唯一维护及交接申请主体

#### Scenario: 负责人编辑内容和关联标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 按状态机完成写入后重新判定审核，关联人集合与标签仍按既有合同独立保存
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人重提和申请验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 使用其当前负责人身份执行，不要求仍是历史创建人，也不因顺延继承而丧失生命周期资格
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 有效关联人只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 可查看的任务详情正常返回，但上述仍提供的维护接口均返回 `FORBIDDEN`，内容、状态、关联、标签及通知不变；独立任务 DELETE 不属于这些接口，其未注册由退役场景单独检查
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人兼关联人或根可编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 按当前负责人身份允许其合法维护，不因其他身份条款否决；业务状态、审核和其他权限边界不变
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 创建人历史身份不授编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 即使任务详情仍展示创建人历史，其编辑、查看、审核和结果通知资格均不因创建身份恢复
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 审核人不因审核获得编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 只能接受/驳回其当前轮次，不能编辑内容、关联、标签、重提或申请验收
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 人工交接只经专用审核流程

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::人工交接只经专用审核流程
- Assertion scope: 前者只建立待审申请，通过前负责人不变；后者按非法字段拒绝，不能跳过交接审核
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 负责人交接经申请审核后生效

#### Scenario: 申请待审不转移责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请待审不转移责任
- Assertion scope: 任务申请写事务产生一项待审交接并原子发布交接请求事件，失败整体回滚；负责人仍为 A，X 不因被提名获得查看或维护权；任务状态、完成时间、内容审核轮次、验收轮次、创建人、所属部门、关联与标签不变
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 审核通过才更换负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 同一事务将负责人改为 X、结案申请、追加一条不可变任务版本并记录审计；任务其他字段、普通关联及既有内容审核/验收轮次不变，新负责人参与现有权限、审核资格和请求收件关系修正
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 审核未通过相当于没有申请

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核未通过相当于没有申请
- Assertion scope: 交接退出待处理与任务待交接展示，A 仍负责，任务及版本、内容审核/验收状态和轮次不变；不产生交接结果告知，后台申请记录及审计正常保留，A 可重新发起新的申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 已完成或归档禁止交接

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
- Assertion scope: 按既有状态、归档或非法字段规则拒绝；已完成负责人固定，归档读取仅管理员只读，不借交接入口读取或改写
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 待验收交接不改变验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::待验收交接不改变验收
- Assertion scope: 只按交接合同更换负责人，任务仍待验收、完成时间与原验收轮次不变；按新负责人动态解析当前验收人，不自动验收，也不开放内容、关联和标签编辑
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 提名人与审核人不是权限旁路

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::提名人与审核人不是权限旁路
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::交接目标必须属于任务部门
- Assertion scope: 越权返回 FORBIDDEN；离职、无部门或其他部门人员（包括上级）作为目标返回 VALIDATION_FAILED；上述拒绝请求不写任务、申请、版本或通知，旧创建人和管理员身份不额外放行；同部门在职人员可合法申请并产生待审申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 申请资格与审核人重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请资格与审核人重判
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverOperationsTest.java::selfReviewApprovesWithoutPendingNotification
- Assertion scope: 前者合法自审后直接生效且不生成待处理请求；审核人变化后只有新审核人能处理；X 失效时接受返回 STATE_CONFLICT，负责人不变，不能替换为其他候选，审核人仍可驳回结束申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 交接幂等并与并发事实一致

#### Scenario: 重复申请与重复处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::重复申请与重复处理
- Assertion scope: 在仍满足当前查看与归档访问边界的前提下返回同一事实结果，不重复申请、通知或版本；每次真实请求按既有合同记录一次审计。同一重试标识的不同载荷、另一目标的并行待审申请或相反审核决定返回 STATE_CONFLICT，重放不得绕过当前访问边界
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 自动修正后旧交接不能覆盖

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
- Assertion scope: 旧申请已失效、接受被拒绝，负责人仍为 B；B 可按同一交接规则申请交给合格 X，不能以旧请求直接转移
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 完成或归档与接受并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::完成或归档与接受并发
- Assertion scope: 按现有锁顺序串行并使用锁后事实；先完成/归档则交接不得改负责人，先交接则后续完成/归档保留交接结果；归档不触发交接通知或清理写入
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 部分失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::部分失败整体回滚
- Assertion scope: 负责人、申请处理事实、版本、通知和审计成功记录均回滚，不留下半完成交接
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

## backend--task-history

### Requirement: 交接版本与审计分离

#### Scenario: 通过记录一次真实变更

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::通过记录一次真实变更
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/TaskHandoverAuditMysqlTest.java::人工交接动作准确留痕
- Assertion scope: 新版本记录 X 及真实审核操作者，旧版本不变；审计可关联原申请，重复接受不再追加
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 未通过只留下后台记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::未通过只留下后台记录
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/TaskHandoverAuditMysqlTest.java::人工交接动作准确留痕
- Assertion scope: 任务内容、负责人、状态、轮次及版本数量均不变，后台记录真实申请与决定，不以事件作者或时间猜测处理人
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 恢复旧版本不恢复旧责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::恢复旧版本不恢复旧责任
- Assertion scope: 按原恢复范围恢复内容，负责人仍为 X，不恢复旧交接或旧审核决定
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

## backend--team

### Requirement: 团队停用不归档部门任务

#### Scenario: 停用团队只清理团队层

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 全部成员（含离职人员）失去团队字段，团队负责人槽清空，仍保留部门字段；部门与任务不变，既有通知按当前审核资格刷新且不新增事件
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 部门任务不被团队停用归档

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 任务仍按正常状态与权限读取，不进入归档区，不因团队停用失去部门归属
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 停用幂等且不改历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 只完成一次失效与清槽，历史关系、通知读态与处理结果不被重置
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

## backend--user

### Requirement: 负责未结任务时拦截人事变动

#### Scenario: 未结任务阻止离职

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::未结任务阻止离职
- Assertion scope: 返回 STATE_CONFLICT 并提示先交接，人员仍在职，组织归属、负责人槽、会话、任务、版本和通知不变
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 所有实际改变部门的人工入口统一拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::所有实际改变部门的人工入口统一拦截
- Assertion scope: 均由同一规则拒绝，不先清原槽、不先改角色或部门，也不先顺延任务来放行命令
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 交接待审或驳回仍不能离开

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::交接待审或驳回仍不能离开
- Assertion scope: 仍以 A 为当前负责人检查并拒绝；只有全部阻碍任务已交接通过、完成或归档后才能继续
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 完成归档和同部门变动不误拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::完成归档和同部门变动不误拦截
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::归档任务不阻碍转入新部门
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
- Assertion scope: 本条不阻止操作，继续既有授权与组织校验；已完成负责人不改，归档任务不进入修正，同部门变化仍重算审核资格
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 交接完成后按新负责人检查

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::交接完成后按新负责人检查
- Assertion scope: A 通过本条检查，X 成为后续检查对象；存在其他未交接任务时 A 仍被拒绝
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 检查与新增责任并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::检查与新增责任并发
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::concurrentCreationAndDepartureCannotLeaveInvalidResponsibility
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::concurrentHandoverApprovalAndDeparture
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::修正与接任人离职并发不遗留无效负责人
- Assertion scope: 按统一锁序和锁后事实串行决定，不能同时成功为已离职或已调离人员留下新的非法负责人事实；失败者整单回滚
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 复职不取回历史责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::复职不取回历史责任
- Assertion scope: 仍按既有规则清空归属回总候选池且保留密码，不套用在职人员调动前的拦截；不取回旧任务，异常遗留责任在同一事务走现有修正，失败整体回滚
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::无需人工改派
- Assertion scope: 检查通过后离职成功并清空该组织负责人槽，不要求先补任组织岗位；保留后置修正，系统顺延主要用于失效责任的数据修复，不用顺延替代任务交接放行离职
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycleRepeatedDisableClearsResidualSlot
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::离职一次清理全部引用
- Assertion scope: 再次清理成功且不报冲突；已失效归属不被复活，不产生重复有效关系或重复审核轮次
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::离职一次清理全部引用
- Assertion scope: 其状态为 `DISABLED`、负责人槽全部为空、会话撤销；任务关联与通知历史保留，用户归属字段保留，受影响任务按当前事实顺延
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 中途失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::disableFailureRollsBackStatusAndLeader
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::sessionFailureRollsBackDeparture
- Assertion scope: 事务回滚，用户仍为办理前状态，负责人引用、归属字段、任务与通知全部保持办理前值
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

## frontend--field-notification

### Requirement: 交接通知只处理对应申请

#### Scenario: 接受和驳回走交接接口

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::接受和驳回走交接接口
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::交接请求进入详情且处理后当前集合和计数刷新
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::交接通知不能触发任务内容审核
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::当前审核人在任务详情处理交接
- Assertion scope: 携带原申请及通知身份调用专用交接审核动作，防重复提交；刷新列表与计数，不调用任务内容审核或验收动作，通知详情没有一键审核
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 失效条目不继续操作

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::失效条目不继续操作
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::失效交接通知不恢复新申请的处理资格
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::停留期间交接失效时收束按钮并刷新集合计数
- Assertion scope: 以后端处理结果收束旧入口并刷新，不重复处理或提前显示负责人已经更换
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 查看型通知只表达阅读且进入对应内容

#### Scenario: 评论已读不等于处理

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::TASK_COMMENT_CREATED marks only personal read state and offers viewing
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::JOURNAL_COMMENT_CREATED marks only personal read state and offers viewing
- Assertion scope: 红点消失，状态仍为查看通知，不出现同意、驳回、处理人或“已处理”
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 打开评论所属页面

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::任务评论通知进入任务详情并定位原评论
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::日志评论通知进入只读日志全文并定位原评论
- Assertion scope: 进入对应任务/日志的实际内容及评论区并定位原评论；超过当前评论页时可按既有分页继续定位，已不存在时给中性说明，不伪造评论
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 所有实现界面文档交付

- Test/check:
  - [X] openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/NOTIFICATION_UI_REVIEW.md
  - [X] pwsh -NoProfile -Command "$t=tar -tf openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/notification-screenshots-20261103.tar; $need=@('review/notification-center/light/02-original-list.png','review/notification-center/dark/02-original-list.png','review/notification-center/light/03-review-request.png','review/notification-center/dark/03-review-request.png','review/notification-center/light/19-review-actions.png','review/notification-center/dark/19-review-actions.png','review/notification-center/light/21-task-comment-target.png','review/notification-center/dark/21-task-comment-target.png','review/notification-center/light/22-journal-comment-target.png','review/notification-center/dark/22-journal-comment-target.png','review/notification-center/light/14-masked-task.png','review/notification-center/dark/14-masked-task.png','review/notification-center/light/15-masked-journal.png','review/notification-center/dark/15-masked-journal.png'); $missing=$need|Where-Object{$_ -notin $t}; if($missing){throw ('missing: '+($missing -join ','))}"
- Assertion scope: 所属 OpenSpec 归档变更的 evidence 文档汇总首版与新增界面，图片按归属打包为 tar，覆盖浅/深色主题、列表、详情、处理页、评论目标、失权占位，注明样例数据与真实测试边界；不得以截图代替测试结果
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 收件关系刷新后的通知展示

#### Scenario: 新审核人看到既有事件

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::新审核人看到既有事件
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
- Assertion scope: 负责人未变时新审核人可见开放审核/验收/交接请求；负责人顺延时仅仍开放的内容审核/验收请求可补投，旧交接申请失效；新关系已读为空、处理状态按原事件真实展示，不重复条目或重置既有读态
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 刷新不重置已读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead
- Assertion scope: 本人读态、个人删除状态、共享处理人、处理时间与结果保持不变，不重新标为未读
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 旧审核人移出列表

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::旧审核人移出列表
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 该请求通知从当前列表、未读与处理入口移除，历史关系与已读时间仍保留，不伪造处理结果；其结果/评论通知若仍满足各自候选及查看权则保留
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::taskLevelRefreshRebuildsOnlyOpenRequestRelations
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求刷新只显示当前集合并保留结果读态
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
- Assertion scope: 列表按当前审核人显示仍开放的内容审核/验收请求；原负责人交接申请失效并退出列表与处理入口、不补投；已读与历史处理状态保留，旧负责人/旧审核人不出现处理入口
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 归档不补投

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::archivedTaskIsSkippedByTaskLevelRefresh
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::部门归档 后通知列表清除旧条目且详情拒绝访问
- Assertion scope: 归档不新建事件或刷新收件关系；既有任务通知因普通 getter 不返回目标而从本次列表、未读与详情中排除，原通知关系与读态保留；管理员身份不使通知接口改用归档 getter
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

## frontend--field-task-detail

### Requirement: 当前负责人只读展示与专用交接入口

#### Scenario: 展示当前负责人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
- Assertion scope: 当前负责人作为只读字段展示，历史创建人若展示不获得任何操作资格
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 顺延后详情刷新

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
- Assertion scope: 负责人显示服务端新值，旧负责人不因历史身份保留编辑入口，审核入口按其是否另具当前审核资格独立判定；没有独立删除入口，任务状态与历史不变
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 无绕过审核的直接转交入口

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::无绕过审核的直接转交入口
  - [X] python scripts/ci/check_task_client_contract.py
- Assertion scope: 不存在直接改写负责人的控件或接口调用；正常变更只经专用申请审核生效，自动顺延主要服务于负责人失效的数据修正
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 旧创建人无操作

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::重复申请与重复处理
- Assertion scope: 若服务端不授权查看则显示无权；即使通过当前组织锚点可查看，也不因历史创建身份出现编辑、重提、申请验收或独立删除动作；若其独立具备当前审核资格，审核/验收入口仍按该资格显示
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已完成负责人保持完成时值

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已完成任务保留读取的负责人且不发送维护请求
- Assertion scope: 仍显示完成时负责人，页面只读；无权人员按既有权限被拒绝，不把保留负责人当作授权
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 当前负责人通过专用交接入口移交责任

#### Scenario: 提交后仍显示原负责人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::提交后仍显示原负责人
- Assertion scope: 负责人卡仍显示 A，申请入口位于该卡且待审时禁用重复申请；等待审核和目标 X 嵌入现有状态区域，无箭头或独立卡片；内容审核/验收状态不变，不本地赋予 X 权限
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 拒绝后正常继续任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::拒绝后正常继续任务
- Assertion scope: 移除待交接提示，A 保持原维护资格和任务事实，不把任务展示为已驳回或增加交接失败状态
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 通过后刷新权限与身份

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::通过后刷新权限与身份
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 刷新身份和动作资格，A 只按仍保留的普通关联或组织锚点访问；无权时退出详情，不自动将 A 加为关联人
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 只读任务和非法候选

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::只读任务和非法候选
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::交接查找与搜索始终限定任务部门，排除当前负责人
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::快速重复点击只打开一个人员选择页
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::窄屏下身份卡等高且交接按钮可用
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::组织归档和人员离职后刷新不复用旧目录
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::交接目标必须属于任务部门
- Assertion scope: 前者不显示申请交接入口；选择器仅列任务所属部门在职人员，目标失效时显示后端业务错误且不改变负责人；长姓名、窄屏和重复点击仍可正常完成选择和确认
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 当前审核人在任务详情处理交接

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::当前审核人在任务详情处理交接
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::审核资格变化后提交被拒并收束交接入口
- Assertion scope: 在既有任务详情展示 A、X 及绑定申请的交接审核区域，经确认后调用专用接受/驳回动作；不与任务内容审核/验收按钮混用，不因审核身份取得普通编辑权，失去当前资格时收束入口
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
- Assertion scope: 可见其名称、所属部门、当前负责人、进度、详情、关联人、截止时间，不出现优先级或紧急程度，部门与负责人不可编辑
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 部门负责人经锚点打开非关联任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::当前负责人只读与操作边界
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::顺延后仅当前负责人获得维护入口且历史创建人保持不变
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 服务端按部门组织锚点允许读取，详情正常展示；不因可查看而出现编辑入口，编辑仍只对当前负责人
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 时间精确到时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务详情只显示日期，已记录的完成时间仍显示完整时分
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比
- Assertion scope: 开始与截止时间按 `YYYY.MM.DD 周X HH:mm` 显示到分钟，已完成任务的完成时间同样带时分
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::全天任务：详情只显示日期，编辑复用日期入口并保留标记
  - [X] pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::全天任务详情只显示日期，已记录的完成时间仍显示完整时分
- Assertion scope: 开始与截止只显示日期与星期，不出现 `HH:mm`；完成时间若已记录仍显示完整时分
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

## standard--backend-data-model-common

### Requirement: 任务单值归属及负责人合法写入

#### Scenario: 任务当前归属非空

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
- Assertion scope: 其 `department_id` 与 `responsible_user_id` 均非空且引用真实记录，不出现无部门或无负责人任务
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人只经合法责任变更写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::编辑不能改部门或负责人
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHandoverHistoryMysqlTest.java::恢复旧版本不恢复旧责任
- Assertion scope: 整单返回 400 `VALIDATION_FAILED`，其它字段也不写入；负责人只在创建初始或未完成且未归档的交接审核通过/系统顺延事务中写入，已完成不可改写，任务版本不得被当作当前负责人来源
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 历史版本不约束当前事实

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 版本中的空部门/负责人或缺字段只作历史审计，不被应用到当前任务，也不通过读取触发顺延
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 交接申请保存事实且不物化资格

#### Scenario: 待审事实独立于任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请待审不转移责任
- Assertion scope: 保存 A、X 和申请身份，任务负责人仍为 A，任务状态与审核轮次不被申请状态替代
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 结案保留事实但不展示待办

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核未通过相当于没有申请
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::重复申请与重复处理
- Assertion scope: 后台记录真实处理事实，任务详情不再返回该项为待审；不持久化另一份当前权限或可离职布尔值
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 新增结构不回填业务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverSchemaMysqlTest.java::新增结构不回填业务
- Assertion scope: 原任务、负责人、版本、通知关系及组织数据不变，新申请集合为空，不补造历史申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 通知收件关系保留历史且资格按当前事实派生

#### Scenario: 资格失效保留历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMigrationMysqlTest.java::notificationEligibilityDerivationAddsNoColumnOrMigration
- Assertion scope: 其历史关系、`readAt` 与个人 `deletedAt` 不变，当前请求按资源权限或事件细筛排除该关系，不另写资格字段
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 资格恢复不复活个人删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::departedUserIsSkippedEntirely
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
- Assertion scope: 个人 `deletedAt` 保留，该关系不重新进入当前可见集合；不得清空删除时间或另插重复关系绕过个人删除
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。
