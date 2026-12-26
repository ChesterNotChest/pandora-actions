# backend--notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::三名收件人各一条推送且事件只有一份`
- Assertion scope: 事件与关系仍只有一份；每个收件人一条推送，不复制事件/关系。

#### Scenario: 处理人信息留存

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（processedBy 断言）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata（历史缺失保持缺失段）
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata`
- Assertion scope: 处理人/时间/结果行为不变；推送不覆盖共享处理事实。

### Requirement: 任务审核与查看型事件具有明确分类

#### Scenario: 请求与结果配对

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonRequestResultPairing`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonRequestFactoryStateAndResultProcessor`
- Assertion scope: 对接新增产生一条 CUSTOMER_LIAISON_REQUESTED（resolutionState=OPEN、requestNotificationId=null）；审核后结案并产生一条 APPROVED/REJECTED（NOT_REQUIRED、requestNotificationId 指向请求、recordProcessor 写真实处理人/时间/结果）；不套任务审核/验收/交接轮次。
- Coverage note: 两测试均已创建；request/result specialized factory 测试需直接断言不存在可写的 `requestNotificationId` setter，请求事件由工厂置 OPEN、结果事件置 NOT_REQUIRED 并引用请求，且结果事件不会被 `resolve()` 当作开放请求。

#### Scenario: 结果无需再次处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonResultNeedsNoProcessing`
- Assertion scope: 打开通过/驳回结果可读并访问可见客户，无同意/驳回动作；canProcess=false。
- Coverage note: 测试已创建。

#### Scenario: 通知 CHECK 容纳 CUSTOMER_LIAISON 目标与事件

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMigrationMysqlTest.java::V67_1AllowsCustomerLiaisonNotificationTargetAndEvents`
- Assertion scope: 真实 MySQL 迁移后 V67.1 重建 V40/V54 的 `ck_notification_type`/`ck_notification_event`/`ck_notification_target_event`；合法插入 CUSTOMER_LIAISON 目标配 REQUESTED/APPROVED/REJECTED 与 TASK/JOURNAL 历史组合；非法插入 `(TASK, CUSTOMER_LIAISON_REQUESTED)`、`(TASK, CUSTOMER_LIAISON_APPROVED)` 及 CUSTOMER_LIAISON 配任务事件必须被 CHECK 拒绝，证明 TASK 分支是任务事件显式全集而非 `event_type <> JOURNAL_COMMENT_CREATED`。
- Coverage note: 真实 MySQL 8.0.46 执行通过；涵盖合法三事件、非法跨目标组合及迁移后的 CHECK 拒绝。

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationHierarchyCandidateTest.java::departmentHeadAndFounderDoNotReceiveEmployeeRequest`
- Assertion scope: 当前唯一审核人建立关系；部门老总/创始人仅可见不建立请求关系，推送不扩大候选。
- Coverage note: 。；不得用相邻的通用候选测试冒充层级/创始人锚点覆盖。

#### Scenario: 结果接收者去重

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::historicalRelationPersistsButIneligibleRecipientsAreDenied
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
- Assertion scope: 既有关系测试断言负责人兼关联人去重及失权关联人过滤；push 测试断言每名实际收件人一次。
- Coverage note: `NotificationPushTest`

