# Test Plan

定位与断言已随实现（PR #89）核实；拆分时的计划定位已替换为真实测试方法。合并 dev 后已消费 A 的 `responsible_user_id` 与 B 的 `TaskReviewerResolver`/`TaskResponsibleSuccession`，结果候选改为当前负责人、请求候选改为当前唯一审核人，不再使用创建者代理或 `canReview(creatorId)` 旧口径。PR #92 后组织人事写入口改由 A 的 `OrganizationResourceRepairPort.repair(Change)` 进入 C，旧 `RelationLifecycleService` 组织路径与对应 SQLite 测试随 A 退役；C 的通知/修正契约测试仍按真实方法映射。没有单独测试落点的跨分工场景只保留 Coverage note，不虚报已验证。

## backend--notification

### Requirement: 通知事件与个人收件关系独立保存

#### Scenario: 同一事件投递多人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
- Assertion scope: 一个请求事件建立多条不重复的收件关系；各收件人读态、个人删除互相独立，不存在终端推送副本。

#### Scenario: 处理人信息留存

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（processedBy 断言）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata（历史缺失保持缺失段）
- Assertion scope: 处理人/时间/结果据实留存且不随后续改名变化；读取按当前资格校验，无权者不得读取处理快照。

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership（投递段）
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
- Assertion scope: 请求只投给当前唯一审核人（B 的 `TaskReviewerResolver` 只读解析）且通过目标查看的人；同部门其他负责人、历史创建人或仅有查看权的关联人不建立请求关系。
- Coverage note: 唯一性的底层解析与顺延由 B 实现/测试；本变更只消费其只读结果，不重复实现，也不以通知层角色名单替代。

#### Scenario: 结果接收者去重

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 结果候选（当前 `responsible_user_id` ∪ 有效关联人）去重；失去查看权者不新增本次关系，既有历史行保留但不提供列表条目、详情或未读资格。

#### Scenario: 没有合法处理人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::lateEligibleReviewerProcessesWithoutBackfilledRequestRecipient
- Assertion scope: 不自动通过、不新建审核轮次，也不为无权人员制造通知。

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 自审不生成请求；结果候选包含实际操作者本人（其当前负责人身份）与有效关联人，去重后各一条，结果不排除作者。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 旧轮次保持已结案且不再可处理；角色变化后旧审核人不再是请求候选，详情按资格谓词拒绝，共享处理结果留存。

#### Scenario: 历史创建人不是结果收件人 / 负责人顺延后请求改投新审核人 / 创始人经部门锚点收到管理员任务的审核请求

- Coverage note: `responsible_user_id`、负责人顺延与部门锚点查看由 A/B 提供；本变更的刷新入口与派生谓词消费这些权威事实。此处保留 Coverage note，不把跨功能组合场景冒充单一测试已覆盖。

### Requirement: 历史通知收件关系按当前权限刷新

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership（拒绝段）
- Assertion scope: 调队后详情/标读按资格谓词拒绝（不返回脱敏详情），关系行与读态保留；新负责人无关系同样拒绝且不补投历史。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
- Assertion scope: 资格新增经修正入口显式补齐（deliveredAt=刷新时刻、readAt 空）；资格失效者移出当前集合；不新建事件、不重置旧读态/个人删除；归档任务不补投。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread（任务停用段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation（日志停用段）
- Assertion scope: 目标停用后详情/标读拒绝，关系行与读态保留；不以历史行或旧内容替代权限判断。

### Requirement: 查看型事件仅投递给相关且当前可见的人

#### Scenario: 任务评论收件人按当前负责人与评论者

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest
- Assertion scope: 收件候选为当前负责人、有效关联人和历史有效评论作者（去重、排除本次作者），失效关联人不新增；候选人须通过当前查看/在职/个人删除过滤。

#### Scenario: 只读目标产生评论通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::closedTaskCommentCreatesReadOnlyNotificationWithoutMutatingTask
- Assertion scope: 评论与查看型通知同事务保存，不要求原文可编辑，不改变原文、任务状态或轮次；已关闭目标只读。

#### Scenario: 日志评论只取作者与历史评论者

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 日志评论候选为日志创建人与历史评论者，不套用任务负责人规则，读取不要求审核资格。

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建/编辑即时通过、无变化不通知、重新提交隔离旧轮次、失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 每次实际业务变更产生一条通过结果，按当前负责人与有效关联人投递；无变化不产生事件；旧请求不再可处理。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
- Assertion scope: 创建、编辑或重新提交连同通知整体回滚，不留半成功记录。

