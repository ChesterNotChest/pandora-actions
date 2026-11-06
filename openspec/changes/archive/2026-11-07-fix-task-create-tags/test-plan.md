# Test Plan — fix-task-create-tags

本文件只记录 delta 场景到测试/检查的映射，不记录运行结果；实际命令、通过/跳过数量见 `verification.md`。

## 归档口径

本 change 的三个 capability delta 已在实现期间合并进主规格，其中 `frontend--field-task-detail` 的「任务详情支持多标签且独立保存标记」又被后续规则扩展。归档使用 `--skip-specs`，不得再次同步旧 delta。以下映射按当前工作树中的测试源码核对；`tasks.md` 与 `verification.md` 里的旧审计记录不作为映射证据。

## backend--task

### Requirement: 创建任务可原子写入初始标签

#### Scenario: 选中已有标签随创建保存并保序

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::initialTagOrderDeterminesFirstTagColor`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered`
- Assertion scope: 服务层断言 `[B,A,B]` 只留 B、A 两条关系，读取顺序为 B、A，选择顺序为 1、2，目标类型为 TASK 且目标 id 正确；合同测试断言首标签颜色取 B 的 `#00AA00`；真实 MySQL 断言响应顺序、`tag_target` 行数、选择顺序和任务行数，证明任务与有序关系一并落库。

#### Scenario: 重复标识去重且保持首次出现顺序

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered`
- Assertion scope: 输入 `[B,A,B]` 时只建立 B、A 两条关系，顺序为 B、A；重复标识不报错、不重排，真实 MySQL 的选择顺序仍为 1、2。

#### Scenario: 未选标签不建立关系

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::omittedOrEmptyInitialTagsWriteNoRelations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::omittedInitialTagsCreatesTaskWithoutRelations`
- Assertion scope: 省略 `initialTagIds` 与提交空数组都创建成功，响应标签为空，关系仓库/真实 MySQL 中没有对应 `tag_target` 行。

#### Scenario: 未知或停用标签整体失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::nonPositiveInitialTagFailsBeforeTaskWrite`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask`
- Assertion scope: 不存在、已停用或非正整数的标识返回 `VALIDATION_FAILED` 并定位 `initialTagIds`；服务层任务数与关系数不变，真实 MySQL 中任务行与 `tag_target` 行都不写入。

#### Scenario: 创建权限不因初始标签放宽

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission`
- Assertion scope: `TaskPermission.canCreate=false` 时，即使携带有效 `initialTagIds` 仍返回 `FORBIDDEN`；任务数与关系数不变，标签目录可读不替代创建授权。

#### Scenario: 标签写入失败不留半写任务

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget`
- Assertion scope: 服务层在关系保存失败时抛出异常而不是返回成功，关系集合为空；SQLite 真实事务断言任务表与 `tag_target` 表计数都回到写入前，证明整体回滚。
- Coverage note: 服务层用例只断言关系集合，不能单独证明任务回滚；真实回滚证据来自 SQLite 用例。`TaskInitialTagMysqlTest::invalidOrDisabledInitialTagRollsBackTask` 是校验失败回滚，不是关系持久化失败，不把它当作本场景的行锁/提交失败证明。

## backend--tag-target

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags`
- Assertion scope: 有查看资格的用户能读到已有标签，但 `editable=false`，写接口返回 403；历史日志与已关闭任务的写接口返回 409 且 `editable=false`；失败后标签集合不增加。

#### Scenario: 待关闭任务不可修改标签

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations`
- Assertion scope: 待关闭任务的标签增删都返回 409；空集合用例断言状态仍为 `TO_BE_CLOSED`，非空集合用例进一步断言完整详情与既有标签集合逐项不变。

#### Scenario: 日志正文与标签使用相同修改窗口

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsAllowedWithinWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejectedAfterWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesCreationWindow`
- Assertion scope: 今天日志的创建者可写标签、仅查看者只能读；D-1 补写日志在建后窗口内 `editable=true`，可移除标签且正文不变；超过窗口后 `editable=false`，移除返回 409，正文与标签关系不变；业务日期前移不再单独决定资格，仍在窗口内可改，超出窗口后即使业务日期是今天也拒绝。
- Coverage note: 现行测试按「建后 24 小时」判定正文与标签的共同窗口；delta 中「D-1、D-2 即使仍在补写窗口内也不得加标签」已被 `2026-11-05-journal-edit-within-24h` 取代，`backfilledJournalTagEditsAllowedWithinWindow` 直接证明窗口内可改。本行只映射「正文与标签共用同一窗口」，不把旧禁令写成通过。

#### Scenario: 当天日志正文与标签使用同一编辑状态

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagWriteRequiresTodayAndViewOnlyCanRead`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::viewOnlyUserHasFalseTagEditableAndForbiddenWrite`
- Assertion scope: 今天日志的创建者可编辑并可增删标签；只有查看资格的用户能读到标签，但 `editable=false`，写接口返回 403，关系不变。

#### Scenario: 刚补写的历史日志不可再加标签

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejectedAfterWindow`
- Assertion scope: 补写的 D-1 日志超过建后窗口后，`editable=false`，增删返回 409，正文与既有标签关系保持不变。
- Coverage note: 窗口内补写后仍可改标签由 `backfilledJournalTagEditsAllowedWithinWindow` 直接证明；因此 delta 中不带窗口限定的「刚补写即不可再加标签」不再成立，本场景只映射窗口外拒绝，不声称旧绝对措辞已满足。