#### Scenario: 没有合法处理人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NoEligibleProcessorNotificationMysqlTest.java::creationWithoutReviewerRejectsWithoutTaskOrNotificationWrites
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::emptyAuthoritativeCandidateCreatesNoRelationResultOrRound
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NoEligibleProcessorNotificationMysqlTest.java::creationWithoutReviewerRejectsWithoutTaskOrNotificationWrites`
- Assertion scope: 没有合法处理人时创建明确失败、不写入任务/通知；本条不新增推送测试。
- Coverage note: 该 locator 不验证“负责人/创始人兜底成功”的细节；本 change 未改该关系规则，不把它当作推送测试。

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationHierarchyCandidateTest.java::founderDoesNotReceiveAdminTaskRequest`
- Assertion scope: 创始人可见不自动建立管理员任务的请求关系；推送不扩大该集合。
- Coverage note: 与部门老总场景由层级候选测试。

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::teamLeadDepartureKeepsEmployeeResponsibleAndNewLeadReviewsSameRequest
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] `pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::关系刷新不推送`
- Assertion scope: 既有业务路径测试断言离职后负责人顺延、同一请求转交当前审核人且轮次不变；push 测试断言关系刷新不发送系统提示。
- Coverage note: `NotificationPushTest`

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::historicalCreatorWithoutCurrentRelationIsNotResultRecipient
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::historicalCreatorWithoutCurrentRelationIsNotResultRecipient`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
- Assertion scope: 既有关系测试断言历史创建人无当前关系时不成为结果收件人；push 测试断言推送目标等于实际收件人。
- Coverage note: `NotificationPushTest`

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::selfReviewPublishesApprovalWithoutReviewRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
- Assertion scope: 两条既有测试分别断言自审不生成请求、结果收件人含负责人和有效关联人；push 测试断言结果事件按实际收件人推送。
- Coverage note: `NotificationPushTest`

### Requirement: 通知访问统一校验资源权限与本人有效收件关系

#### Scenario: 无关系即不显示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::authenticationMembershipAndNotFoundAreDistinct
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::targetRightsNeverReplaceRecipientRelationship
- Assertion scope: 列表不含该通知；知道通知标识也不能读取详情或标为已读，不以目标权限代替收件关系。

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads
- Assertion scope: 同时间按 id 倒序、分页 total/last 与列表使用同一有效收件谓词（恰好填满整页 last=true）。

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

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
- Assertion scope: 乙仍有未读计数；甲的处理不会替乙清除红点或写入已读时间；个人删除互相独立。

#### Scenario: 已处理但资格仍有效仍计未读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread
- Assertion scope: 已结案但资格未变的通知继续计入未读与 UNREAD 集合，不因处理状态自动失效或自动标读。

#### Scenario: 详情成功后标已读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
- Assertion scope: 仅本人首次已读时间写入，重复提交不再次减数。

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingReadSeesCommittedFirstTimeAndCountAfterEarlierSnapshot
- Assertion scope: 两次返回同一个非空首次已读时间，后者未读数反映已提交读态；其他收件人读态独立。

### Requirement: 同一请求的处理结果对全部收件人共享

#### Scenario: 两名审核人并发提交

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
- Assertion scope: 同一审核人重复并发处理至多成功一次，不重复结案或产生矛盾结果，失败请求不增加通知读取资格。

#### Scenario: 从普通任务入口处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
- Assertion scope: 该轮请求保存真实处理人、时间及结果；通知列表和详情仍须本人有效关系，不因任务处理资格产生读取旁路；处理动作不补建历史关系。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::currentEligibleRefreshEnumeratesOnlyUniqueReviewerCandidate
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::backfillsOpenRequestForNewlyEligibleRecipient
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::ineligibleRecipientsGetNoRelation
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::resultCandidatesExcludeCommentOnlyParticipants
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::commentEventsExcludeAuthorAndKeepCreatorAssociatesAndParticipants
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::timePointEventsKeepRelationAsHistoricalCredential
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::customerEditEligibilityChangeAndCandidateIntegrity`
- Assertion scope: 客户编辑资格或查看资格变化后，新事件与读取按当前判断投递；历史事件保留读态，不被通知层复制的角色名单覆盖；修正刷新不补建客户对接请求。
- Coverage note: 测试已创建；需覆盖 `cust edit=mng` 变化，不应把创始人职位快照当作候选凭据。

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates（结果）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest（任务评论）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing（日志评论）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（请求）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::commentUnavailableDeniesReading
  - [x] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::unavailableOriginalCommentIsExcludedFromPagedInboxAndUnread
  - [x] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::sameNumericIdCommentOnJournalDoesNotSatisfyTaskCommentAvailability
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::departedOrBlindRecipientsAreDenied
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshKeepsAuthorExclusionAndResultCandidatesExcludeCommentOnlyUsers
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonFineFilterWithoutViewExpansion`
- Assertion scope: 先逐人客户查看权判断（`TargetAccess.canView` 的 boolean 客户权限查询），通过者再按事件候选（请求→在职且 cust edit=mng 创始人，结果→作者且仍看权）；CUSTOMER_LIAISON 分支先于通用任务 request 分支；仅有查看权者不因可见收到请求，失权/离职候选不进入集合。
- Coverage note: 相关现有测试/bean 的构造参数已同步；此授权细筛由单元测试覆盖；已运行的 MySQL 测试见下方对应场景。`custEditMng` 使用专用 `CustomerOperations.canManage`（mng criterion），不能复用它处 `canEdit`。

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

### Requirement: 查看型事件仅投递给相关且当前可见的人

#### Scenario: 多种身份重叠与跨资源同号

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/InformationalNotificationTest.java::taskCommentDeduplicatesParticipantsAndFiltersActorInactiveAndInvisible
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/InformationalNotificationTest.java::journalCommentUsesJournalPermissionsAndNeverTaskAssociations
- Assertion scope: 评论候选去重、排除作者及失权人员，日志候选使用日志权限且不读取任务关联；事件保留正确目标类型和评论标识。

#### Scenario: 只读目标产生评论通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::closedTaskCommentCreatesReadOnlyNotificationWithoutMutatingTask
- Assertion scope: 评论与查看型通知同事务保存，不要求原文可编辑，不改变原文、任务状态或轮次；已关闭目标只读。

#### Scenario: 任务评论收件人按当前负责人与评论者

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest
- Assertion scope: 收件候选为当前负责人、有效关联人和历史有效评论作者（去重、排除本次作者），失效关联人不新增；候选人须通过当前查看/在职/个人删除过滤。

#### Scenario: 日志评论只取作者与历史评论者

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 日志评论候选为日志创建人与历史评论者，不套用任务负责人规则，读取不要求审核资格。

### Requirement: 新增关联与关键内容变更按实际差异通知

#### Scenario: 幂等替换与重新关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
- Assertion scope: 重复关联集合不新增关联事件；移除后重新加入仅向本次新增者投递（收件关系只含该成员），不补发旧事件，原审核请求不变。

#### Scenario: 同一编辑发生重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::contentEditRequestsReviewWithoutPrematureApproval
- Assertion scope: 实际内容变更重审时只新增请求，不新发内容更新或通过；通过后只新增一条该轮通过结果。

### Requirement: 查看型通知沿用原子发布和当前目标权限

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
- Assertion scope: 在职撤销/日志停用/评论停用均拒绝读取；资格恢复重新计入且读态不变；不返回中性详情。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::customerLiaisonEventsClassifiedAsReviewOnly`
- Assertion scope: 既有评论跨页组合行为未变，沿用既有断言；新增测试断言 REVIEW 同时包含 `CUSTOMER_LIAISON_REQUESTED` 与 `CUSTOMER_LIAISON_APPROVED/REJECTED`，COMMENT/UPDATE 不包含，PENDING 只保留 OPEN 且 liaison status=PENDING 的请求。
- Coverage note: `customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts` 在真实 MySQL 8.0.46 验证：pending 请求进入 REVIEW；COMMENT/UPDATE 排除；PENDING 含开放请求；结案后 PENDING 排除该请求，作者 REVIEW 含 APPROVED 结果。`customerLiaisonEventsClassifiedAsReviewOnly` 验证 REVIEW 枚举覆盖 REQUESTED/APPROVED/REJECTED，COMMENT/UPDATE 枚举排除。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
- Assertion scope: 行为未变（处理权撤销降级段），沿用既有断言。

