# Test Plan — add-notify-delivery-correction

本文件只记录 delta 场景到测试的映射，不记录运行结果；实现以 tasks.md 为准。

## backend--notification

### Requirement: 收件关系修正由统一入口在修正编排末位刷新

#### Scenario: 离职级联刷新

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::departureMarksDeliveriesInactiveWhileHistoryStaysReadable`
- Assertion scope: 离职级联后本人 `notification_user.delivery_active` 全部置无效；读态、删除标记与投递时间不变；默认列表仍含历史通知。任务状态与审核轮次不变也在该用例断言。

#### Scenario: 重复刷新幂等

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshIsIdempotentAndPreservesHistory`
- Assertion scope: 连续两次刷新第二次无写变化（仓储翻转次数不再增加）；读态/删除态/共享处理状态字段保持。

#### Scenario: 修正不改业务状态

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::departureMarksDeliveriesInactiveWhileHistoryStaysReadable`
- Assertion scope: 刷新后任务状态、`active_request_notification_id` 与请求开放性不变。与离职场景共用用例，不单独造用例。

### Requirement: 收件人判定为资源权限与事件候选的交集

#### Scenario: 有权但非候选不投递

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::viewingRightAloneDoesNotCreateCommentDelivery`
- Assertion scope: 有目标查看权的非候选用户（非创建者/关联人/历史评论者）不进入任务评论通知收件人。

#### Scenario: 候选但无权不投递

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/InformationalNotificationTest.java::journalCommentUsesJournalPermissionsAndNeverTaskAssociations`
- Assertion scope: 既有用例——日志评论按日志权限过滤，任务关联不替代日志查看权。

#### Scenario: 资格变化即时生效

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights`
- Assertion scope: 既有用例——请求收件人按当前 `canReview`+`canView` 现算，候选枚举不预设角色白名单。

### Requirement: 事实变化后按当前事实刷新任务与日志收件

#### Scenario: 关联失效后收件无效

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshExcludesLostCandidates`
- Assertion scope: 结果事件收件人失去有效关联后（即使仍有查看权）刷新置无效；行保留。

#### Scenario: 权限恢复翻回有效

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshRestoresActiveWhenRightsReturn`
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::restoredRightsReactivateDeliveriesWithoutBackfill`
- Assertion scope: 契约层——重新满足候选∩权限翻回有效且读态不变；集成层——翻回有效且不新建关系行、不产生新事件（不补发）。

#### Scenario: 日志停用后日志通知无效

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshMarksJournalTargetUnavailableInactive`
- Assertion scope: 日志目标不可用（停用）时收件置无效；日志评论类事件的候选重判使用日志创建者与历史评论者。

#### Scenario: 刷新不补发

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::restoredRightsReactivateDeliveriesWithoutBackfill`
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::replayDoesNotRecomputeOrBackfillRecipients`（既有）
- Assertion scope: 刷新只翻转既有行；新获权者不获得旧事件收件关系；发布重放不重算收件人。

### Requirement: 无效收件保留可读但排除待处理

#### Scenario: 无效收件仍在列表与未读数

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::pendingFilterExcludesInactiveDeliveriesAndUnreadCountsKeepThem`
- Assertion scope: 无效未读收件仍在默认列表与本人未读总数中。

#### Scenario: 待处理排除无效收件

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationDeliveryMysqlTest.java::pendingFilterExcludesInactiveDeliveriesAndUnreadCountsKeepThem`
- Assertion scope: 待处理筛选不含无效收件；详情处理入口对无效收件关闭（`canProcess=false`）。

#### Scenario: 无关系仍不可读

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::targetRightsNeverReplaceRecipientRelationship`（既有）
- Assertion scope: 无本人收件关系时详情拒绝，目标权限不替代收件关系。

## standard--backend-data-model-common

### Requirement: 通知收件关系保留历史并维护收件有效标记

#### Scenario: V51 既有行默认有效

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::upgradesExistingTasksAndNotificationsWithoutBackfillAndEnforcesUniqueKeys`
- Assertion scope: 迁移延伸到 V51：既有行 `delivery_active=1`，读态/删除态/投递时间与迁移前一致。

#### Scenario: 刷新不删除不重写历史

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationCorrectionServiceTest.java::refreshIsIdempotentAndPreservesHistory`
- Assertion scope: 翻转只改 `delivery_active`；不出现删除方法调用，读态/删除态/投递时间保持。

#### Scenario: 迁移不可重写

- Test/check:
  - [ ] `pandora-actions/pandora_server/src/com/pandora/server/tests/NotificationMigrationMysqlTest.java::upgradesExistingTasksAndNotificationsWithoutBackfillAndEnforcesUniqueKeys`
- Assertion scope: 迁移到 V51 后重复执行（重复 migrate 到同一目标）不改变既有行数据。

## Coverage notes

- 请求类刷新的 `canReview` 重判由契约测试 `NotificationCorrectionServiceTest` 的请求类用例覆盖（未单列场景，映射到「关联失效后收件无效」同族断言）。
- `TASK_ASSIGNED`/历史 `TASK_CONTENT_UPDATED` 的历史候选保留为契约测试断言，无独立主规格场景；见 design.md D4。
- 组织停用（团队/部门）触发路径由既有 `UserDepartureCascadeSqliteTest`/`TeamServiceTest`/`DepartmentServiceTest` 回归保障其编排不被破坏；通知刷新的用户收集逻辑经契约测试覆盖，不单独造 MySQL 场景。
