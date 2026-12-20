# backend--tag-target Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 标记关系以类型区分目标并保持唯一

#### Scenario: 重复添加

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::concurrentSelectionsHaveOneStableServerOrder
- Assertion scope: 同一用户重复添加同一标签不新增关系；并发添加两个不同标签后恰好两条不同 `selection_order`，关系表唯一约束在迁移中建立。

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::taskTagMaintenanceUsesCurrentResponsibleAndFreezesCompleted
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: 计划断言：不改变关系；权限不足返回 `FORBIDDEN`，业务状态或窗口不允许返回 `STATE_CONFLICT`

#### Scenario: 待关闭任务不可修改标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，标签关系、任务内容、关联人与状态均不变

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::journalEditWindowHasInclusiveStartAndExclusiveEnd
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::backfilledHistoryStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview
- Assertion scope: 计划断言：可添加或移除标签；仅有查看权限时只能阅读标签；越过窗口后与正文一起变为只读

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::todayJournalReadOnlyCanReadExistingTags
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::expiredJournalTagWriteConflictsAndKeepsReadableTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: 计划断言：标签资格返回 false，写接口返回 `FORBIDDEN`，但用户仍可读取已有标签

#### Scenario: 刚补写的日志在窗口内仍可加标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::backfilledHistoryStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::backfilledJournalStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
- Assertion scope: 计划断言：资格接口按创建时刻返回 true，写接口允许写入；越过窗口后两者一起失效，关系保持不变

#### Scenario: 跨业务日仍在创建窗口内可写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenEditable
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::updateAcrossMidnightWithinWindowSucceeds
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
- Assertion scope: 计划断言：标签写入按创建时刻复核仍被允许，标记关系正常写入；超过 24 小时后按窗口拒绝，已有标签与正文不变

#### Scenario: 创建任务时随请求建立首次关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission
- Assertion scope: 计划断言：任务与有序标记关系在同一事务内建立，不需要任务先取得 id 再调用普通标记接口；所选标签不扩大创建权限

#### Scenario: 任务标签实际变化触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 计划断言：标签关系写入成功，任务即时通过并产生审核通过结果；操作者不是当前审核人时按编辑重判进入待审核，原文、关联人与 AI 报告不变
- Coverage note: editingTagsReopensReview 直接断言状态、标签及 name/detail/start/end；tagEditOnNoReviewCreatorStaysInProgress 断言状态与标签。未观察关联人、AI 报告保持不变，现有 locator 不声称覆盖该 THEN。

#### Scenario: 任务标签原样重放不触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变

#### Scenario: 日志标签不触发任务状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview
- Assertion scope: 计划断言：只改变日志—标签关系，不改变任何任务状态，也不触发任务审核

#### Scenario: 标签重判按锁内当前状态判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::todayJournalReadOnlyCanReadExistingTags
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::expiredJournalTagWriteConflictsAndKeepsReadableTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: 计划断言：按锁内当前状态判定：任务已不可编辑则返回 `STATE_CONFLICT`；任务仍为进行中则按当前任务负责人和实际操作者是否为当前审核人重判；不再按创建者职位或历史身份判定

#### Scenario: 标签重判条件更新失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackTagsAndAudit
- Assertion scope: 计划断言：整次标签写入返回 `STATE_CONFLICT`，标签关系与同事务成功审计回滚，不留下半写；失败审计仍按 `backend--admin-audit-log` 的独立事务合同追加

### Requirement: 第一个所选标签决定任务颜色

#### Scenario: 移除与重新添加

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比
- Assertion scope: 服务端移除/重加后标签顺序正确（B、A）；前端任务主体底色取第一个标签，任务状态不再决定颜色。
- Coverage note: 服务端颜色断言由 `TaskHistoryMysqlTest#tagHistoryPreservesSelectionOrderAcrossReaddAndRestore` 的恢复后首标签 HEX 覆盖，前端组件用例覆盖底色；移除/重加后当次首标签颜色、刷新及第二设备读取未单独构造。

#### Scenario: 持久化手动标签顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::reorderPersistsAndValidates
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::manualOrderPersistsForTasksAndJournalsWithoutChangingTheirBusinessState
- Assertion scope: 验证任务和日志的顺序及读回、任务详情首标签及其颜色值、任务状态和审核通知轮次、日志正文不变；覆盖无权、重复 ID、标签移除后使用过期全集的拒绝。
- Coverage note: 尚未单独对重排与增删的竞态做并行 MySQL 注入，也未在此测试读取日志的所有业务字段。

### Requirement: 标记接口返回完整有序结果

#### Scenario: 重复移除不重排

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges
- Assertion scope: 连续移除同一标签两次后剩余顺序不变；重新添加回到末尾，原文正文不变。

### Requirement: 客户端读取真实标记编辑资格

#### Scenario: 只读目标不出现标记编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::editableRejectsActorWithoutTargetViewPermission
- Assertion scope: 窗口外日志与已关闭任务的资格接口返回不可编辑，直接写入返回 409；界面据此不显示标记编辑入口；无查看权时 `editable` 直接返回 FORBIDDEN/403 且不读取标签关系。
- Coverage note: 服务层已直接断言无查看权 403；未单独断言 HTTP 响应体/状态映射。