### Requirement: 个人通知软删除与设为未读

#### Scenario: 本人删除不影响其他收件人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::delayedReadCannotRestoreDeletedMembership
- Assertion scope: 个人设未读/幂等删除、统计及分页排除、401/403/404、他人独立、迟到标读不恢复已删除关系。
- Coverage note: 删除后跨进程重登及原事件重放的联合端到端检查未单列；行保留与原事件去重分别验证。

#### Scenario: 标为未读与访问隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::delayedReadCannotRestoreDeletedMembership
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::markUnreadAndDeleteApplyOnlyToCurrentRecipient
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::deleteRejectsMissingNotificationAndNonRecipientWithoutHide
- Assertion scope: 个人设未读/幂等删除、统计及分页排除、401/403/404、他人独立、迟到标读不恢复已删除关系。单元用例补充：本人重复设为未读与重复删除均幂等调用收件仓储；事件不存在返回 404，非收件人删除返回 403 且不调用 hide。单元层不证明跨收件人数据库状态。
- Coverage note: 删除后跨进程重登及原事件重放的联合端到端检查未单列；行保留与原事件去重分别验证。

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 创建进入 `IN_PROGRESS`，只产生一条 `TASK_REVIEW_APPROVED`，没有 `TASK_REVIEW_REQUESTED` 或 `TASK_CONTENT_UPDATED`；收件人为当前负责人与有效关联人；管理员创建时事件操作者为实际管理员；没有活动请求。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
- Assertion scope: 内容、关联人和标签每次实际变更各新增一条 `TASK_REVIEW_APPROVED`；不产生内容更新或审核请求；收件人按变更后的当前负责人与有效关联人计算；任务保持 `IN_PROGRESS`。

#### Scenario: 无变化保存不通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::unchangedContentDoesNotReopenReview
- Assertion scope: 重复保存相同内容、关联集合和标签集合后，通过、分配、请求和内容更新事件计数均不变；任务仍为 `IN_PROGRESS`。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 已驳回任务由当前负责人重提后进入 `IN_PROGRESS`，只新增一条通过结果，旧请求仍为原处理结果且旧审核人读取被拒；`requireCurrentRequest` 对旧请求返回 `STATE_CONFLICT`，不制造新的待处理请求。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
- Assertion scope: 注入收件关系写入失败后，创建、实际编辑和重新提交均整体回滚；不保留任务、通知、半条结果或通知轮次变化，重新提交失败后仍为 `REJECTED`。
- Coverage note: 未对验收完成路径注入同样的收件失败。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::completeImmediatelyPublishesClosedResultWithoutRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 创始人作为当前负责人自审验收产生自动 `TASK_CLOSED`；结果无请求关联，既有开放验收请求被 `SUPERSEDED` 且活动请求标识清空；管理员作为负责人仍需创始人审核。
- Coverage note: 未直接统计 `TASK_CLOSE_REQUESTED` 事件为零，也未逐项断言验收结果收件人集合或注入验收通知失败回滚。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingEditByCurrentSelfReviewerImmediatelyApproves
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::selfReviewApprovesPendingTaskWithoutAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::approveImmediatelySupersedesActiveRequestBoundary
- Assertion scope: 待审核任务由当前审核人本人实际编辑后进入 `IN_PROGRESS`，内容确实更新；只调用一次即时通过，不新建请求；既有活动请求被取代并清空。
- Coverage note: 覆盖创始人作为当前审核人；管理员在待审核任务上实际编辑的同类路径未单独覆盖。

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 当前审核人不是任务负责人时 `canEdit` 为 false，审核身份不取得维护权，也不触发自审；审核判定不改变任务状态。
- Coverage note: 这是权限层断言；未在服务层断言编辑请求返回 `FORBIDDEN` 且内容、状态、轮次与通知均未变化。

