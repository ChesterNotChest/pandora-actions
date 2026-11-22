# Test Plan — add-notify-delivery-correction

规格依据：`openspec/changes/align-task-department-organization-permissions/specs/`（PR #87 delta，未归档前以其文件为准）。本文件只记录 delta 场景到测试的映射，不记录运行结果；实现进度以 tasks.md 为准，勾选表示定位与断言已核实与规格一致。

## backend--notification

### Requirement: 通知访问统一校验资源权限与本人有效收件关系（MODIFIED）

#### Scenario: 无关系即不显示

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::authenticationMembershipAndNotFoundAreDistinct`
  - [x] `pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::targetRightsNeverReplaceRecipientRelationship`
- Assertion scope: 能查看目标但无本人关系者，列表不含、详情/标读 403，不以目标权限代替收件关系。

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::equalTimePagingUsesIdTieBreakerAndGetNeverReads`
- Assertion scope: 同时间按 id 倒序、分页 last 以同源 total 计算（恰好填满整页 last=true）。

### Requirement: 每人已读独立且未读统计不排除已处理（MODIFIED）

#### Scenario: 甲处理但乙未读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::personalUnreadAndDeletionPersistWithoutChangingOtherRecipients`
- Assertion scope: 已读独立、标读幂等、个人删除后不可恢复且他人不受影响。

#### Scenario: 已处理但资格仍有效仍计未读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread`
- Assertion scope: 请求已结案但资格未变的收件人未读计数保留、读态独立。

#### Scenario: 已建立未读快照的并发标读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingReadSeesCommittedFirstTimeAndCountAfterEarlierSnapshot`
- Assertion scope: 首次已读时间唯一，输者观察到已提交读态。

### Requirement: 通知组合筛选在分页前执行（MODIFIED）

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`
- Assertion scope: filter/category 交集、total/last 同源、PENDING 仅当前可处理请求。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`（降级段）
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview`
- Assertion scope: 事件细筛不通过者退出 ALL/UNREAD/PENDING 与未读计数；历史行、read_at、个人删除不改写。

### Requirement: 历史通知收件关系按当前权限刷新（MODIFIED）

#### Scenario: 调离团队后历史通知仍存在

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership`
- Assertion scope: 调队后详情/标读按资格谓词拒绝（不返回脱敏详情），关系行与读态保留；新负责人无关系同样拒绝且不补投。

#### Scenario: 目标已删除或不存在

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread`（任务停用段）
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation`（日志停用段）
- Assertion scope: 目标停用后详情/标读拒绝，关系行与读态保留。

### Requirement: 接收规则复用权威权限与关系事实（MODIFIED）

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::backfillsOpenRequestForNewlyEligibleRecipient`
- Assertion scope: 审核资格变化后按同一 canReview∧canView 原子方法补齐/剔除，不复制第二套权限规则。

### Requirement: 同一请求的处理结果对全部收件人共享（MODIFIED）

#### Scenario: 从普通任务入口处理

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest`
- Assertion scope: 处理人/时间/结果据实留存，结果读取不要求审核资格（canProcess=false），读取仍须资格谓词。

### Requirement: 通知事件与个人收件关系独立保存（MODIFIED）

#### Scenario: 处理人信息留存

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion`（processedBy 断言）
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata`
- Assertion scope: 共享处理结果留存真实处理人，读取按当前资格校验。

### Requirement: 公共发布与业务变更原子且去重（MODIFIED）

#### Scenario: 通知写入失败

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::recipientWriteFailureRollsBackTaskResolutionAndResultTogether`
- Assertion scope: 发布失败整体回滚，无半成功记录。

### Requirement: 请求按处理权限投递而结果按任务相关性投递（MODIFIED）

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing`
  - [x] `pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates`
- Assertion scope: 结果按负责人（当前以创建者代理）+有效关联人去重投递，请求不生成、结果不排除作者。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest`
- Assertion scope: 旧轮次保持已结案且不再可处理；角色变化后旧审核人不再是请求候选，详情按资格谓词拒绝、共享处理结果留存。

### Requirement: 查看型通知沿用原子发布和当前目标权限（MODIFIED）

#### Scenario: 日志或评论不可用与失权

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationJournalMaskingMysqlTest.java::journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation`
- Assertion scope: 在职撤销/日志停用/评论停用均拒绝读取；资格恢复重新计入且读态不变；不返回中性详情。

