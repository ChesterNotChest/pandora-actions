# backend--notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 核对多个收件人读态独立、普通任务审核结案、共享 APPROVED、实际处理人及时间、单一结果通知。
- Coverage note: 共享用例；精确三名收件人和处理人改名后的快照组合未单独覆盖。

#### Scenario: 处理人信息留存

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 核对多个收件人读态独立、普通任务审核结案、共享 APPROVED、实际处理人及时间、单一结果通知。
- Coverage note: 共享用例；精确三名收件人和处理人改名后的快照组合未单独覆盖。

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 审核驳回/重提/通过与关闭驳回/通过产生六类事件，新旧请求不复用。

#### Scenario: 结果无需再次处理

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 收件人打开审核通过或关闭成功等结果通知 - THEN 可阅读结果和访问当前仍可见的任务，没有该结果通知的同意或驳回动作
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
- Assertion scope: 候选来自所有角色事实，投递只接受在职且 canReview 与 canView 同时成立的人员。
- Coverage note: 具体部门直属/下属团队/多组织的通知接收集合仍需组织集成组合补核。

#### Scenario: 结果接收者去重

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 创建者与关联人去重，并按当前目标查看权过滤不可见关联人。

#### Scenario: 没有合法处理人

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 请求发生时没有任何合法处理人 - THEN 任务仍按现有规则等待审核；事件可以存在但没有收件关系，不自动通过，也不为无权人员制造通知
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 通知列表与详情只按本人收件关系授权

#### Scenario: 无关系即不显示

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::authenticationMembershipAndNotFoundAreDistinct
- Assertion scope: 认证、本人收件关系与不存在错误分离；新负责人无历史列表关系。

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads
- Assertion scope: 相同事件时间按ID倒序分页，total/last一致，GET不标读。

### Requirement: 历史通知不补发且按当前目标权限脱敏

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedMaskedAndMissingTargetsRemainUnreadUntilPersonalRead
- Assertion scope: 权限撤销及目标删除返回脱敏/不可用占位，历史本人关系保留且计入未读。
- Coverage note: 前端目标删除后的按钮与缓存组合需结合页面用例补核。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients
- Assertion scope: 重复发布返回旧事件，不重新计算或补建收件关系。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedMaskedAndMissingTargetsRemainUnreadUntilPersonalRead
- Assertion scope: 权限撤销及目标删除返回脱敏/不可用占位，历史本人关系保留且计入未读。
- Coverage note: 前端目标删除后的按钮与缓存组合需结合页面用例补核。

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 核对多个收件人读态独立、普通任务审核结案、共享 APPROVED、实际处理人及时间、单一结果通知。
- Coverage note: 共享用例；精确三名收件人和处理人改名后的快照组合未单独覆盖。

#### Scenario: 详情成功后标已读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient
- Assertion scope: 重复/并发本人标读返回首次时间，另一收件人仍未读。

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingReadSeesCommittedFirstTimeAndCountAfterEarlierSnapshot
- Assertion scope: 强制事务交错后，后提交者看到已提交的首次时间和权威未读数。

### Requirement: 同一请求的处理结果对全部收件人共享

#### Scenario: 两名审核人并发提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
- Assertion scope: 同轮相反处理只有一个成功，任务/共享结果一致且仅一份结果事件。

#### Scenario: 从普通任务入口处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 核对多个收件人读态独立、普通任务审核结案、共享 APPROVED、实际处理人及时间、单一结果通知。
- Coverage note: 共享用例；精确三名收件人和处理人改名后的快照组合未单独覆盖。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
- Assertion scope: 候选来自所有角色事实，投递只接受在职且 canReview 与 canView 同时成立的人员。
- Coverage note: 具体部门直属/下属团队/多组织的通知接收集合仍需组织集成组合补核。

### Requirement: 公共发布与业务变更原子且去重

#### Scenario: 通知写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::recipientWriteFailureRollsBackTaskResolutionAndResultTogether
- Assertion scope: 投递关系写失败时任务、原请求处理状态和结果事件整体回滚。

#### Scenario: 重试已存在事件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients
- Assertion scope: 重复发布返回旧事件，不重新计算或补建收件关系。

### Requirement: 查看型事件仅投递给相关且当前可见的人

#### Scenario: 多种身份重叠与跨资源同号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/InformationalNotificationTest.java::taskCommentDeduplicatesParticipantsAndFiltersActorInactiveAndInvisible
  - [X] pandora_server/src/com/pandora/server/tests/InformationalNotificationTest.java::journalCommentUsesJournalPermissionsAndNeverTaskAssociations
- Assertion scope: 任务评论候选去重并排除操作者/离职/不可见者；日志评论只复用日志权限与参与者。
- Coverage note: 任务与日志同号的完整API串联仍待补核。

#### Scenario: 只读目标产生评论通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 日志评论通知持久保存原目标和commentId，canProcess=false，无虚假处理人。

### Requirement: 新增关联与关键内容变更按实际差异通知

#### Scenario: 幂等替换与重新关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
- Assertion scope: 初始/重复关联不重复投递，移除后重新关联产生新事件，活动请求不变。

#### Scenario: 同一编辑发生重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::changedContentPublishesInformationalEventButNoOpDoesNot
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest
- Assertion scope: 实际内容变化产生查看型通知，无变化不产生；评论通知保留活动审核请求。
- Coverage note: 同次编辑引发重审的每个内容字段组合仍需补核。

### Requirement: 查看型通知沿用原子发布和当前目标脱敏

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [ ] python scripts/ci/run_checks.py backend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 日志被删除、原评论不可用或收件人失去日志查看资格 - THEN 本人历史收件关系仍保留，返回中性说明和独立读态，隐藏评论 id 与目标敏感内容，禁止目标访问
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
- Assertion scope: 核对读态/类型交集在分页前执行、撤销处理权不出现在待处理、新任用户没有旧通知。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
- Assertion scope: 核对读态/类型交集在分页前执行、撤销处理权不出现在待处理、新任用户没有旧通知。

### Requirement: 个人通知软删除与设为未读

#### Scenario: 本人删除不影响其他收件人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::delayedReadCannotRestoreDeletedMembership
- Assertion scope: 个人设未读/幂等删除、统计及分页排除、401/403/404、他人独立、迟到标读不恢复已删除关系。
- Coverage note: 删除后跨进程重登及原事件重放的联合端到端检查未单列；行保留与原事件去重分别验证。

#### Scenario: 标为未读与访问隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::delayedReadCannotRestoreDeletedMembership
- Assertion scope: 个人设未读/幂等删除、统计及分页排除、401/403/404、他人独立、迟到标读不恢复已删除关系。
- Coverage note: 删除后跨进程重登及原事件重放的联合端到端检查未单列；行保留与原事件去重分别验证。