#### Scenario: 顺延不产生自审结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::rejectedTaskSuccessionDoesNotRebuildHistoricalResultOrCommentRecipients
- Assertion scope: 离职顺延后任务保持待审核或已驳回，不自动通过/完成；活动请求、通知轮次、既有结果与评论收件集合不变，不追加新结果或为接任人重建历史关系。
- Coverage note: 用例比较状态、请求、轮次和收件集合；未直接查询 `TASK_REVIEW_APPROVED` 事件数为零。

### Requirement: 通知采用请求式权限与收件关系模型

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（任命前拒绝段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::ordinaryReadNeverWritesNotificationRelations
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::detailRejectsIneligibleRecipientInsteadOfMasking`
- Assertion scope: 列表/详情/标读仍按本人有效关系拒绝；推送到达不是读取依据。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread（失权段）
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation`
- Assertion scope: 历史关系不放行，旧正文不返回；推送不改变该判断。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::pageExcludesEligibilityLostHistoryWithoutMasking`
- Assertion scope: 事件细筛仍生效；推送目标按事件候选计算，不扩大收件人。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationArchiveVisibilityMysqlTest.java::archivedUnreadRelationExcludedFromInbox`
- Assertion scope: 归档不触发新事件/推送；既有通知按当前权限排除。
- Coverage note: `NotificationArchiveVisibilityMysqlTest::archivedUnreadRelationExcludedFromInbox` 在隔离 MySQL 8.0.46 测试库实际通过。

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

### Requirement: 归档不触发通知且访问沿用现有权限

#### Scenario: 归档后不产生新通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies
- Assertion scope: 不调用该任务的通知刷新，不新建事件、轮次或收件投递，不伪造结案；原通知、收件关系与读态保持不变。 真实业务路径补充：归档涵盖活动与已完成任务，归档及管理员只读查阅均不增加事件或收件关系，普通通知入口排除归档资源。

#### Scenario: 归档通知不增加权限例外

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies（普通资源权限段）
- Assertion scope: 读取走普通资源查看，不借用归档 getter 放行；既有关系和读态保留但不返回脱敏详情。

### Requirement: 当前有效收件集合与单项访问一致

#### Scenario: 集合与单项一致

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
- Assertion scope: page/unread/detail/read/markUnread 共用同一派生谓词，集合成员当且仅当详情可读，未读额外按 readAt 统计。

#### Scenario: 旧收件关系不放行

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
  - [x] pandora_server/src/com/pandora/server/tests/integration/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership
- Assertion scope: 详情、标读和处理入口按当前资格拒绝，不凭历史行恢复当前资格，不另提供脱敏详情。

#### Scenario: 个人删除不复活且单项仍拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::departedUserIsSkippedEntirely
- Assertion scope: 列表与详情均不恢复，deletedAt 保持；其他有效收件人与共享处理结果不变。

#### Scenario: 个人删除关系幂等

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::personalNotificationDeleteIsIdempotentAfterPermissionLoss
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（关系存在删除段 / 关系不存在删除段 / 重复删除段）
- Assertion scope: 关系存在时写入本人 deletedAt；关系不存在时成功无操作——不报错、不建关系、不改通知事件或其他收件人关系；重复删除不改写删除时间；前端下一次请求中自然看不到该通知。 真实业务路径补充：原收件人跨部门失权后个人删除仍写本人删除时间，重复删除成功；无本人关系的用户删除也成功且不补行，其他收件人未被删除。

#### Scenario: 任务和日志同号不混用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 以 targetType + targetId + 本人关系匹配，另一类不因同号或旧缓存放行。

#### Scenario: 结果与日志通知读取不要求审核资格

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（canProcess=false 可读段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 允许列表、详情与标读，未读只按本人 readAt 计算；不因无审核资格拒绝读取，也不因此获得处理开放请求的资格。

### Requirement: 交接请求按当前任务权限和审核资格读取

#### Scenario: 交接请求仅给当前审核人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::交接请求仅给当前审核人
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::交接请求仅给当前审核人`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverRequestNewEventPushes`
- Assertion scope: 关系测试只给当前唯一审核人建立关系；push 测试单独断言新建交接请求事件按新事件合同推送一次、不广播。
- Coverage note: 。；关系建立与推送证据分开。

#### Scenario: 审核人变化沿用原交接请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求`
- Assertion scope: 同一交接请求随审核人切换关系；关系刷新不发送系统提示。