#### Scenario: 重放不重新计算收件人（发布动作不承担补齐）

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients`
- Assertion scope: 发布重放不改收件人；补齐只由修正入口承担。

### Requirement: 通知采用请求式权限与收件关系模型（ADDED）

#### Scenario: 没有有效收件关系不能请求读取

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`（任命前拒绝段）
- Assertion scope: 无关系者知道 id 也不放行；修正入口补齐后方可读取。

#### Scenario: 资源失权时历史关系不提供回退

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread`（失权段）
- Assertion scope: 失权者历史行保留但列表/未读/详情/标读一致拒绝，无脱敏详情。

#### Scenario: 查看通过后仍须事件细筛

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::losingProcessingRightKeepsVisibleTargetButDisablesReview`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::filtersIntersectBeforePagingAndPendingUsesCurrentRights`（降级段）
- Assertion scope: 不再是请求候选者即使仍可查看任务（关联人身份保留任务入口）也不可读请求通知。

#### Scenario: 归档后历史有效未读关系仍不进入查询集合

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies`
- Assertion scope: 归档任务走普通资源权限，详情/标读拒绝、关系行与读态不变，不调用归档 getter。

### Requirement: 人事与任务变化刷新收件关系并保留读态（ADDED）

#### Scenario: 人事变化新增合格收件人

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`
- Assertion scope: 任命后经修正入口补齐开放请求关系（deliveredAt=刷新时刻、readAt 空）；失权后剔除、恢复后重新计入且读态不变。

#### Scenario: 任务变化刷新关联通知

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::relatedTargetHistoryIsBackfilledForNewAssociate`
- Assertion scope: 新关联人经刷新补齐相关目标历史事件。

#### Scenario: 个人删除不被刷新复活

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion`（删除段）
- Assertion scope: 刷新跳过已个人删除关系，不重建、不恢复可见。

#### Scenario: 幂等重放

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::secondRefreshWritesNothingForExistingRelation`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`（幂等段）
- Assertion scope: 重复刷新无写变化，deliveredAt/readAt/deletedAt 不改。

#### Scenario: 归档免补投

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies`（刷新跳过段）
- Assertion scope: 归档目标刷新不补投、不改写既有关系。

#### Scenario: 负责人顺延切换现有请求收件资格

- Coverage note: 顺延为组织权限修正（分工 B）写命令；本变更的刷新入口与派生谓词为其末位承接点。B 落地前以 `NotificationDeliveryMysqlTest::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility` 的任命/失权/恢复三段覆盖等价的资格增减语义，不提前实现顺延。

### Requirement: 归档不触发通知且访问沿用现有权限（ADDED）

#### Scenario: 归档通知不增加权限例外

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies`
- Assertion scope: 既有关系与读态保留但不提供详情回退，管理员身份不自动可读。

### Requirement: 当前有效收件集合与单项访问一致（ADDED）

#### Scenario: 集合与单项一致

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility`
- Assertion scope: page/unread/detail/read/markUnread 共用同一派生谓词，集合成员当且仅当详情可读。

#### Scenario: 结果与日志通知读取不要求审核资格

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion`（canProcess=false 可读）
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::journalCommentPersistsOriginalTargetAndNeverNeedsProcessing`
- Assertion scope: 结果/日志评论通知按查看∩候选∩关系读取，不因无审核资格拒绝。

## standard--backend-data-model-common（PR #87 delta）

### Requirement: 通知收件关系保留历史且资格按当前事实派生

#### Scenario: 不新增资格列与迁移

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::notificationEligibilityDerivationAddsNoColumnOrMigration`
- Assertion scope: 无 V5x 加列迁移、无 delivery_active/资格列。

#### Scenario: 已删除关系不复活 / 失效不改写个人状态

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::personallyDeletedRelationIsNotRevived`
  - [x] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::departedUserIsSkippedEntirely`
- Assertion scope: 刷新不改 deleted_at/read_at；不在职者不建立关系。

## Coverage notes

- 触发链路（reconcile 末位、组织停用、离职级联）由 `NotificationDeliveryMysqlTest::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility` 经真实刷新入口验证；构造不被破坏由既有 `RelationLifecycleSqliteTest`、`UserDepartureCascadeSqliteTest` 回归保障。
- 「负责人顺延切换现有请求收件资格」「日志作者和评论者人事变化刷新收件关系」中依赖分工 B（负责人顺延、responsible_user_id）的部分不做提前实现；派生谓词的创建者查询在 B 落地后切换为负责人查询，语义自动对齐（QUESTIONS Q6）。
- dev 基线 `cheerful_route_inventory_test.dart` 前端失败与无关（QUESTIONS Q7）。
