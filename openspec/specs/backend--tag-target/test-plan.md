# backend--tag-target 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的标签—目标关系场景；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 标记关系以类型区分目标并保持唯一 | 重复添加 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::concurrentSelectionsHaveOneStableServerOrder | 同一用户重复添加同一标签不新增关系；并发添加两个不同标签后恰好两条不同 `selection_order`，关系表唯一约束也在迁移中建立。 |
| 第一个所选标签决定任务颜色 | 移除与重新添加 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 服务端顺序 B、A 在移除/重加后正确；首标签颜色在任务详情/首页/日历的映射由前端 `tag_color_test.dart`、`home_density_test.dart`、`calendar` 回归覆盖，未在 MySQL 测试中直接断言颜色值。 |
| 标记接口返回完整有序结果 | 重复移除不重排 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 连续移除 A 两次返回 B；重新添加 A 后为 B、A；原文不变。 |
| 客户端读取真实标记编辑资格 | 只读目标不出现标记编辑 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 窗口外日志和已关闭任务的资格接口为 false，直接写仍返回 409；未覆盖“无查看权限时接口返回 403/404”的 HTTP 细节。 |

## 新增场景索引

- `AnnotationMysqlTest::viewPermissionNeverGrantsTagWritesOrBreaksEditableReads`：查看不赋予标签写权限；只读资格查询不破坏事务。
- `AnnotationMysqlTest::recentJournalTagsFollowTheSameEditWindowAsContent`：今天、昨天、前天允许；窗口外、未来日志拒绝。
- `AnnotationMysqlTest::subordinateJournalTagsAreBatchedAndFailuresRemainVisible`：仅对当前授权页批量查一次，空标签保留空数组，空页不查询，真实批量失败继续报错。
- `journal_api_test.dart` 下级日志用例：有/无标签同页只请求一次列表，不请求逐条标签接口。

## Current Mapping

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesTodayOnly
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::closedTaskTagRejectionKeepsRelations
- Assertion scope: `historicalAndClosed...` 断言历史日志与已关闭任务的 `editable=false` 且写入返回 409；`journalTagWrite...` 断言仅有查看资格时写接口 403；`journalTagEligibilityUsesTodayOnly` 断言历史日期失败后日志标签关系数量不变。已关闭任务失败后标签关系不变尚无显式断言。
- Coverage note: 403 由查看资格用例覆盖，409 由历史/已关闭用例覆盖；已关闭任务的关系保持不变标为 `[ ]`，不把 `editable=false` 外推为关系未变。

#### Scenario: 待关闭任务不可修改标签

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: 对待关闭任务添加或移除标签返回 `STATE_CONFLICT`，标签关系、任务内容、关联人与状态不变。
- Coverage note: 该测试尚未创建，标为 `[ ]`；现有 `TaskCloseReviewTest::pendingClosureRejects...` 覆盖编辑/关联人/删除，不覆盖标签。

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesTodayOnly
- Assertion scope: 只有当前业务日日志可增删标签，D-1/D-2 只读；仅有查看资格时写接口 403，但仍可读取已有标签。

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead
- Assertion scope: `viewOnlyUser...` 断言今天日志仅有查看资格时 `tag-editable=false`、写接口 403，且读回空集合；`journalTagWriteRequiresTodayAndViewOnlyCanRead` 先建立并标记一个标签，再断言仅有查看资格的用户能读到该标签且写入返回 403。
- Coverage note: 查看资格、403 与非空已有标签只读由两条用例联合覆盖，不再另列计划测试。

#### Scenario: 刚补写的历史日志不可再加标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagAddRejected
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledD2TagEditRejected
- Assertion scope: `backfilledJournalTagEditsRejected` 调用 helper 断言补写后的 D-1 日志资格为 false、移除标签返回 409，原文与已有标签关系不变；添加标签与 D-2 分支没有独立断言。
- Coverage note: `backfilledJournalNormalTagEditsRejected` 与 `backfilledJournalTagEditsRejected` 共用同一 helper，不能计作互补覆盖；添加标签与 D-2 标为 `[ ]`。