#### Scenario: 驳回后集合与计数一致收束

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::驳回后集合与计数一致收束
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::驳回后集合与计数一致收束`
- Assertion scope: 驳回/失效退出列表、total、未读与待处理；只更新原事件，不发送结果推送。

#### Scenario: 不混用其他轮次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::不混用其他轮次
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::不混用其他轮次`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverResolveDoesNotPush`
- Assertion scope: 关系测试断言交接审核不套用任务内容审核/验收；push 测试断言解析交接只更新原事件、不推送，新建交接请求事件才推送。

#### Scenario: 归档不做交接自动工作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::归档不做交接自动工作
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::归档不做交接自动工作`
- Assertion scope: 归档不新增事件/关系/推送；既有交接通知按当前权限排除。
- Coverage note: 该 MySQL 测试不单独断言 EMAS 推送；归档不推送由“关系刷新不推送”合同保证，未新增专门 push 测试。

### Requirement: 新建通知事件在事务提交后尽力推送

#### Scenario: 提交后按账号推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::新建事件提交后按收件人推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverRequestNewEventPushes`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::handoverResolveDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::allThirteenNewEventsPushToSavedRecipients`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2请求字段与EMAS合同一致`
- Assertion scope: after-commit 才调用；每个收件人一次；`PushTask.Target`、`Notification.Android.ChannelId`、`Notification.Android.VendorChannelActivity`、`Notification.Android.ExtParameters`、顶层 `IdempotentToken` 与合同一致；不出现 V1 平铺字段。参数化覆盖现有 10 个事件与同 PR 对接的 3 个事件，共 13 个枚举：`TASK_REVIEW_REQUESTED`、`TASK_REVIEW_APPROVED`、`TASK_REVIEW_REJECTED`、`TASK_CLOSE_REQUESTED`、`TASK_CLOSED`、`TASK_CLOSE_REJECTED`、`TASK_COMMENT_CREATED`、`JOURNAL_COMMENT_CREATED`、`TASK_ASSIGNED`、`TASK_HANDOVER_REQUESTED`、`CUSTOMER_LIAISON_REQUESTED`、`CUSTOMER_LIAISON_APPROVED`、`CUSTOMER_LIAISON_REJECTED`。逐事件按实际收件人断言；创始人免审查不产生三事件、不推送；回滚/重放/关系刷新不推送；即时通过使用 `TASK_REVIEW_APPROVED`，即时完成使用 `TASK_CLOSED`。
- Coverage note: `NotificationPushTest`、`NotificationPushContractTest`

#### Scenario: vivo 按通知事件选择审批或告知模板

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::eventTypeAndSnapshotsChooseVivoTemplate`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::blankTemplateIdsPreserveOriginalRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::effectiveTemplateConfigResolutionRespectsProfileAndEnvironment`
- Assertion scope: 按事件类型和持久化快照生成 vivo 模板参数，核对无模板配置时的请求以及配置的 dev 默认值和环境变量覆盖。账号目标、公共标题正文、测试模式和点击 payload 沿用原有请求字段。
- Coverage note: 真机上的 vivo 送达与点击通过 EMAS 回执和手机验证。

#### Scenario: 结案产生结果事件时按新事件推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveResultEventPushesToRecipients`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::resolveHandoverWithoutNewEventDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::requestEventDoesNotRepushOnResolve`
- Assertion scope: `resolve` 通过 `publishTaskEvent` 创建结果事件时，只为结果事件实际收件人 after-commit 推送；`resolveHandover` 只更新原事件、不新建结果事件，因此不推送；原请求事件不因结案重复推送。
#### Scenario: 事务回滚不推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::事务回滚不推送`
- Assertion scope: 回滚后 port 调用为 0，且无推送日志。
#### Scenario: 重放或关系刷新不重复推送

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::幂等重放不推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::关系刷新不推送`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::同一事件重试复用同一token`
- Assertion scope: 已存在事件/关系刷新不登记推送；同一事件同一收件人的 token 稳定且为 36 位 UUID；本地只断言重试复用同一 token、字段正确。15 分钟服务端去重/并发重复是 EMAS 官方 API 外部合同，不在本地 contract test 中伪测；如需验证须单独对真实 EMAS 测试环境做集成检查。
- Coverage note: 本地 `NotificationPushContractTest` 不验证 EMAS 服务端 15 分钟去重窗口或并发行为；这些属于官方服务行为，只在真实 EMAS 测试环境单独手测时记录。`NotificationPushTest`、`NotificationPushContractTest` 。

