# Test Plan — add-task-close-review

本文件只记录 delta 场景到测试的映射，不记录运行结果；实现阶段的真实命令与限制见 `verification.md`。

## 归档口径

- 本 change 的 `backend--task`、`backend--task-user`、`frontend--field-task-detail`、`frontend--field-ai` delta 已在实现期间合并进主规格，之后又被后续 change 改写过措辞或场景，**不得再次同步**，否则会回退主规格。
- `frontend--field-home` 的「首页独立待审核入口」已被 `2026-11-03-add-task-notification-center` 整条替换为「首页固定通知入口与未读徽标」；该 requirement 只保留为历史记录，不映射到现行测试，也不写回主规格。同一 capability 内仍然有效的「公司十大任务展示本人即将到期任务」不由本 change 改写，沿用主 sidecar。
- 因此归档应使用 `openspec archive add-task-close-review --skip-specs --yes`。以下映射优先覆盖本 change 引入的关闭审批场景；MODIFIED block 中未受本 change 影响的既有场景沿用主规格 sidecar，不在本文件重复抄录。

## backend--task

### Requirement: 创建者申请关闭进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions`
- Assertion scope: 申请后进入待关闭且完成时间为空；接受后转为已关闭并记录完成时间；关闭前后 `assigneeIds` 相等，任务与关联仍保留。该用例未逐字段比较名称/详情，不能外推为关闭前后全部内容不变。

#### Scenario: 申请后审核驳回

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions`
- Assertion scope: 驳回后恢复进行中、完成时间为空、内容与关联不变，并可再次申请关闭。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::closureRequiresCreatorAndIndependentStrictSuperior`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::highestRoleDoesNotBypassReview`
- Assertion scope: 非创建者申请返回 `FORBIDDEN`；创建者自审由 `closureRequiresCreatorAndIndependentStrictSuperior` 覆盖；重复申请/重复处理返回 `STATE_CONFLICT`；`highestRoleDoesNotBypassReview` 证明最高职位不能审核同层创建者的待关闭任务，不把它写成“最高职位不能自审”。

### Requirement: 任务以总体为单位持久化

#### Scenario: 完成时间

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant`
- Assertion scope: 只有关闭审核通过才写入完成时间；驳回恢复进行中且完成时间为空；固定时钟下完成时间取同一 UTC 瞬时。

### Requirement: 任务的两组取值集合

#### Scenario: 取值不越界

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskStatusAndSourceValueSetsAreClosed`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::wrongQueryParameterTypeIsValidationFailure`
- Assertion scope: 状态枚举与任务表 CHECK 均为五态，来源仍为两值，且不存在优先级列；非法状态查询返回 `VALIDATION_FAILED`。

### Requirement: 任务状态

#### Scenario: 状态转换矩阵

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations`
- Assertion scope: 本 change 新增的 `进行中 → 待关闭 → 已关闭 / 进行中` 转换、待关闭拒绝编辑类动作、待关闭标签写入 409、已关闭拒绝后续动作均有具名断言。
- Coverage note: 完整 18 项状态矩阵映射见 `openspec/specs/backend--task/test-plan.md` 的同名场景；本文件只列本 change 直接改写的行，不把矩阵其余行重复计为本次新增覆盖。

#### Scenario: 待关闭任务拒绝编辑类动作

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations`
- Assertion scope: 待关闭任务拒绝一般编辑、重提、替换关联人、逻辑删除与重复申请；接受/驳回关闭申请仍可用；标签增删返回 409。`toBeClosedTagWriteRejected` 从空标签集合出发断言状态仍待关闭；`toBeClosedTagWriteRejectsAndKeepsRelations` 先写入非空标签，再断言增删均 409、完整详情与标签集合逐项不变。
- Coverage note: 非空已有标签保留、内容/关联人/完成时间不变由 `toBeClosedTagWriteRejectsAndKeepsRelations` 直接证明；不再把空集合用例当作完整冻结证明。

#### Scenario: 已关闭任务是生命周期终点

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::closedTaskIsFinal`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags`
- Assertion scope: 已关闭任务拒绝编辑、重提、审核、终止与关联人变更，内容、完成时间与关系保持不变；标签添加被拒且 `editable=false`。
- Coverage note: 标签移除、403/404 分支与失败后关系保持另有「已关闭任务的动作按权限与状态分别失败」映射；本条不把添加 409 外推为完整标签覆盖。

