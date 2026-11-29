# backend--notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
- Assertion scope: 同一事件为多个合法收件人建立不重复的关系；各收件人读态、个人删除互相独立，不存在终端推送副本。请求类事件仍只取当前唯一审核人。

#### Scenario: 处理人信息留存

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（processedBy 断言）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata（历史缺失保持缺失段）
- Assertion scope: 处理人/时间/结果据实留存且不随后续改名变化；读取按当前资格校验，无权者不得读取处理快照。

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

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/integration/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership（投递段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
- Assertion scope: 请求只投给当前唯一审核人（B 的 `TaskReviewerResolver` 只读解析）且通过目标查看的人；同部门其他负责人、历史创建人或仅有查看权的关联人不建立请求关系。
- Coverage note: 唯一性的底层解析与顺延由 B 实现/测试；本变更只消费其只读结果，不重复实现，也不以通知层角色名单替代。

#### Scenario: 结果接收者去重

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 结果候选（当前 `responsible_user_id` ∪ 有效关联人）去重；失去查看权者不新增本次关系，既有历史行保留但不提供列表条目、详情或未读资格。

#### Scenario: 没有合法处理人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::emptyAuthoritativeCandidateCreatesNoRelationResultOrRound
- Assertion scope: 不自动通过、不新建审核轮次，也不为无权人员制造通知。

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
- Assertion scope: 根用户经部门锚点查看、管理员任务由创始人审核，以及请求仅为当前可查看的唯一审核人建立关系分别有组件断言。
- Coverage note: 这些组件检查共享该场景覆盖，尚未把管理员创建任务到创始人请求的全部步骤装配为一条独立数据库用例。

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [x] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::poolInvalidationFallsBackToFounderWhenDepartmentLeaderVacant
- Assertion scope: 人事命令触发真实顺延，当前唯一审核人取得开放请求关系，原收件关系保留但退出当前列表。

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 结果只取当前负责人及有效关联人；创建者身份本身不是候选依据。

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 自审不生成请求；结果候选包含实际操作者本人（其当前负责人身份）与有效关联人，去重后各一条，结果不排除作者。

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
- Assertion scope: 新事件与刷新按同一原子“先查看、再事件细筛”判定，不被通知层复制的角色名单覆盖；请求只认当前唯一审核人，结果候选只有当前负责人 ∪ 有效关联人（不含评论参与者、不排除自审作者），评论候选为当前负责人 ∪ 有效关联人 ∪ 历史评论作者并排除本次作者，时点型事件凭既有关系为历史候选凭据；历史事件保留读态。开放请求刷新只枚举权威审核人候选，不扫描全部职位用户。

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
- Assertion scope: 先逐人执行资源查看判断，再按事件类型细筛；评论去重并排除本次作者，结果保留自审本人；仅查看权者不因可见收到全部事件；失权/离职候选不进入集合；评论不可用（停用/删除）时资格不成立；刷新保留作者排除合同，仅评论者不被补投结果。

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
- Assertion scope: 只返回本人当前有效、未读的评论，total/last 为该交集，重复时间按 id 倒序。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
- Assertion scope: 当前权限或事件细筛不通过的通知退出 ALL/UNREAD/PENDING 及未读计数；历史行与 readAt 保留；若仅请求已处理但收件资格未变，仍保留当前可见关系与读态。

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
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
- Assertion scope: 创建时实际操作者为当前审核人，保存初始关联后产生一次通过结果，不产生待处理请求。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
- Assertion scope: 内容、关联及标签的实际变更分别只产生一次通过结果，按当前负责人与有效关联人建立关系。

#### Scenario: 无变化保存不通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
- Assertion scope: 无变化的内容、关联及标签写入不新增通知。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 旧轮次保持结案且不再可处理，新自审产生通过结果；处理历史保留。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
- Assertion scope: 创建、编辑或重新提交连同通知整体回滚，不留半成功记录。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
- Assertion scope: 创始人作为当前负责人自审完成，管理员作为当前负责人仍由创始人审核；自审结果不产生待处理请求。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::selfReviewApprovesPendingTaskWithoutAnotherRequest
- Assertion scope: 待审核任务由具备编辑资格且恰为当前审核人的操作者实际修改后即时通过，不另建请求。

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesAndLosingViewRightDeniesReading
- Assertion scope: 无编辑权者返回 FORBIDDEN，内容、状态、轮次和通知均不改变。

#### Scenario: 顺延不产生自审结果

- Coverage note: 顺延由 B 的 `TaskResponsibleSuccession` 实现并在 D8 端口内调用；本变更只在其后刷新收件资格，不产生结果事件。该“顺延不产生自审结果”的端到端组合由 B 的顺延测试与 C 的刷新测试共同覆盖，不单列为 C 方法。

### Requirement: 通知采用请求式权限与收件关系模型

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（任命前拒绝段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::ordinaryReadNeverWritesNotificationRelations
- Assertion scope: 无关系者知道 id 也不放行；不因请求建立或恢复关系，不返回脱敏详情或历史读态；请求式读取不补建收件关系、不更新资格、不顺延、不创建事件——通知刷新只由业务写命令经统一修正端口触发。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread（失权段）
- Assertion scope: 列表、total、未读、详情和标读一致拒绝；不以事件候选、旧收行、通知快照或缓存恢复详情；查询不改写关系与读态。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
- Assertion scope: 第二阶段排除该请求通知，历史关系不放行；同一人作为有效关联人仍可依结果或评论事件的各自候选规则读取对应通知（关联人身份保留任务入口）。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [x] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies
- Assertion scope: 普通任务 getter 无法取得目标，列表与计数均排除该通知，详情和标读拒绝；不调用管理员归档 getter，不新增事件或刷新收件关系，原关系、readAt、个人删除及共享处理结果全部不变。 真实业务路径补充：归档前存在团队长审核请求，归档后其列表集合排除、详情拒绝，历史收件状态保留，未生成新事件或关系。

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