#### Scenario: 推送失败不影响事务

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::推送失败不回滚业务`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::端口异常只记录不抛出`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::EMAS异常日志包含请求编号和错误码`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::ECS元数据不可达时不回退静态AK`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2请求字段与EMAS合同一致`
- Assertion scope: port 异常或 ECS 元数据/角色不可用时业务已提交、事件/关系/读态不变；异常被隔离，不反向影响 Controller 响应；EMAS 响应与异常路径的 WARN 日志均记录 notificationId、recipientUserId、RequestId 和错误码；不进入循环重试，不回退静态 AccessKey。
#### Scenario: 服务端凭据使用 ECS RAM 角色

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::PushV2客户端使用ECSRamRoleCredentialProvider`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushContractTest.java::配置绑定不含AccessKey字段`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationPushTest.java::ECS元数据不可达时不回退静态AK`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::enabledFalseAssemblesNoopAndDoesNotPush`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::prodDisabledAssemblesNoop`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::enabledTrueStaticConfigMissingFailsStartup`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::enabledTrueRoleUnavailableDoesNotFailStartupAndPushBestEffort`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/EmasPushConfigurationTest.java::prodUsesSameEmasPushEnabledPlaceholder`
- Assertion scope: `EcsRamRoleCredentialProvider` 经 `credentials.Client(provider)` 注入 `Config.setCredential`；运行日志不含长期 AK；角色权限为 `mpush:PushV2`；元数据/角色不可用时运行时推送失败并 best-effort 记录，不阻止启动、不回退静态凭证。`EMAS_PUSH_ENABLED=false` 时（含 `spring.profiles.active=prod`）装配 Noop、不推送、不获取凭证；`true` 时仅缺少 AppKey/role/endpoint 等确定性静态配置必须启动失败；application.yml 与 prod 使用同一占位符，prod 不固定 true。
- Coverage note: `NotificationPushContractTest`、`NotificationPushTest`、`EmasPushConfigurationTest` 。

#### Scenario: 已展示通知不可撤回

- Test/check:
  - [X] `pandora_actions/test/field/notifications/push/notification_push_tap_test.dart::删除失权后点击按当前权限拒绝`
- Assertion scope: 客户端不尝试撤回/修改系统通知；点击后详情按当前权限拒绝。

#### Scenario: 公开契约不变

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationOpenApiContractTest.java::notificationPageDeclaresNoPushFields`
  - [X] 静态检查：`git diff -- pandora_server/openapi.json pandora_actions/openapi/openapi.json` 无本轮业务字段变化
- Assertion scope: Controller/DTO/OpenAPI/DB 迁移无新增；deviceId 不进入业务后端。
- Coverage note: `notificationPageDeclaresNoPushFields` 由新增测试方法断言，不能把既有 `notificationPageDeclaresConditionalRead` 当作本断言。

### Requirement: 客户对接审核通知投递与处理

#### Scenario: 创始人免审查通过不产生待审或结果通知

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::founderSelfReviewNoRequestOrResultNotification`
- Assertion scope: 创始人作为作者新增后记录直接 APPROVED、reviewerUserId=作者、reviewedAt 非空，不产生 CUSTOMER_LIAISON_REQUESTED 或 APPROVED/REJECTED 结果通知，不建立任何收件关系。
- Coverage note: 测试已创建；需断言 notification 与 notification_user 均无新行，不能把免审查描述成没有审核事实。

#### Scenario: 请求仅全部合资格创始人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonRequestOnlyAllEligibleFounders`
- Assertion scope: 员工新增后全部当前在职且 cust edit=mng 的创始人各建请求收件关系，作者/其他关联人员不因可见或书写身份收到，不广播。
- Coverage note: 测试已创建；需覆盖多名创始人、离职/失格创始人。

#### Scenario: 结果仅作者且按当前查看权

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryRulesTest.java::liaisonResultOnlyAuthor`
- Assertion scope: 审核后仅作者（仍看权）建结果收件关系，其他关联人员不收；作者读取结果及共享处理信息。
- Coverage note: 测试已创建。

#### Scenario: 作者撤权不收结果

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::authorRevokedReceivesNoResult`
- Assertion scope: 作者失权后不建结果收件关系，历史请求关系保留但不进列表/未读/处理入口，不返回目标内容或处理详情。
- Coverage note: 测试已创建；与 backend--customer-liaison 同名测试分别覆盖通知侧与业务侧，不能互相替代。

#### Scenario: 普通详情可审不依赖通知关系

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::detailReviewSurvivesPersonalDelete`
- Assertion scope: 创始人个人删请求通知后仍从客户详情审核成功，状态与结果通知正确；个人删除不使详情审核入口失效。
- Coverage note: `CustomerLiaisonMysqlTest::detailReviewSurvivesPersonalDelete` 在隔离 MySQL 8.0.46 测试库实际通过。

#### Scenario: 处理后请求仍可见但不可处理

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::processedRequestStillVisibleButNotProcessable`
- Assertion scope: 一名创始人处理后，另一名仍合资格创始人请求仍进列表/未读（按本人 readAt）、显示已处理结果，但 canProcess=false 不可再次处理。
- Coverage note: 测试已创建；需同时断言 `requestNotificationId` 共享处理事实与本人读态独立。

#### Scenario: 评论与标签不接受对接目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::commentAndTagRejectLiaisonTarget`
  - [X] `pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::commentRejectsLiaisonTarget`