#### Scenario: 已关闭任务仍可逻辑删除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedTaskCanStillBeLogicallyDeleted`
- Assertion scope: 已关闭任务仍可按既有逻辑删除合同标记删除，终态与完成时间不被改写。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::assigneeReorderAndDuplicateReplayDoesNotRejudge`
- Assertion scope: 关联人集合或标签集合实际变化后，按创建者当前职位重判；原样重放不触发重判。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::unchangedAssigneeSetDoesNotRejudge`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::unchangedContentDoesNotReopenReview`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview`
- Assertion scope: 内容未变、关联人同集重放、添加已存在标签、移除未生效标签均保持状态不变；`editingTagsReopensReview` 显式断言 add → replay → remove → replay 四个分支。

### Requirement: 完成率分子仅统计已关闭任务

#### Scenario: 审核驳回不增加完成任务数

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::rejectionDoesNotCountAsCompleted`
- Assertion scope: 驳回后任务为已驳回，`completed=0`、`executable=0`，不把驳回算作完成。

#### Scenario: 完成率排除未进入执行的任务

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::onlyPendingOrRejectedMeansNotApplicable`
- Assertion scope: 只有待审核/已驳回时分母为零，`applicable=false` 且不显示 0%。

#### Scenario: 待关闭计入执行阶段分母（当前主规格补充，旧 delta 无此场景）

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
  - [X] `pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭计入执行阶段分母且不计完成`
- Assertion scope: 待关闭申请后 `executable` 增加而 `completed` 不增加；前端统计模型把待关闭计入分母、不计入已关闭分子。
- Coverage note: 此场景用于记录现行主规格的完成率口径，不是旧 `backend--task` delta 的场景；不把它算作本 change 新增的 delta 覆盖。

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 待关闭任务的动作按状态失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::closureRequiresCreatorAndIndependentStrictSuperior`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected`
- Assertion scope: 待关闭任务的一般编辑、重提、终止、替换关联人、逻辑删除、重复申请与标签增删分别返回 `STATE_CONFLICT`；非创建者申请/自审返回 `FORBIDDEN`。

#### Scenario: 已关闭任务的动作按权限与状态分别失败

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskKeepsForbiddenForUnauthorizedCallers`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::missingTaskIsNotFoundForClosedActions`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteKeepsRelations`
- Assertion scope: 已关闭任务的动作分别返回 403/404/409；标签写入同样区分，失败后任务与关系不变。

#### Scenario: 并发审核只有一个成功

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict`
  - [X] `pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::reviewedTaskCannotBeReviewedAgain`
- Assertion scope: 两个并发审核只有一个成功，另一个 `STATE_CONFLICT`；获胜决定不被覆盖。

#### Scenario: 越界取值被拒

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unknownEnumValueIsValidationFailure`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskStatusAndSourceValueSetsAreClosed`
- Assertion scope: 五态之外的写入被枚举/数据库约束拒绝，查询非法状态返回字段定位的 `VALIDATION_FAILED`。

### Requirement: 删除受任务状态约束

#### Scenario: 待审核任务不能被删除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::pendingReviewTaskCannotBeDeleted`
- Assertion scope: 待审核任务逻辑删除返回 `STATE_CONFLICT`；`disabled` 标志仍为 false，详情仍可读取，状态仍为待审核。该用例未逐项比较任务内容或 `task_user` 关联关系，不能声称已经断言“内容与关联不变”。
- Coverage note: delta THEN 中的“内容与关联关系不变”在本用例里只有状态与可读性证据；未找到待审核删除场景下逐字段比较内容/关联的测试，保留为部分覆盖。待关闭删除另由 `TaskCloseReviewTest::pendingClosureRejectsMutationDeletionAndDuplicateRequest` 的 `disable` 冲突覆盖；`TaskDeletionTest` 没有待关闭夹具。

#### Scenario: 已驳回任务不能被删除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::rejectedTaskCannotBeDeleted`
- Assertion scope: 已驳回任务删除返回 `STATE_CONFLICT`，状态保持已驳回。