#### Scenario: 跨业务日后标签资格立即失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilityRollsBackAcrossMidnight
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilityRollsBackKeepsExistingTag
- Assertion scope: 操作跨到下一业务日后事务内复核拒绝写入，新标签未落库（标签集合为空）且正文不变；该日志初始没有标签，未证明已有非空标签关系被保留。
- Coverage note: 拒绝写入、新标签未落库与正文不变已覆盖；非空已有标签保留标为 `[ ]`。

#### Scenario: 创建任务时随请求建立首次关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask
  - [ ] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::relationWriteFailureRollsBackTask
- Assertion scope: 成功路径断言初始标签有序、去重且任务与关系同时存在；权限用例断言 `FORBIDDEN` 且不写任务/关系；`TaskInitialTagMysqlTest::invalidOrDisabled...` 只证明未知/停用标签在任务保存前被校验拒绝且无新增；`TaskInitialTagSqliteTest::relationWriteFailure...` 注入标签关系保存异常，证明任务与标签关系回滚；MySQL 下写入后失败的回滚尚无断言。
- Coverage note: SQLite 注入失败证明任务与标签关系回滚；MySQL 用例是写入前校验拒绝，不是事务回滚证据；MySQL 写入后失败标为 `[ ]`。内存关系失败用例只断言关系为空，不单独证明任务回滚。“不需要任务先取得 id”由服务层直接创建关系覆盖，未做页面级断言。

#### Scenario: 任务标签实际变化触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditingPersistsAndReplaysRelations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditDoesNotRewriteTaskContentRelationsOrReport
- Assertion scope: `editingTagsReopensReview` 断言标签新增和移除后的任务状态；未断言返回或持久化的任务标签集合，也未断言免审创建者、原文/关联/AI 报告不变。计划用例将补关系持久化/重放、免审分支与字段保留。
- Coverage note: 任务状态去向已覆盖；“标签关系写入成功”这一 THEN 子句、免审分支与内容/关联/AI 报告不变标为 `[ ]`。

#### Scenario: 任务标签原样重放不触发重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditingPersistsAndReplaysRelations
- Assertion scope: `editingTagsReopensReview` 断言重复添加已有效标签、重复移除已不存在的标签保持进行中，只有实际增删才重判；未断言重放前后标签关系集合不变。计划用例将补该关系断言。
- Coverage note: 任务状态未变已覆盖；关系集合未变标为 `[ ]`。

#### Scenario: 日志标签不触发任务状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview
- Assertion scope: 对当天日志添加和移除标签后，日志标签关系实际变化，任务仍为进行中，未触发任务重审。
- Coverage note: 日志标签增删对任务状态的负路径由该 MySQL 用例覆盖；不再依赖只证明日志标签写入成功的 `AnnotationMysqlTest` 用例。

#### Scenario: 标签重判按锁内当前状态判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditAfterConcurrentStatusChangeUsesCurrentState
- Assertion scope: 标签写入等锁期间任务状态变化后，按锁内当前状态判定；仍可编辑则重判，已不可编辑则返回 `STATE_CONFLICT`。
- Coverage note: 锁前状态变化的成功/冲突分支标为 `[ ]`；现有 `AnnotationMysqlTest::tagEligibilityRollsBackAcrossMidnight` 只覆盖跨业务日资格回滚，不覆盖任务状态并发判定，不能替代本场景。

#### Scenario: 标签重判条件更新失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditStateRaceRollsBackSuccessAuditAndAppendsFailureAudit
- Assertion scope: 标签写入后因任务状态并发变化而重判失败时返回 `STATE_CONFLICT`，标签关系与同事务成功审计回滚；失败审计按既有合同独立追加，不留下半写。
- Coverage note: 该测试尚未创建，标为 `[ ]`；现有 `AnnotationMysqlTest::tagEligibilityRollsBackAcrossMidnight` 只覆盖跨业务日资格失败回滚，不覆盖任务状态冲突与审计追加。
