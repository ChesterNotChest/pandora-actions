# Test Plan — add-notify-delivery-correction

本文件只记录 delta 场景到测试的映射，不记录运行结果；实现以 tasks.md 为准。

## backend--notification

### Requirement: 通知列表与详情只按本人收件关系授权（MODIFIED）

#### Scenario: 无关系或资格不符即不可读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::lostRightsHideHistoryEverywhere`
- Assertion scope: 收件人失权（团队停用/职位变化）后：默认列表与 UNREAD/PENDING 不含该通知、total 同步减少、未读数下降、详情抛 forbidden、标读被拒。

#### Scenario: 稳定分页和默认顺序

- Test/check:
  - [ ] 既有 `NotificationMysqlTest` / `NotificationApiMysqlTest` 分页与倒序回归（未修改断言，全量 CI 覆盖）
- Assertion scope: total/last 与资格谓词同源、同时间 id 倒序。

#### Scenario: 读取与处理授权分离

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::readEligibilityDoesNotGrantProcessing`
- Assertion scope: 资格成立但请求已结案时详情可读而 canProcess=false；开放请求 canProcess 独立由 canReview 决定。

### Requirement: 每人已读独立且未读统计不排除已处理（MODIFIED）

#### Scenario: 甲处理但乙未读 / 详情成功后标已读

- Test/check:
  - [ ] 既有 `TaskNotificationServiceTest`、`NotificationMysqlTest` 回归（断言不变）
- Assertion scope: 已读独立、标读幂等、GET 不改读态。

#### Scenario: 资格不符不计入未读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::lostRightsHideHistoryEverywhere`
- Assertion scope: 失权未读通知退出未读统计；资格恢复后重新计入且读态不变。

### Requirement: 通知组合筛选在分页前执行（MODIFIED）

#### Scenario: 未读与评论跨页组合

- Test/check:
  - [ ] 既有 `NotificationMysqlTest` 组合筛选回归
- Assertion scope: 交集、total/last 同源。

#### Scenario: 当前处理权被撤销

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::lostRightsHideHistoryEverywhere`
- Assertion scope: ALL/UNREAD/PENDING 三种 filter 均剔除失权历史，无脱敏内容返回。

### Requirement: 接收规则复用权威权限与关系事实（MODIFIED）

#### Scenario: 权限规则变化与候选完整性

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshBackfillsOpenRequestsForNewReviewer`
- Assertion scope: 权威资格变化后刷新按同一原子方法补齐关系。

## ADDED Requirements 映射

### Requirement: 修正编排末位统一刷新收件关系

#### Scenario: 获得审核资格后补齐开放请求关系

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshBackfillsOpenRequestsForNewReviewer`
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::positionChangeBackfillsAndUnifiesReading`
- Assertion scope: 职位任命后刷新补建开放请求关系（deliveredAt=刷新时刻、readAt 空）；集成层经 reconcile 链路验证。

#### Scenario: 重复刷新幂等

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshIsIdempotent`
- Assertion scope: 第二次刷新无写变化。

#### Scenario: 已删除关系不复活

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshNeverRevivesPersonalDeletion`
- Assertion scope: 已删除关系跳过重建，行数据不变。

#### Scenario: 归档目标跳过刷新

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::archivedTargetsAreSkipped`
- Assertion scope: 停用任务的事件不补齐关系、不改写既有关系。

### Requirement: 当前收件资格按权限与事件规则派生

#### Scenario: 有权但非候选不可读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::viewRightWithoutCandidateMembershipIsNotEligible`
- Assertion scope: 有查看权的非候选用户对评论事件资格不成立。

#### Scenario: 候选但无权不可读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::journalCommentRequiresJournalViewRight`
- Assertion scope: 失去日志查看权的历史评论作者资格不成立。

#### Scenario: 历史候选凭关系成立

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::assignedEventKeepsHistoricalCandidateByRelation`
- Assertion scope: TASK_ASSIGNED 关联移除但仍可查看时资格保持成立。

#### Scenario: 归档任务用普通资源权限

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::archivedTaskNotificationsUsePlainViewRight`
- Assertion scope: 独立用例——归档任务事件对管理员（能看归档的角色）资格仍仅由普通 canView 决定为不成立，无归档专用放行。

### Requirement: 查看型通知原子发布与统一资格读取

#### Scenario: 日志或评论不可用

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::journalCommentRequiresJournalViewRight`（journal 停用 → canView false）
  - [ ] 存量 `NotificationJournalMaskingMysqlTest` 改写后承接「日志被删除/评论不可用（UNAVAILABLE）」变体：详情拒绝且关系行与读态保留
- Assertion scope: 目标或评论不可用时资格不成立，不返回脱敏内容。

#### Scenario: 重放不重新计算收件人

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients`（既有）
- Assertion scope: 发布重放不改收件人；发布动作不承担补齐职责。

## standard--backend-data-model-common

### Requirement: 通知收件关系保留个人历史并按派生资格读取

#### Scenario: 不新增资格列与迁移

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java`（既有，延伸断言无 V51、表结构不变）
- Assertion scope: 迁移目录止于 V48，notification_user 无新增列。

#### Scenario: 补齐缺失关系

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::positionChangeBackfillsAndUnifiesReading`
- Assertion scope: 新行 deliveredAt=刷新时刻、readAt null、deletedAt null。

#### Scenario: 已删除关系不复活 / 资格失效不改写个人状态

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshNeverRevivesPersonalDeletion`
- Assertion scope: 刷新不改 deleted_at/read_at；失效后行保留原值。

## Coverage notes

- 触发链路（reconcile 末位、组织停用、离职级联）由 `NotificationDeliveryMysqlTest::positionChangeBackfillsAndUnifiesReading` 及既有 `RelationLifecycleSqliteTest`/`UserDepartureCascadeSqliteTest` 回归保障构造不被破坏。
- 脱敏清除后，存量脱敏断言用例（失权仍可读类）按新语义改写为资格拒绝断言，映射到「无关系或资格不符即不可读」与「当前处理权被撤销」。
