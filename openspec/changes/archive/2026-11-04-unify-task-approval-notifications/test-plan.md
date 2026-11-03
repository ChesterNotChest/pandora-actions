# Test Plan

## backend--notification

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 补充断言：审核和关闭的通过/驳回事件类型及每轮请求引用分别正确；人工创建在审核前通过数为零，通过后为一。

#### Scenario: 结果无需再次处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
- Assertion scope: 即时通过使用 NOT_REQUIRED，按创建者/当前有效关联人去重及权限过滤且不能再次处理；自动结果有明确原因而无人工处理人，人工及既有无请求结果保留真实处理人和时间。

### Requirement: 新增关联与关键内容变更按实际差异通知

#### Scenario: 幂等替换与重新关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
- Assertion scope: 重复关联集合不新增关联事件；移除后重新加入仅向本次新增者投递，不补发旧事件。

#### Scenario: 同一编辑发生重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::contentEditRequestsReviewWithoutPrematureApproval
- Assertion scope: 实际内容变更重审时只新增请求，不新发内容更新或通过；通过后只新增一条该轮通过结果。

### Requirement: 免审转换产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
- Assertion scope: 真实创建服务保存进行中任务，创建者与有效可见关联人各收到一次通过，无申请或内容更新。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::exemptCreatorPublishesApprovalWithoutReviewRequest
- Assertion scope: 真实内容、关联和标签编辑每次实际变更仅发一个通过结果，收件人为变更后当前合法相关人，无申请或内容更新。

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

## backend--task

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

## frontend--field-notification

### Requirement: 审核结果使用统一工作变动提示

#### Scenario: 创建和编辑审核通过文案一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesInListAndDetail
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::approval results show the same work change message in list and detail
- Assertion scope: 后端新事件以及种入旧正文的历史通过事件在列表/详情返回约定提示；前端列表与详情展示同一正文，不显示内容更新或审核动作。

#### Scenario: 成功关闭提示工作动向

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesInListAndDetail
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::closed results show the work direction message in list and detail
- Assertion scope: 新事件以及种入旧正文的历史关闭事件在列表/详情包含任务名与约定工作动向提示，前端显示一致。

#### Scenario: 失权结果通知不泄露任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::historicalRelationPersistsButAllTargetAndPeopleFieldsAreMasked
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesInListAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::masked result messages never restore the task name
- Assertion scope: 后端失权响应隐藏正文/名称/人员；前端列表与详情仅显示中性说明且无目标入口。