#### Scenario: 最高层本人验收即时完成 / 最高层实际编辑待审核任务即时通过

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
- Assertion scope: 同事务生成自动结果并失效旧请求，不生成对应请求事件；不是当前审核人时保持待审核。

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesAndLosingViewRightDeniesReading
- Assertion scope: 无编辑权者返回 FORBIDDEN，内容、状态、轮次和通知均不改变。

#### Scenario: 顺延不产生自审结果

- Coverage note: 顺延由 B 的 `TaskResponsibleSuccession` 实现并在 D8 端口内调用；本变更只在其后刷新收件资格，不产生结果事件。该“顺延不产生自审结果”的端到端组合由 B 的顺延测试与 C 的刷新测试共同覆盖，不单列为 C 方法。

### Requirement: 接收规则复用权威权限与关系事实

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::backfillsOpenRequestForNewlyEligibleRecipient
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::ineligibleRecipientsGetNoRelation
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryRulesTest.java::resultCandidatesExcludeCommentOnlyParticipants
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryRulesTest.java::commentEventsExcludeAuthorAndKeepCreatorAssociatesAndParticipants
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryRulesTest.java::timePointEventsKeepRelationAsHistoricalCredential
- Assertion scope: 新事件与刷新按同一原子“先查看、再事件细筛”判定，不被通知层复制的角色名单覆盖；请求只认当前唯一审核人，结果候选只有当前负责人 ∪ 有效关联人（不含评论参与者、不排除自审作者），评论候选为当前负责人 ∪ 有效关联人 ∪ 历史评论作者并排除本次作者，时点型事件凭既有关系为历史候选凭据；历史事件保留读态。

#### Scenario: 四类事件分别细筛且不扩大查看权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates（结果）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest（任务评论）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing（日志评论）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（请求）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryRulesTest.java::commentUnavailableDeniesReading
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryRulesTest.java::departedOrBlindRecipientsAreDenied
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::refreshKeepsAuthorExclusionAndResultCandidatesExcludeCommentOnlyUsers
- Assertion scope: 先逐人执行资源查看判断，再按事件类型细筛；评论去重并排除本次作者，结果保留自审本人；仅查看权者不因可见收到全部事件；失权/离职候选不进入集合；评论不可用（停用/删除）时资格不成立；刷新保留作者排除合同，仅评论者不被补投结果。

### Requirement: 同一请求的处理结果对全部收件人共享

#### Scenario: 两名审核人并发提交

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
- Assertion scope: 同一审核人重复并发处理至多成功一次，不重复结案或产生矛盾结果，失败请求不增加通知读取资格。

#### Scenario: 从普通任务入口处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
- Assertion scope: 该轮请求保存真实处理人、时间及结果；通知列表和详情仍须本人有效关系，不因任务处理资格产生读取旁路；处理动作不补建历史关系。

### Requirement: 通知访问统一校验资源权限与本人有效收件关系

#### Scenario: 无关系即不显示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::authenticationMembershipAndNotFoundAreDistinct
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::targetRightsNeverReplaceRecipientRelationship
- Assertion scope: 列表不含该通知；知道通知标识也不能读取详情或标为已读，不以目标权限代替收件关系。

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads
- Assertion scope: 同时间按 id 倒序、分页 total/last 与列表使用同一有效收件谓词（恰好填满整页 last=true）。

### Requirement: 每人已读独立且未读统计不排除已处理

#### Scenario: 甲处理但乙未读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
- Assertion scope: 乙仍有未读计数；甲的处理不会替乙清除红点或写入已读时间；个人删除互相独立。

#### Scenario: 已处理但资格仍有效仍计未读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread
- Assertion scope: 已结案但资格未变的通知继续计入未读与 UNREAD 集合，不因处理状态自动失效或自动标读。

#### Scenario: 详情成功后标已读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients
- Assertion scope: 仅本人首次已读时间写入，重复提交不再次减数。

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingReadSeesCommittedFirstTimeAndCountAfterEarlierSnapshot
- Assertion scope: 两次返回同一个非空首次已读时间，后者未读数反映已提交读态；其他收件人读态独立。