#### Scenario: 跨业务日后标签资格立即失效

- Test/check:
  - [ ] 旧 THEN 已被后续 24 小时窗口规则取代；未找到支持「跨业务日立即失效」的现行测试
- Assertion scope: 现行测试 `tagEligibilitySurvivesMidnightWithinWindow` 断言跨过午夜但仍在建后 24 小时内可继续改标签；`journalTagEligibilityUsesCreationWindow` 断言 25 小时后即使业务日期是今天也拒绝。
- Coverage note: 该 delta scenario 与现行代码/测试相反，属于被 `2026-11-05-journal-edit-within-24h` 取代的旧规则；保留 `[ ]` 记录差异，不把它写成通过，也不修改主规格。

#### Scenario: 创建任务时随请求建立首次关系

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::initialTagOrderDeterminesFirstTagColor`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered`
- Assertion scope: `POST /api/tasks` 携带 `initialTagIds` 时任务与有序标记关系一并建立，首标签颜色由首个所选标签决定；真实 MySQL 断言任务行、关系行数与选择顺序一并落库，不需要创建后再调用普通标记接口。事务回滚证据不在本条，见 `backend--task` 的 SQLite 用例。

#### Scenario: 任务标签实际变化触发重判

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress`
- Assertion scope: 员工任务实际添加或移除标签后回到待审核，标签关系实际写入/消失，名称、详情、起止时间不被标签端点改写；免审创建者（创始人）改标签后保持进行中。

#### Scenario: 任务标签原样重放不触发重判

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview`
- Assertion scope: 重新接受后重复添加已存在标签、重复移除已不存在的标签都保持进行中，标签集合不变；四个分支 add → replay → remove → replay 均有断言。

#### Scenario: 日志标签不触发任务状态

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview`
- Assertion scope: 今天日志添加/移除标签只改变日志—标签关系，任务状态保持进行中，任务内容不被日志标签端点改写。

#### Scenario: 标签重判按锁内当前状态判定

- Test/check:
  - [ ] 待补测试：`TaskMutationAtomicityMysqlTest::tagEditAfterConcurrentApprovalReadsCurrentState`（未创建）
- Assertion scope: `TaskMutationAtomicityMysqlTest::contentEditAfterConcurrentApprovalReadsCurrentState` 与 `TaskRelationConcurrencyMysqlTest::assigneeEditAfterConcurrentApprovalReadsCurrentStatus` 断言内容和关联人在任务行锁内重读当前状态；`TaskMutationAtomicityMysqlTest::rejudgeFailureRollsBackTagsAndAudit` 只覆盖条件更新失败，不是锁前读取分支。
- Coverage note: 标签写入与审核/关闭并发且状态在取锁前已变化的路径没有直接测试；不能把内容/关联人的锁内行为外推为标签分支已覆盖。保留 `[ ]`，不修改实现。

#### Scenario: 标签重判条件更新失败整体回滚

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackTagsAndAudit`
- Assertion scope: 条件更新失败时整次标签写入返回 `STATE_CONFLICT`，既有标签关系与任务状态保持，成功审计不落库、失败审计按独立事务追加。

## frontend--field-task-detail

### Requirement: 任务详情支持多标签且独立保存标记

#### Scenario: 多标签保存

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::连续添加两个标签只调用标记接口，首标签着色并按服务端状态呈现`
  - [X] `pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::标签标记失败保留任务编辑草稿`
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::连续选择多标签，移除首个再添加时排在末尾`
- Assertion scope: 连续添加两个标签只调用两次标记接口，顺序为 `[1,2]`；首标签颜色 `#FF0000` 进入任务名称卡着色；状态取服务端刷新后的待审核；标签保存不提交任务内容/关联人，只允许重新读取任务。标记失败时正文草稿保留，不调用内容/重提/关联人端点。标注区用例补充移除首个后再添加时顺序变为 B、A 且不写任务。
- Coverage note: 上述用例证明服务端确认顺序、首标签颜色、服务端状态和失败草稿保留；“任务内容逐字段不变”由“未调用内容端点 + 名称卡仍唯一”间接证明，没有逐字段前后比较。