- Assertion scope: 以 CUSTOMER_LIAISON 作评论/标签目标被按 TASK/JOURNAL 合同拒绝，不写评论/标签关系、不把 liaison id 当任务/日志；`CommentService.relatedType()`/`TagService.auditTarget()` 的穷尽 switch 对 CUSTOMER_LIAISON 显式抛「目标类型不支持」，编译期不再接受；`TargetAccess.require/canEdit` 也不落到 Journal 分支。
- Coverage note: 两测试均已创建；`TagServiceTest` 的 `new TargetAccess(...)` 构造调用已随 `CustomerOperations` 依赖同步，测试已通过。

### Requirement: 客户对接审核请求不参与任务刷新

#### Scenario: 对接请求不随人事任务刷新补建

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::customerLiaisonNotInTaskRequestRefreshScope`
- Assertion scope: `NotificationDeliveryCorrectionService.REQUEST_TYPES` 保持仅任务审核/验收/交接；开放 CUSTOMER_LIAISON_REQUESTED 不进入 refreshForUser/refreshForUsers/refreshOpenRequestsForCurrentEligible/refreshForTask 的补建范围；不产生新通知、不改历史关系/读态/个人删除/处理事实。
- Coverage note: 测试已创建；依据权威 `backend--notification` 的刷新范围仅为开放审核/验收/交接请求，客户对接请求不加入 TASK request refresh。

### Requirement: 客户对接审核通知沿用统一读取与筛选

#### Scenario: 读取按当前创始人资格过滤

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonRequestEligibilityReadFromCurrentFacts`
- Assertion scope: `InboxQuery` 使用 `viewAllCustomers`/`custEditMng`/`now` 在读取时重算：失去 cust edit=mng 或离职的创始人即使有历史关系也退出列表/total/未读/PENDING；发布时未建关系的当前合格创始人不因读取被补建；历史关系与 readAt 保留；`custEditMng` 由专用 `canManage`（edit=mng）填充，edit=stp 的用户不得成为请求候选。
- Coverage note: 在隔离 MySQL 8.0.46 测试库实际通过；测试验证当前资格变化对请求列表读取的影响。

#### Scenario: 列表与详情一致

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::liaisonNotificationListDetailConsistent`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::liaisonDetailExposesCustomerIdAndTargetId`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationOpenApiContractTest.java::notificationDetailSnapshotDeclaresCustomerId`
- Assertion scope: REVIEW 分类同时覆盖 `CUSTOMER_LIAISON_REQUESTED` 及 `CUSTOMER_LIAISON_APPROVED/REJECTED` 结果事件；列表/total/详情一致，未读按本人 readAt 计算，详情成功仅本人首次已读时间写入；CUSTOMER_LIAISON 详情 `customerId == liaison.customer_id`、`targetId == liaison.id`，非 CUSTOMER_LIAISON 详情 `customerId == null`；两份 OpenAPI snapshot 的 NotificationDetail schema 均声明可空 customerId，生成 Flutter `NotificationDetail` 含同名字段。
- Coverage note: `customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts` 与 `liaisonDetailExposesCustomerIdAndTargetId`、`notificationDetailSnapshotDeclaresCustomerId` 均已实际执行通过；后端分类在隔离 MySQL 8.0.46 测试库验证。

#### Scenario: 目标客户无权时排除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationTest/CustomerLiaisonReviewNotificationTest.java::targetCustomerUnauthorizedExcluded`
- Assertion scope: 失权后列表/total/未读排除该条，详情/标读按同一权限拒绝，不返回目标内容/处理详情/本人读态。
- Coverage note: 测试已创建；需覆盖历史收件关系仍在但当前客户查看权失效的情况。

### Requirement: 通知读取按请求去重资源权限并保持同源资格

#### Scenario: 不同事件指向同一资源只判权限一次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourceMultipleEventsReuseBatchPermissionButKeepEventFilters
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates
- Assertion scope: 对同一任务构造分配、评论、结果与请求等事件并在未读数、列表与详情读取：`sameResourceMultipleEventsReuseBatchPermissionButKeepEventFilters` 断言成员可见集合、目标可用与详情可访问，负责人因本次评论作者被排除且仅见结果，审核人可见请求但不在结果候选；`sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates` 断言同一任务两条事件下未读计数及任务、有效关联、`role_permission` 各一条批量 SQL；`unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates` 对照基线断言新增同资源重复通知按条增加未读而查询总数与任务/关联/准则查询数不增加。
- Coverage note: 可见结果按预期集合断言，未在运行时逐条调用单项 `NotificationDeliveryRules.deliverable` 做对照；SQL 计数只覆盖 `SqlCaptureStatementInspector` 捕获的 Hibernate SQL，不含组织快照 `JdbcTemplate` 查询与 `@Primary TestUsers` 内存用户事实。

