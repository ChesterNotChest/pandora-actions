# backend--task 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：并入 PR #35 的「仅本人关联」过滤场景与 dev #31 的关键词过滤场景；未列出的既有场景未在本轮重审。PR #35 审查未重审既有关键词场景，关键词行为及限制取 dev #31 的实际断言与运行记录。覆盖状态表示断言是否证明了场景，运行结果另见「最近验证」。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 任务集合读取支持仅本人关联的过滤 | 返回我有效关联的任务，包括本人创建 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | 服务层及 SQLite 实际查询断言包含创建且关联本人的任务；仅创建未关联、失效关联、未通过状态仍被排除，total 与取页同源。 |
| 任务集合读取支持仅本人关联的过滤 | 关联关系失效后不再出现 | 已覆盖 | [TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | SQLite 实际执行：`task_user.disabled=1` 的任务不进入集合；`total` 同步为 2。 |
| 任务集合读取支持仅本人关联的过滤 | 与状态过滤同时生效 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | 待审核与已驳回即使有有效关联也被排除；进行中与已关闭保留。 |
| 任务集合读取支持仅本人关联的过滤 | 不传参数时行为不变 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations（默认 total=5）<br>::listIncludesTasksAssociatedWithSelfOrSubordinates | 服务层验证默认仍按创建者 ∪ 有效关联人返回；未做页面级回归。 |
| 任务筛选、total 与分页使用同一集合 | 状态、关键词与日期同时 AND | 部分覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::listCombinesStatusKeywordAndRangeWithAnd<br>[TaskRepositoryQueryContractTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java)::associatedOnlyFilterNarrowsVisibilityInSql | 既有 AND 用例不含 `associatedOnly`；契约测试只断言 JPQL 文本，没有把 `associatedOnly` 与关键词/日期一起执行。 |
| 任务筛选、total 与分页使用同一集合 | total 与分页同一集合 | 已覆盖 | [TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations<br>::rangeStatusAndPaginationShareOneSet | SQLite 实际执行 `countQuery` 与取页；断言 `total=2` 且结果两页同源。 |
| 任务集合读取支持关键词过滤 | 关键词跨名称与详情 OR | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：关键词对名称与详情 OR，大小写不敏感，trim 后生效<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::keywordMatchesNameOrDetailLiterally | Service 原子串和大小写；SQLite 真实执行 JPQL，断言名称与详情各命中一条。 |
| 任务集合读取支持关键词过滤 | 空关键词不搜索 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：空白关键词等价于不搜索 | 纯空白关键词返回全部可见任务，未把空串拼进过滤。 |
| 任务集合读取支持关键词过滤 | 百分号与下划线按字面量 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：% 与 _ 是字面量，不充当通配符<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::keywordMatchesNameOrDetailLiterally | 断言 `%`/`_` 只命中真实包含该字符的任务。 |
| 任务集合读取支持关键词过滤 | 不搜索创建人姓名 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：不搜索创建人姓名 | 以创建人姓名搜索返回 0；关联人搜索另行覆盖，创建人不单独成为字段。 |
| 任务集合读取支持关键词过滤 | 关联人命中仍须符合权限与状态 | 已覆盖 | [TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::关联人姓名账号模糊匹配，排除无效关系及停用人员，计数和分页一致<br>[TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：关键词搜索仍受查看范围约束 | SQLite 断言姓名/账号、大小写、分页 total/last、失效关联与停用账号、状态交集，以及受限查看分支不因姓名命中扩大范围；Service 断言关键词仍受查看范围约束。SQLite 结果不冒充 MySQL 方言验证。 |

## Current Mapping

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
- Assertion scope: 只返回目标有效关联且查看者可见任务；状态/日期/排序/total/分页同源。

#### Scenario: 未关联的任务不混入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
- Assertion scope: 目标创建但未关联不出现；另一有效关联任务出现。

#### Scenario: 目标人员无任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 成功空 items、total=0、last=true，不补他人任务。

#### Scenario: 参数冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
- Assertion scope: 同时传 400，任务查询不执行。

#### Scenario: 旧调用不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::existingListQueriesWithoutTargetRemainUnchanged
- Assertion scope: 无目标参数时既有状态/日期/权限/分页/排序不变。

### Requirement: 目标人员任务的人员级授权

#### Scenario: 本人目标允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::selfTargetIsAllowed
- Assertion scope: 任意已认证用户 target=自己返回 200，只含本人有效关联任务；不被同级规则误拒。

#### Scenario: 管理员读取他人目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::adminTargetIsAllowedAndCountMatchesPage
- Assertion scope: 管理员 mng 读取下属目标返回 200；只含目标有效关联任务，count/total 与 TaskViewScope 取页同源、分页稳定。

#### Scenario: 除本人外的同级或更高职位人员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::peerOrHigherOtherTargetIsForbidden
- Assertion scope: 非管理员指定除本人外同级/更高 403；人员目录可见不放过。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 不存在或非在职 404，不返回空集合冒充成功。

### Requirement: 目标员工月概览与任务计数

#### Scenario: 上级读取目标概览

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::supervisorReadsOverviewCountsAndAllowedProfileFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::omittedMonthUsesCurrentBusinessMonth
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsTargetEffectiveAssociationsWithinViewerScopeAndMonth
- Assertion scope: 200 返回姓名/电话/邮箱、month、completed/executable/applicable；计数只来自目标有效关联且查看者可见、截止日在该月的任务；不传 month 时固定业务时钟下按当前业务月查询；不返回 ratePercent。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 404，不返回资料或计数。

#### Scenario: 无权查看目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::unauthorizedTargetIsForbidden
- Assertion scope: `canViewPersonCalendar` 不通过时 403；人员目录/资料可见不替代授权。

#### Scenario: 非法月份

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::invalidMonthIsValidationFailed
- Assertion scope: 非 `YYYY-MM` 返回 `VALIDATION_FAILED`，不读取统计。

#### Scenario: 计数口径与目标关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsOnlyTargetEffectiveAssociationsWithinViewerScope
- Assertion scope: 同月已关闭/进行中/待审核/已驳回/仅他人关联夹具；completed 只计已关闭，executable 只计进行中+已关闭，待审核/已驳回/未关联目标不进入。

#### Scenario: 零分母与最小响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::zeroDenominatorAndNoRatePercent
- Assertion scope: completed=0、executable=0、applicable=false；不返回 0% 或 ratePercent。

#### Scenario: 响应字段最小化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::responseOnlyAllowedFieldsNoIdCardBirthdayMbti
- Assertion scope: 响应只有姓名/电话/邮箱、month、completed/executable/applicable；不含身份证号/生日/MBTI/其他资料/ratePercent。

- `associatedOnly=true` 只要求本人有效关联，不再排除本人创建；状态、权限范围、关键词与日期交集保持原筛选。
- `TaskServiceTest::associatedOnlyKeepsMyApprovedAssociations` 与 `TaskSearchSqliteTest::associatedOnlyFiltersCreatorStatusAndDisabledRelations` 验证本人创建且关联的任务被包含，取页与总数一致；仅创建未关联、失效关联与未通过状态仍被排除。
- `calendar_api_test.dart` 新增本人创建且关联任务的客户端保留断言，继续检查请求中的状态与关联过滤参数。

## 2026-10-24 删除受任务状态约束

- `TaskDeletionTest::pendingReviewTaskCannotBeDeleted`、`TaskDeletionTest::rejectedTaskCannotBeDeleted` 覆盖待审核与已驳回：均返回 `STATE_CONFLICT`，记录仍可读取、`disabled` 未被写入、状态不变。
- 进行中（`authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt`）与已关闭（`closedTaskCanStillBeLogicallyDeleted`）可删沿用既有用例；无权（`employeeCannotDeleteAnotherCreatorsTask`）仍是 `FORBIDDEN`，不受状态门槛影响。
- 运行：`./mvnw.cmd -q test -Dtest=TaskDeletionTest` → 6 通过、0 失败。未运行全量后端。

## 2026-10-29 关闭审批补充验证

- 关闭申请进入 TO_BE_CLOSED，不记录完成时间；上级通过进入 CLOSED，驳回恢复 IN_PROGRESS。
- 待关闭不可编辑、替换关联人、修改标签、逻辑删除或重复申请；内容、关联和完成率口径保持一致。
- 首页审核提醒与总表筛选包含待关闭，前端 API 能解析新状态；统计网格支持五状态。
- 证据与运行限制见 `openspec/changes/add-task-close-review/verification.md`；MySQL 迁移与并发用例须在可用测试库执行，不以本地 SQLite 代替。

## 2026-11-03 编辑重审与任务业务异常补充映射

### Requirement: 任务状态

#### Scenario: 状态转换矩阵

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 分别断言创建进入待审核/进行中、待审核接受与驳回、驳回后重提进入待审核或进行中、进行中实际编辑在需要/不需要审核时的两种去向、关闭申请审核通过/驳回、待关闭拒绝编辑类动作、已关闭拒绝后续动作（含已关闭标签写入 409）；待关闭任务的标签变更尚无断言。
- Coverage note: 未新增单一矩阵驱动测试；矩阵是合取合同。待关闭任务标签变更、已关闭任务标签移除/关系保持、内容与标签免审分支仍为部分覆盖或 `[ ]`；不声称所有转换行均已完整断言。

#### Scenario: 状态取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::contractIncludesClosureStateAndReviewSemantics
- Assertion scope: 创建用例断言待审核/进行中，审核驳回用例断言已驳回，关闭审批用例断言待关闭与已关闭的实际返回值；契约测试只断言 OpenAPI 文本包含关闭状态语义，不证明运行时返回值。
- Coverage note: 五个状态的实际返回值由前四个用例覆盖；`TaskCloseContractTest` 仅文档文本存在性，不作为运行时状态证明，不再把它算作 CLOSED 的运行时证据。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::pendingTaskCannotBeTerminated
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::peersCannotReviewEachOther
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::subordinatesCannotReviewSuperiors
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingCannotBypassReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associationDoesNotGrantCreatorCriterionActions
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
- Assertion scope: `pendingTaskCannotBeTerminated` 断言创建者终止待审核任务失败且状态仍为待审核；`peersCannotReviewEachOther` 实际断言管理员不能审核创始人创建的任务；`subordinatesCannotReviewSuperiors` 断言下级不能审核上级；`editingCannotBypassReview` 断言一般编辑不改写待审核状态；`associationDoesNotGrantCreatorCriterionActions` 断言关联不产生审核资格；`acceptMovesPendingToInProgress` 断言严格更高职位的上级可以接受。
- Coverage note: 直接审核拒绝、编辑绕过与关联绕过分别由不同用例覆盖；`peersCannotReviewEachOther` 的用例名与实际管理员/创始人构造不完全一致，本台账按实际断言描述；未新增完整审核资格矩阵测试。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitPreservesOriginalContentAndRelations
- Assertion scope: 现有用例断言同一任务 id、更新后的名称、待审核或进行中的去向；原文与关联关系保留没有显式断言，计划用例将断言原详情与关联不变。
- Coverage note: “保留原文及关联”的断言尚缺，标为 `[ ]`；不把 id 相同外推为内容与关联保留。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeChangeReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingContentReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::contentEditAuditUsesReopenedStatus
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentEditOnNoReviewCreatorStaysInProgress
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 内容或关联人实际变化后，需要审核的创建者进入待审核，免审创建者的关联人路径保持进行中；MySQL 用例断言返回状态与审计详情记录重审后的状态。
- Coverage note: 标签路径在“关联人与标签变更同样重新判定”下单独映射；内容免审分支与标签免审分支尚无断言，标为 `[ ]`；本条不把关联人覆盖外推为全部路径覆盖。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeUsesCurrentRoleWhenReviewBecomesRequired
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview
- Assertion scope: `currentRoleAppliesOnlyToLaterSubmissions` 断言职位变化不改写既有任务，只影响后续创建；`contentChangeUsesCurrentRoleWhenReviewBecomesRequired` 断言后续编辑按新职位重判；`resubmitEntersInProgressWhenCurrentRoleNoLongerNeedsReview` 断言晋升后重新提交按当前职位进入进行中。
- Coverage note: 既有状态不追溯由创建用例断言；重新提交与编辑两条后续路径分别由两个用例覆盖，未把创建用例外推为全部路径。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelTaskStaysInProgressWhenAssigneesChange
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 关联人集合实际变化后，需要审核的创建者回到待审核，免审创建者的关联人路径保持进行中；`editingTagsReopensReview` 断言任务标签新增和移除都回到待审核，重复增删保持进行中；免审创建者标签编辑尚未断言。
- Coverage note: 关联人需审/免审与标签需审已覆盖；标签免审分支标为 `[ ]`，不声称已覆盖。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::unchangedAssigneeSetDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::unchangedContentDoesNotReopenReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingAssigneesReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::deduplicatesRepeatedAssignees
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::assigneeOrderOrDuplicateDoesNotRejudge
- Assertion scope: 内容未变、关联人集合未变、标签重复增删时保持进行中；关系层用例断言换序重放 `changed=false`、重复项被去重；任务层关联人换序/重复的端到端状态断言尚未创建。
- Coverage note: 空集重放、关系层换序/去重、标签重复增删已覆盖；关联人端到端换序/重复标为 `[ ]`。

#### Scenario: 待关闭任务拒绝编辑类动作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: `pendingClosureRejects...` 断言待关闭任务拒绝一般编辑、重提、替换关联人、逻辑删除与重复申请；批准/驳回用例断言关闭审核仍可用；标签增删拒绝尚无断言，计划用例补 `STATE_CONFLICT` 且关系不变。
- Coverage note: 编辑、关联人、删除与审核路径已覆盖；待关闭标签写入标为 `[ ]`。

#### Scenario: 已关闭任务是生命周期终点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::closedTaskIsFinal
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 已关闭任务拒绝编辑、重提、审核、终止与关联人变更，内容、完成时间与关系保持不变；标签变更只有 `AnnotationMysqlTest::historicalAndClosedTargetsAllowCommentsButNotTags` 的添加 409/`editable=false` 证据，移除与关系保持尚未断言。
- Coverage note: 标签移除、403/404 分支与失败后关系保持未在本场景断言，见“已关闭任务的动作按权限与状态分别失败”的 `[ ]` 映射；不把添加 409 外推为完整标签覆盖。

#### Scenario: 已关闭任务仍可逻辑删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedTaskCanStillBeLogicallyDeleted
- Assertion scope: 已关闭任务仍可按既有逻辑删除合同标记删除，不被当作编辑或重新打开。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::assigneeEditAfterConcurrentApprovalReadsCurrentStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::assigneeReplayComparesCurrentSetInsideTaskLock
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::taskClosedWhileWaitingForUserLockIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::replaceAssigneesAndTaskDeletionDoNotDeadlock
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::editSeesConcurrentlyTerminatedState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::contentEditAfterConcurrentApprovalReadsCurrentState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editAfterConcurrentDeletionReturnsNotFound
- Assertion scope: 关联人路径断言等锁期间待审核变进行中后按当前状态成功重判，以及等锁期间关闭时返回 `STATE_CONFLICT` 且关系不变；删除并发用例断言最终任务逻辑删除、无有效关联，但不单独断言编辑读到的错误码；内容路径现有用例只构造锁读时已关闭并断言冲突，未覆盖锁前审核通过后成功重判。
- Coverage note: 关联人成功/冲突与删除并发清理已覆盖；内容成功分支与“删除后编辑返回 `NOT_FOUND` 且无半写”标为 `[ ]`；`replaceAssigneesAndTaskDeletionDoNotDeadlock` 只证明不死锁/关系清理，不是重判或错误码断言。标签锁前状态变化映射在 `backend--tag-target` 下，标为 `[ ]`。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::rejudgeRaceIsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::rejudgeRaceRollsBackSuccessAuditAndAppendsFailureAudit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::assigneeRejudgeRaceRollsBackSuccessAuditAndAppendsFailureAudit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditStateRaceRollsBackSuccessAuditAndAppendsFailureAudit
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::rejudgeRacePreservesCommittedStateAction
- Assertion scope: 现有服务层用例只断言条件更新竞争返回 `STATE_CONFLICT`；计划用例分别断言内容、关联人、标签写回滚且无同事务成功审计，失败审计按 `backend--admin-audit-log` 独立追加，以及竞争事务已提交的状态动作仍被保留。
- Coverage note: 条件更新冲突的异常已覆盖；成功审计回滚、失败审计独立追加与“已提交状态动作不被覆盖”均标为 `[ ]`，不声称审计表完全无新增。

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 任务失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::validationFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unexpectedIsInternalErrorWithoutLeaks
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
- Assertion scope: HTTP 层分别断言 400/404/403/409/500 与对应 code、字段定位；`unexpectedIsInternalErrorWithoutLeaks` 断言无堆栈/异常类名，`forbiddenFamily`/`notFoundFamily` 断言两者可区分；服务层断言无权限与不存在可区分且不泄露任务内容。表格触发条件未由单一测试逐行覆盖。
- Coverage note: 错误族与 HTTP 映射已覆盖；表格逐行触发条件分散在任务、标签、关闭等场景，不能把本条单测外推为整表完整证明。

#### Scenario: 越界取值被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unknownEnumValueIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::wrongQueryParameterTypeIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sourceIsRelativeToTheViewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::statusWriteOutOfRangeIsValidationFailure
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::statusConstraintRejectsOutOfRange
  - [ ] pandora_server/src/com/pandora/server/tests/TaskContractMysqlTest.java::sourceIsNotStoredColumn
- Assertion scope: `unknownEnumValueIsValidationFailure` 发送的是审核决定枚举 `MAYBE`，只断言 400 与 `VALIDATION_FAILED`，不涉及状态/来源且不证明字段定位；`wrongQueryParameterTypeIsValidationFailure` 断言查询参数 `status=NOT_A_STATUS` 返回 400、`VALIDATION_FAILED` 且 `$.error.fields.status` 存在，是查询参数状态的有限证据；`sourceIsRelativeToTheViewer` 断言来源按查看者派生。写入状态越界、写入字段定位、来源不落列及任务/关联未写入均尚无断言。
- Coverage note: 枚举、查询参数与来源派生有有限证据；写入状态校验、状态数据库约束、来源不落列分别标为 `[ ]`。来源由读取上下文派生，不新增来源列，也不把 `statusConstraint...` 解释为来源约束。

#### Scenario: 无权限与不存在相区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::onlyCreatorCanTerminate
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
- Assertion scope: `onlyCreatorCanTerminate` 断言管理员不能终止员工创建的进行中任务，返回 `FORBIDDEN` 且任务仍为进行中；`forbiddenIsDistinctFromMissingAndLeaksNothing` 断言不存在与无权 code 不同且不泄露任务内容；`TaskApiTest` 的 notFound/forbidden 用例只覆盖详情读取的 HTTP 错误映射，不替代终止操作的权限断言。
- Coverage note: 终止权限由 `onlyCreatorCanTerminate` 覆盖，HTTP 错误族由详情读取用例覆盖；没有单一用例同时断言终止 HTTP 403 与文案不泄露，若需端到端逐项证明应新增用例。

#### Scenario: 已关闭任务的动作按权限与状态分别失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskKeepsForbiddenForUnauthorizedCallers
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::missingTaskIsNotFoundForClosedActions
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::closedTaskTagWriteKeepsRelations
- Assertion scope: 生命周期用例断言已关闭任务对编辑、重提、审核、终止与关联人变更的 403/404/409 区分；`historical...` 只断言已关闭任务标签写入返回 409 且 `editable=false`。标签写入的 403/404 分支、移除标签与失败后关系保持尚无断言。
- Coverage note: 生命周期错误分支已覆盖；标签 403/404、移除与关系保持标为 `[ ]`，不把 `editable=false` 外推为完整标签错误族证明。

#### Scenario: 待关闭任务的动作按状态失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationDeletionAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: `pendingClosureRejects...` 断言待关闭任务拒绝一般编辑、重提、终止、关联人替换、逻辑删除与重复申请；`approval...` 断言接受关闭申请后转为已关闭并记录完成时间；`rejection...` 断言驳回后恢复进行中且可再次申请；标签增删拒绝尚无断言。
- Coverage note: 待关闭编辑/关联/删除与关闭审核接受/驳回已覆盖；待关闭标签写入标为 `[ ]`。

#### Scenario: 并发审核只有一个成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::concurrentReviewHasOneWinnerAndPreservesDecision
- Assertion scope: 现有用例注入条件更新竞争，调用一次审核并断言返回 `STATE_CONFLICT`、任务仍为待审核；未发起两个真实并发审核，也未断言获胜决定被保留。
- Coverage note: 单请求条件更新失败已覆盖；双请求一成功一冲突及获胜决定保留标为 `[ ]`。

#### Scenario: 持久化失败不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::creationPersistenceFailureReturnsInternalError
- Assertion scope: 初始标签关系写入失败时 SQLite 真实事务回滚任务与标签关系；已关闭/非法变更失败后任务与关系不被改写；两者都没有断言创建持久化失败返回 `INTERNAL_ERROR`/HTTP 500。
- Coverage note: 标签关系回滚与失败变更回滚已覆盖；创建持久化失败的错误响应、通用任务/关联提交失败注入均标为 `[ ]`，不把回滚证据外推为错误映射证明。
