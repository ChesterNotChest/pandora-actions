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
- Assertion scope: 补充断言：审核和关闭的通过/驳回事件类型及每轮请求引用分别正确；人工创建在审核前通过数为零，通过后为一。

#### Scenario: 结果无需再次处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
- Assertion scope: 即时通过使用 NOT_REQUIRED，按创建者/当前有效关联人去重及权限过滤且不能再次处理；自动结果有明确原因而无人工处理人，人工及既有无请求结果保留真实处理人和时间。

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
  - [X] pandora_server/src/com/pandora/server/tests/NoEligibleProcessorNotificationMysqlTest.java::creationWithoutEligibleProcessorWaitsWithoutRecipientsOrAutoApproval
- Assertion scope: 真实 TaskService 在候选用户事实的 idsWithRoles 为空时创建任务：任务仍为 PENDING_REVIEW，存在 OPEN 请求事件，notification_user 为 0，且没有 TASK_REVIEW_APPROVED；不自动通过、不为无权人员制造收件关系。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::historicalRelationPersistsButAllTargetAndPeopleFieldsAreMasked
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::refresh after permission loss removes cached content and target button
- Assertion scope: 后端失权详情隐藏标题/正文/目标标识/目标类型/目标名称/处理人/时间/结果/请求指针并保持关系与未读；前端刷新撤权后清除旧正文、显示中性占位并禁用目标按钮。
- Coverage note: 真实组织调离产生的收件/撤权组合仍需组织集成补核；本行只核对后端脱敏与前端缓存清理。

#### Scenario: 新任负责人不补发历史

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::lateEligibleReviewerProcessesWithoutBackfilledRequestRecipient
- Assertion scope: 重复发布返回旧事件，不重新计算或补建收件关系；请求发出后才取得管理员资格的人可走普通任务入口处理，但旧请求不补建其收件关系。
- Coverage note: 未模拟“后来被任命为组织负责人”的真实任命路径；新任负责人旧事件关系仍无直接断言。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedMaskedAndMissingTargetsRemainUnreadUntilPersonalRead
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::目标已删除时列表和详情使用不可用占位且禁用跳转
- Assertion scope: 任务逻辑删除后返回 `UNAVAILABLE`、历史本人关系与未读保留；前端不可用详情清除旧目标名、禁用快捷按钮并保持中性说明。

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
- Coverage note: 只覆盖标读接口的幂等/并发，不含“详情读取成功后客户端显式标读”的串联，也没有标读写入失败时保留未读的故障用例；GET 不标读由等时分页用例覆盖。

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
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::lateEligibleReviewerProcessesWithoutBackfilledRequestRecipient
- Assertion scope: 处理人从普通任务入口结案后，共享请求变为 APPROVED，其他收件人仍可看到同一结果；请求发出后才取得资格的处理人完成审核，但不因此补建旧请求收件关系，结果事件记录其真实处理人。
- Coverage note: `readingOneRecipient...` 的处理人本来就是收件人；“后来才有权限”的无旧关系路径由第二个真库用例覆盖。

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
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::closedTaskCommentCreatesReadOnlyNotificationWithoutMutatingTask
- Assertion scope: 日志与已关闭任务上的评论都持久保存原目标和 commentId，canProcess=false、无虚假处理人；已关闭任务评论后任务仍为 CLOSED、名称不变且不新增内容更新通知。
- Coverage note: 未直接断言 AI 报告与评论写入同事务或报告内容不变。

### Requirement: 新增关联与关键内容变更按实际差异通知

#### Scenario: 幂等替换与重新关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
- Assertion scope: 重复关联集合不新增关联事件；移除后重新加入仅向本次新增者投递（收件关系只含该成员），不补发旧事件，原审核请求不变。

#### Scenario: 同一编辑发生重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::contentEditRequestsReviewWithoutPrematureApproval
- Assertion scope: 实际内容变更重审时只新增请求，不新发内容更新或通过；通过后只新增一条该轮通过结果。

### Requirement: 查看型通知沿用原子发布和当前目标脱敏

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityMasksHistoryButKeepsPersonalRelation
- Assertion scope: 真实 MySQL 中日志评论收件人失权后历史收件关系与未读数保留，标题、正文、目标标识/类型/名称、commentId 和处理人字段全部脱敏；日志删除或评论失效返回“相关内容已不可用”并清除 commentId；本人标读仍独立生效且不改写其他收件人读态。

### Requirement: 通知组合筛选在分页前执行

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
- Assertion scope: 核对读态/类型交集在分页前执行、撤销处理权不出现在待处理、全部列表仍保留、未读数不因撤权减少、新任用户没有旧通知。
- Coverage note: 未读+评论交集实际只有一条，未验证该交集跨多页；分页 last/total 由待处理两页及等时分页用例覆盖。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights
- Assertion scope: 核对读态/类型交集在分页前执行、撤销处理权不出现在待处理、全部列表仍保留、未读数不因撤权减少、新任用户没有旧通知。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::markUnreadAndDeleteApplyOnlyToCurrentRecipient
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::deleteRejectsMissingNotificationAndNonRecipientWithoutHide
- Assertion scope: 个人设未读/幂等删除、统计及分页排除、401/403/404、他人独立、迟到标读不恢复已删除关系。单元用例补充：本人重复设为未读与重复删除均幂等调用收件仓储；事件不存在返回 404，非收件人删除返回 403 且不调用 hide。单元层不证明跨收件人数据库状态。
- Coverage note: 删除后跨进程重登及原事件重放的联合端到端检查未单列；行保留与原事件去重分别验证。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationInboxContractTest.java::completeImmediatelyPublishesClosedResultWithoutRequest
- Assertion scope: 管理员和创始人创建后本人验收直接 CLOSED，详情完成时间非空且自审 FORBIDDEN；通知服务单测验证 TASK_CLOSED 正文。单元用例另直接调用 `completeImmediately`：发布 TASK_CLOSED 自动通过结果、无请求号；存在 active request 时先标 SUPERSEDED 并清空任务的活动请求；任务不存在返回 NOT_FOUND。
- Coverage note: 尚无任务验收调用链与通知数据库联合断言：自动关闭结果次数、无关闭申请、旧请求失效、收件权限过滤及通知失败整体回滚均未确认；正文单测和通知服务单测不能证明这些端到端行为。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::exemptActorApprovesPendingTaskWithoutAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewNotificationMergeTest.java::alreadyPendingDoesNotReplaceExistingNotificationRound
- Assertion scope: 重审协作者单测构造待审核任务，免审操作者条件更新为进行中并且通知端口只调用 approveImmediately；普通待审核编辑不调用通知。
- Coverage note: 使用 mock 政策与通知端口，未验证真实最高层身份/写入事务、旧开放请求失效及普通编辑完整业务组合。