#### Scenario: 进行中任务仍可删除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt`
- Assertion scope: 进行中任务逻辑删除成功，从详情与集合消失，状态与完成时间保持原值。

#### Scenario: 已关闭任务仍可删除

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedTaskCanStillBeLogicallyDeleted`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closedTaskCanStillBeLogicallyDeleted`
- Assertion scope: 已关闭任务仍可逻辑删除，终态与完成时间不被改写；SQLite 验证关系行停用。

#### Scenario: 无权者先被权限拒绝

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::employeeCannotDeleteAnotherCreatorsTask`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::missingTaskIsNotReportedAsSuccessfulDeletion`
- Assertion scope: 无权限先返回 `FORBIDDEN`，不存在返回 `NOT_FOUND`，不伪装删除成功。
- Coverage note: 待关闭删除由 `TaskCloseReviewTest::pendingClosureRejectsMutationDeletionAndDuplicateRequest` 的 `disable` 冲突覆盖，未新增独立的 `TaskDeletionTest` 待关闭用例。

### 未在本文件重复的既有场景

以下 MODIFIED 场景没有被本 change 改写，或只做了状态枚举的机械补全，映射沿用 `openspec/specs/backend--task/test-plan.md` 的同名场景；本文件不重复抄录，也不把 sidecar 的既有 `[X]` 算作本 change 的新增覆盖：

- 任务以总体为单位持久化：「一条任务的完整记录」。
- 任务状态：「状态取值」「待审核不能直接完成」「驳回后修改并重新提交」「已通过任务编辑后重新判定」「职位变化不追溯既有状态」「并发状态变化按锁内当前状态判定」「重判条件更新失败整体回滚」。
- 完成率：「完成率按截止月份归属」「不传月份取配置业务时区当前年月」「公司完成率跨创建者且不按可见范围收窄」「历史月份仍是公司范围」「公司聚合与个人 AI 任务统计相互独立」「非法月份被拒」。
- 任务具有 UTC 起止时刻：全部三个场景。
- 任务业务异常：「任务失败按操作条件映射」「无权限与不存在相区分」「持久化失败不留半写」。

## backend--task-user

### Requirement: 待关闭任务关联保持且不可替换

#### Scenario: 待关闭替换关联人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations`
- Assertion scope: 待关闭时 `replaceAssignees` 返回 `STATE_CONFLICT`，任务详情在请求前后相等；关闭审核通过后关联人集合保持不变。
- Coverage note: `openspec/specs/backend--task-user/test-plan.md` 目前没有该需求的独立条目；本表给出本 change 的直接定位，主 sidecar 补齐另行处理。

## frontend--field-task-detail

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::确认对话框：取消不产生请求；确认后待关闭且不记录完成时间`
- Assertion scope: 取消不产生请求；确认后只调用 `terminate`，页面显示待关闭且不显示完成时间。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭仅上级可审核，通过关闭、驳回恢复进行中`
- Assertion scope: 待关闭仅严格上级出现接受/驳回；接受后状态为已关闭并记录完成时间，驳回后恢复进行中且无完成时间；反馈与结果一致。

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核不显示按账号数量推断的缺少审核人提示`
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::创建者看不到审核入口，状态之外不重复解释审核规则`
  - [X] `pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录`
- Assertion scope: 待审核时没有「暂无可用审核人」提示；创建者不出现审核/重提动作；API 只消费 `reviewEligible`，不请求部门、团队、成员或人员目录。

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::已关闭任务不提供审核重提或终止，不常驻重复规则说明`
  - [X] `pandora_actions/test/field/task_detail/task_detail_controller_test.dart::已关闭任务不能进入编辑，也不能提交内容或关系变更`
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已关闭保留`
- Assertion scope: 已关闭页面无编辑、重提、接受、驳回、申请关闭，状态与完成时间如实显示；删除入口按删除合同保留。

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::四种状态各自如实呈现，不把待审核伪装成进行中`
  - [X] `pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作`
- Assertion scope: 页面遍历五种状态断言真实标签；API 在本人/不可审核状态即使投影为 true 也不出现接受/驳回。

#### Scenario: 进度不换算百分比

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比`
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::四种状态各自如实呈现，不把待审核伪装成进行中`
- Assertion scope: 页面无 `%`，进度区显示真实状态，不用零值、日志数或时间比例推算百分比。

### Requirement: 删除入口按任务状态给出

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已关闭保留`
  - [X] `pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭仅上级可审核，通过关闭、驳回恢复进行中`