### Requirement: 公共发布与业务变更原子且去重

#### Scenario: 通知写入失败

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::recipientWriteFailureRollsBackTaskResolutionAndResultTogether
- Assertion scope: 整次事务回滚，任务、请求结案、结果事件和关系均不留半成功记录。

#### Scenario: 重放已存在事件

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayBackfillsNewlyEligibleRecipientsWithoutRewritingExistingRows
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayOfAssignedEventKeepsPublicationTimePointContract
  - [x] pandora_server/src/com/pandora/server/tests/InformationalNotificationTest.java::replayKeepsAuthorExclusionAndBackfillsNewlyEligibleCommentRecipients
- Assertion scope: 幂等重放按当前规则为当前新合格者补齐缺失关系（insert-if-absent，deliveredAt=补齐时刻、readAt 空），已有关系与读态、个人删除、处理结果不改写；查看型重放沿用作者排除与查看权过滤；时点型 ASSIGNED 重放只补本次合法新增的关联人候选，不按当前身份重算扩大；不再合格者由请求时资格派生退出（历史行保留）。

### Requirement: 查看型通知沿用原子发布和当前目标权限

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation
- Assertion scope: 在职撤销/日志停用/评论停用均拒绝读取；资格恢复重新计入且读态不变；不返回中性详情。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
- Assertion scope: 只返回本人当前有效、未读的评论，total/last 为该交集，重复时间按 id 倒序。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
- Assertion scope: 当前权限或事件细筛不通过的通知退出 ALL/UNREAD/PENDING 及未读计数；历史行与 readAt 保留；若仅请求已处理但收件资格未变，仍保留当前可见关系与读态。

### Requirement: 通知采用请求式权限与收件关系模型

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（任命前拒绝段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::ordinaryReadNeverWritesNotificationRelations
- Assertion scope: 无关系者知道 id 也不放行；不因请求建立或恢复关系，不返回脱敏详情或历史读态；请求式读取不补建收件关系、不更新资格、不顺延、不创建事件——通知刷新只由业务写命令经统一修正端口触发。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread（失权段）
- Assertion scope: 列表、total、未读、详情和标读一致拒绝；不以事件候选、旧收行、通知快照或缓存恢复详情；查询不改写关系与读态。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
- Assertion scope: 第二阶段排除该请求通知，历史关系不放行；同一人作为有效关联人仍可依结果或评论事件的各自候选规则读取对应通知（关联人身份保留任务入口）。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies
- Assertion scope: 普通任务 getter 无法取得目标，列表与计数均排除该通知，详情和标读拒绝；不调用管理员归档 getter，不新增事件或刷新收件关系，原关系、readAt、个人删除及共享处理结果全部不变。

### Requirement: 人事与任务变化刷新收件关系并保留读态

#### Scenario: 人事变化新增合格收件人

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（任命段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::backfillsOpenRequestForNewlyEligibleRecipient
- Assertion scope: 仅对开放审核/验收请求按当前合格审核人为新合格者增补收件关系（deliveredAt=刷新时刻），已读与处理状态不被重置；结果、评论与历史关联事件不因该人员变化重建收件关系。
  - Coverage note：候选判定为「当前唯一审核人」，由 B 的 `TaskReviewerResolver` 提供；C 只消费只读解析结果，不复制审核树。该跨功能组合不单列为 C 方法。

#### Scenario: 任务变化刷新关联通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::taskLevelRefreshRebuildsOnlyOpenRequestRelations
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::resultAndHistoryEventsAreNeverRebuiltForUsers
- Assertion scope: 任务创建/实际变更/关联/标签/状态变化的写命令在同一写事务末位经统一修正端口（OrganizationFactCorrection，D8）触达任务级刷新，**只对本任务的开放审核/验收请求**按当前合格候选补建关系（deliveredAt=刷新时刻、readAt 空）；既有结果、评论与历史关联事件（含 TASK_ASSIGNED）不因任务变化重建收件关系——后来取得关联权者不收到历史结果/关联通知，TASK_ASSIGNED 只按发布合同投本次新增关联人；重复触发不产生重复关系。

#### Scenario: 旧审核人移出有效集合

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（失权段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights（降级段）
- Assertion scope: 其当前请求事件细筛不通过，不再出现在列表、未读与处理入口；历史关系行、readAt、个人删除及处理结果不改写。