#### Scenario: 新建任务随创建一次提交标签

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce`
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::新建任务带初始标签创建成功后直接进入详情且不补发标记请求`
  - [X] `pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体`
- Assertion scope: 页面只发起一次创建，草稿携带所选标签顺序；生产装配下创建成功直接进入详情，普通标记接口调用为 0；API 测试断言 POST 请求体包含有序 `initialTagIds`，不包含 `creatorId`。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::初始标签创建失败只创建一次且保留表单与标签`
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError`
- Assertion scope: 创建失败后 `created=null`，只调用一次创建，不显示“创建成功”，已选标签与字段错误仍在，不补发普通标记接口；等待 1 秒后仍只有一次创建。组件用例补充名称、已选标签、字段错误与错误横幅保留。
- Coverage note: 失败夹具只填写名称与标签，未填写详情/关联人，因此“详情与关联人保留”没有被直接断言；本场景只按实际断言记录，不虚构这两项的覆盖。

### Requirement: 新建任务表单提供初始标签选择

#### Scenario: 入口与选中效果

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_exposesExistingTagEntryAndShowsSelection`
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::新建任务带初始标签创建成功后直接进入详情且不补发标记请求`
- Assertion scope: 页面显示“标签”入口与“未选择标签”，弹窗列出 A、B，确认后两个已选 chip 与名称出现，入口可再次打开；生产装配用例进一步断言已选 chip 的颜色取标签色、名称为“重要”，并再次打开弹窗后取消。
- Coverage note: `date_editor_visual_test.dart` 的截图用例只生成图片，不断言颜色或再次打开；本场景的颜色/重开证据来自上面的生产装配用例，截图不作为断言。

#### Scenario: 只选已有标签且无管理入口

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_tagPickerOnlySelectsExistingTags`
- Assertion scope: 标签弹窗中没有“新建标签”“保存标签”“删除标签”，也没有 `TextField`，只能勾选目录中的已有标签。

#### Scenario: 目录读取失败仍可无标签创建

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_tagCatalogFailureCanRetryAndCreateWithoutTags`
- Assertion scope: 目录读取失败时显示失败文案与重试，不显示选择入口；重试成功后恢复选择入口；不选标签仍能创建，创建草稿的 `initialTags` 为空。

#### Scenario: 创建失败保留选择并定位字段

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError`
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::初始标签创建失败只创建一次且保留表单与标签`
- Assertion scope: 服务端以 `VALIDATION_FAILED(initialTagIds)` 拒绝后，页面保留名称、已选标签、字段错误与错误横幅，不显示创建成功，只创建一次且不自动重试。
- Coverage note: 失败夹具未填写详情/关联人，因此这两项的保留未被直接断言；不能把“表单保留”扩大为所有字段均已证明。

#### Scenario: 提交中不可修改标签

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_submittingDisablesTagChanges`
- Assertion scope: 提交中标签选择按钮的 `onPressed` 为 null，已选 chip 的 `onDeleted` 为 null，已选标签不被改写。

#### Scenario: 编辑与重提不带初始标签

- Test/check:
  - [X] `pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体`
  - [X] `pandora_actions/test/api_field/task_detail_api_test.dart::apiTaskDetail_resubmitRoundTrip_preservesStoredMinutes`
- Assertion scope: 一般编辑 PUT 请求体不含 `initialTagIds`，名称与关联人接口保持独立；驳回重提请求体也不含 `initialTagIds`，起止时刻仍按原业务墙钟提交。

## 辅助证据（不参与场景通过判定）

- `pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::contractIncludesClosureStateAndReviewSemantics` 只断言 OpenAPI 文本包含 `initialTagIds` 字符串，不证明 `TaskCreateRequest` 的属性 schema；DTO 请求体由 `pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体` 直接断言。
- `date_editor_visual_test.dart` 的新建任务标签截图只作为视觉证据，不作为颜色、重开或行为断言。
- 当前工作树没有 `AuditDetailPolicyTest`，当前审计快照字段是 `tagCount` 而不是旧记录中的 `initialTagCount`；`tasks.md`/`verification.md` 里的 `AuditDetailPolicyTest` 与 `initialTagCount` 来自旧基线，本计划不采用，也不把它们写成当前覆盖。
- 契约快照与客户端再生成属于验证过程，不在本场景映射中；相关限制见 `verification.md`。