- Assertion scope: 待审核创建者页面没有「删除任务」；待关闭待处理时同样没有删除入口。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已关闭保留`
- Assertion scope: 已驳回创建者页面只有「修改并重新提交」，没有「删除任务」。

#### Scenario: 进行中与已关闭仍可删除

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已关闭保留`
  - [X] `pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::确认删除后调用删除接口并离开详情`
- Assertion scope: 进行中、已关闭创建者页面都出现「删除任务」；确认后只调用删除接口并按来源合同离开详情。

#### Scenario: 服务端状态冲突不当作删除成功

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_page_test.dart::服务端状态冲突不把详情当作已删除`
  - [X] `pandora_actions/test/field/task_detail/task_detail_time_and_limits_test.dart::删除被服务端状态冲突拒绝时保留详情并提示无法删除`
- Assertion scope: 冲突时保留任务名称与详情、不离开页面、不把任务当已删除，并显示无法删除的提示。

## frontend--field-ai

### Requirement: 呈现客观数据

#### Scenario: 截止任务计数排版

- Test/check:
  - [X] `pandora_actions/test/field/ai/field_ai_page_test.dart::可用宽度足够时五状态单行排列`
  - [X] `pandora_actions/test/field/ai/field_ai_page_test.dart::360 手机 1.3：大数量计数完整保留（含四位数）`
- Assertion scope: 状态网格按全部五态渲染；窄屏两列等宽且末行不足留空，宽屏单行五列，不截断、不缩小字号。
- Coverage note: `openspec/specs/frontend--field-ai/test-plan.md` 的「截止任务计数排版」行仍描述四列/2×2，未反映本 change 的五态；主 sidecar 需单独修订，不能用旧行宣称五态已覆盖。

#### Scenario: 按所选自然月呈现完成率

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭计入执行阶段分母且不计完成`
  - [X] `pandora_actions/test/field/ai/ai_objective_stats_test.dart::分子只计已关闭，分母为进行中 + 已关闭，待审核与已驳回不计入`
- Assertion scope: 待关闭进入分母、不进入已关闭分子；待审核与已驳回不计入；页面完成率按所选自然月呈现。
- Coverage note: `ai_objective_stats_test` 的用例名未包含待关闭，待关闭分母由 `task_close_review_test` 的统计模型用例补证；两者合起来覆盖本 change 新增口径。

未在本文件重复的既有场景：「客观数据呈现」「客观数据来自既有记录」「本人关联任务才计入」「不以来源或工作量替代关联归属」「重复关联不重计」「切换任务统计月份」「历史空月份」「月份选择控件」「切换期间的迟到结果」。它们不由本 change 改写，映射见 `openspec/specs/frontend--field-ai/test-plan.md`；其中「本人关联任务才计入」「不以来源或工作量替代关联归属」在该 sidecar 中仍是待复核跨规格项，不能当作已覆盖。

## frontend--field-home（被后续需求取代，不映射）

`Requirement: 首页独立待审核入口` 已被 `2026-11-03-add-task-notification-center` 整条替换。主规格现行条目是「首页固定通知入口与未读徽标」和「未读徽标来自本人收件关系并按生命周期刷新」；旧 `home_review_entry_test.dart` 即使仍存在，也不能作为现行铃铛合同仍有效的证据。

同一 delta block 里的「公司十大任务展示本人即将到期任务」仍然有效，且不由本 change 改写；其场景沿用 `openspec/specs/frontend--field-home/test-plan.md`，本文件不重复映射。

- 同步结论：该 **requirement** 不写入主规格，归档使用 `--skip-specs`。
- 证据：`openspec/changes/archive/2026-11-03-add-task-notification-center/design.md`（旧「首页独立待审核入口」整条移除）与当前 `openspec/specs/frontend--field-home/spec.md`。