#### Scenario: 多资源多用户与组织离职撤销

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::multiResourceBatchMatchesSingleRulesAcrossOrganizationDepartureAndRevocation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
- Assertion scope: `multiResourceBatchMatchesSingleRulesAcrossOrganizationDepartureAndRevocation` 在同一请求混合任务、日志评论与客户对接资源，断言用户事实缺失后未读与列表归零、详情拒绝而收件关系与既有读态保留，事实恢复后重新计入；部门归档后仅归档任务退出列表/未读/详情，恢复后回归；客户授权撤销/恢复切换对接结果通知的列表、未读与详情且保留关系行。`filtersIntersectBeforePagingAndPendingUsesCurrentRights` 断言角色降级后列表与未读归零；`journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation` 断言用户事实移除/恢复、日志停用、评论不可用下的拒绝与关系/读态保留；`batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts` 在资源批量判定层对照不同角色、部门归档、日志停用、任务负责人离职与客户授权撤销的单项/批量结果。
- Coverage note: 通知读取路径未直接构造真实调岗、`app_user` 离职/复职序列；用户事实移除/恢复使用 `@Primary TestUsers` 内存事实（`JournalMasking` 同），`batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts` 仅在资源批量判定层验证 `app_user.status='DISABLED'` 的任务单项/批量一致。多资源测试在撤销等节点断言关系行保留，但未在每个恢复节点都断言关系数量不增不减。

#### Scenario: 归档与历史无权不因批量化回退

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationArchiveVisibilityMysqlTest.java::archivedUnreadRelationExcludedFromInbox
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchReadPathsKeepArchiveHistoryCommentAndDeletedRelationExclusions
- Assertion scope: `archivedUnreadRelationExcludedFromInbox` 断言部门归档后 all/unread/pending total、未读、详情与标读全部拒绝或归零，收件关系、未读时间与事件行保留；`journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation` 断言用户事实缺失时详情与标读拒绝且关系行保留、恢复后详情/未读/标读与读态保持，日志停用与评论不可用时详情拒绝且分别保留既有读态或关系行；`personalUnreadAndDeletionPersistWithoutChangingOtherRecipients` 断言个人删除幂等、删除后列表/详情/标读/设未读拒绝、其他收件人不受影响与无关系者删除成功；`batchReadPathsKeepArchiveHistoryCommentAndDeletedRelationExclusions` 在同一请求混合归档任务请求、不可用评论与个人删除通知及可读请求/关联/评论，断言仅可读项进入列表与未读，排除项详情拒绝且关系/删除标记保留。
- Coverage note: 覆盖服务层与 HTTP 拒绝以及关系/读态保留；未单独断言拒绝路径不返回脱敏或占位响应体字段，因为测试以异常/403 为断言对象。

#### Scenario: 列表计数分页与未读同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::batchUnreadPageAndDetailStayConsistentWithRepeatedResourceEvents
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::pageSharesCandidateReviewerAndRenderFactsWithOneSnapshot
- Assertion scope: `filtersIntersectBeforePagingAndPendingUsesCurrentRights` 断言 filter/category 交集、pending 过滤、total/last、角色降级后列表/未读归零与非法筛选 400；`equalTimePagingUsesIdTieBreakerAndGetNeverReads` 断言同时间按 id 倒序、分页 total/last、GET 不写读态、标读更新未读数；`batchUnreadPageAndDetailStayConsistentWithRepeatedResourceEvents` 对同一任务四条通知断言两页 total/last/并集、UNREAD/COMMENT/UPDATE/REVIEW/PENDING 计数、未读计数与逐条详情资格一致；`pageSharesCandidateReviewerAndRenderFactsWithOneSnapshot` 断言页前审核人解析与页内渲染共享一次任务/有效关联批量查询及一次组织快照，列表 `role_permission` 查询总数为 3。
- Coverage note: `batchUnreadPageAndDetailStayConsistentWithRepeatedResourceEvents` 未在该方法内做资源权限 SQL 去重计数；查询去重由本需求其他场景与 `pageSharesCandidateReviewerAndRenderFactsWithOneSnapshot` 覆盖。

#### Scenario: 查询次数随不同资源与分块变化而不随重复通知膨胀

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::pageSharesCandidateReviewerAndRenderFactsWithOneSnapshot
- Assertion scope: `unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates` 以两条任务结果通知为基线，断言保持 distinct 任务数与事件结构增加同资源重复通知时未读按条增加而查询总数、任务/有效关联/`role_permission` 次数不变；真实数据库插入 500 与 501 条任务断言任务与有效关联批量查询由 1 次变 2 次而准则仍为 1 次；三条不同对接记录的列表请求及空列表请求均断言 `from role_permission` 总数为 3。`sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates` 断言同一任务两条事件对应任务/有效关联/准则各一次；`pageSharesCandidateReviewerAndRenderFactsWithOneSnapshot` 断言页内任务与有效关联批量查询各一次、组织快照一次且 `findPerson` 一次。
- Coverage note: SQL 计数只针对检查器捕获的 Hibernate SQL，不含经 `JdbcTemplate` 发出的组织快照三查询，也不含 `@Primary TestUsers` 内存替身下未执行的生产 `UserFactsAdapter.findFreshAll`/用户当前读 SQL；测试按片段汇总 `from role_permission` 总数为 3，未逐条按准则实体名拆分断言；生产批量用户事实读取无专门测试定位。