#### Scenario: 通知交集条件逐项生效

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::targetRightsNeverReplaceRecipientRelationship
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::ineligibleRecipientsGetNoRelation
- Assertion scope: 只有查看、事件候选、在职和本人存在且未删除的关系同时满足才可请求读取，不写入派生资格状态。

#### Scenario: 个人删除不被刷新复活

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（删除段）
- Assertion scope: deletedAt 保留，不因重新具备资格而恢复可见；不插入重复关系绕过个人删除；其他收件人不受影响。

#### Scenario: 个人删除关系幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（关系存在删除段 / 关系不存在删除段 / 重复删除段）
- Assertion scope: 关系存在时写入本人 deletedAt；关系不存在时成功无操作——不报错、不建关系、不改通知事件或其他收件人关系；重复删除不改写删除时间；前端下一次请求中自然看不到该通知。

#### Scenario: 幂等重放

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::secondRefreshWritesNothingForExistingRelation
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（幂等段）
- Assertion scope: 每个通知与用户至多一条关系，重复刷新无写变化，deliveredAt/readAt/deletedAt 不改。

#### Scenario: 归档免补投

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies（刷新跳过段）
- Assertion scope: 归档不触发新通知或历史补投，不触发普通负责人顺延；发布时既有关系行原样保留。

#### Scenario: 日志作者和评论者人事变化刷新收件关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation（撤销与恢复段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::resultAndHistoryEventsAreNeverRebuiltForUsers
- Assertion scope: 历史日志评论通知不重建关系；当前读取按日志查看、事件候选、在职与未个人删除筛选，资格撤销与恢复不改写历史关系、读态或个人删除；不对日志执行任务顺延或部门锚点授权。

#### Scenario: 负责人顺延切换现有请求收件资格

- Coverage note: 顺延由 B 的 `TaskResponsibleSuccession` 提供，D8 端口在通知刷新前调用；同一开放请求的收件资格随当前唯一审核人切换。C 侧以任命/失权/恢复三段（roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility）覆盖资格增减语义，不重复实现顺延。

### Requirement: 归档不触发通知且访问沿用现有权限

#### Scenario: 归档后不产生新通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies
- Assertion scope: 不调用该任务的通知刷新，不新建事件、轮次或收件投递，不伪造结案；原通知、收件关系与读态保持不变。

#### Scenario: 归档通知不增加权限例外

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies（普通资源权限段）
- Assertion scope: 读取走普通资源查看，不借用归档 getter 放行；既有关系和读态保留但不返回脱敏详情。

### Requirement: 当前有效收件集合与单项访问一致

#### Scenario: 集合与单项一致

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
- Assertion scope: page/unread/detail/read/markUnread 共用同一派生谓词，集合成员当且仅当详情可读，未读额外按 readAt 统计。

#### Scenario: 旧收件关系不放行

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview
  - [x] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership
- Assertion scope: 详情、标读和处理入口按当前资格拒绝，不凭历史行恢复当前资格，不另提供脱敏详情。

#### Scenario: 个人删除不复活且单项仍拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::departedUserIsSkippedEntirely
- Assertion scope: 列表与详情均不恢复，deletedAt 保持；其他有效收件人与共享处理结果不变。

#### Scenario: 任务和日志同号不混用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 以 targetType + targetId + 本人关系匹配，另一类不因同号或旧缓存放行。

#### Scenario: 结果与日志通知读取不要求审核资格

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead（canProcess=false 可读段）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing
- Assertion scope: 允许列表、详情与标读，未读只按本人 readAt 计算；不因无审核资格拒绝读取，也不因此获得处理开放请求的资格。

## standard--backend-data-model-common

### Requirement: 通知收件关系保留历史且资格按当前事实派生

#### Scenario: 资格失效保留历史

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility（读态保留断言）
  - [x] pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::notificationEligibilityDerivationAddsNoColumnOrMigration
- Assertion scope: 历史关系、readAt 与个人 deletedAt 不变，当前请求按资源权限或事件细筛排除该关系，不另写资格字段；无 V5x 加列迁移。

#### Scenario: 资格恢复不复活个人删除

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived
  - [x] pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::departedUserIsSkippedEntirely
- Assertion scope: 个人 deletedAt 保留，该关系不重新进入当前可见集合；不得清空删除时间或另插重复关系绕过个人删除；不在职者不建立关系。
