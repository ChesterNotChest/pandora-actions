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
- Assertion scope: 在现有夹具下只返回目标有效关联且查看者可见任务，状态过滤与分页/`total` 同源；helper 日期参数为空，未构造目标有效关联但查看者不可见任务，日期范围与排序未断言。
- Coverage note: 日期筛选、查看者不可见目标、排序稳定性仍为缺口，不能由本条外推。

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
- Assertion scope: 服务层对同时传参抛出 `VALIDATION_FAILED` 并定位字段；未发 HTTP 请求，也未断言任务查询不执行。
- Coverage note: HTTP 400 映射与“查询未执行”仍为缺口。

#### Scenario: 旧调用不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::existingListQueriesWithoutTargetRemainUnchanged
- Assertion scope: 控制器在无目标参数时把默认查询参数交给服务层，空分页 mock 原样返回；未验证既有状态/日期/权限/排序行为不变。
- Coverage note: 仅覆盖控制器参数传递；旧调用的完整回归、日期/排序/权限行为仍为缺口。

### Requirement: 目标人员任务的人员级授权

#### Scenario: 本人目标允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::selfTargetIsAllowed
- Assertion scope: 服务层对 target=自己返回成功结果，只含本人有效关联任务；未发 HTTP 请求，也未有 HTTP 200 断言。
- Coverage note: HTTP 200 映射仍为缺口。

#### Scenario: 管理员读取他人目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::adminTargetIsAllowedAndCountMatchesPage
- Assertion scope: 服务层允许管理员读取下属目标；只含目标有效关联任务，count/total 与 TaskViewScope 取页同源、分页稳定；未发 HTTP 请求。
- Coverage note: HTTP 200 映射仍为缺口。

#### Scenario: 除本人外的同级或更高职位人员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::peerOrHigherOtherTargetIsForbidden
- Assertion scope: 服务层对非管理员指定除本人外同级/更高目标抛出 `FORBIDDEN`；未发 HTTP 请求，人员目录可见性未单独断言。
- Coverage note: HTTP 403 映射与人员目录可见性仍为缺口。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 服务层对不存在或停用目标抛出 `NOT_FOUND`，不返回空集合；未发 HTTP 请求。
- Coverage note: HTTP 404 映射仍为缺口。

### Requirement: 目标员工月概览与任务计数

#### Scenario: 上级读取目标概览

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::supervisorReadsOverviewCountsAndAllowedProfileFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::omittedMonthUsesCurrentBusinessMonth
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewMysqlTest.java::countsTargetEffectiveAssociationsWithinViewerScopeAndMonth
- Assertion scope: 服务层返回姓名/电话/邮箱、month、completed/executable/applicable；计数只来自目标有效关联且查看者可见、截止日在该月的任务；不传 month 时固定业务时钟下按当前业务月查询；不返回 ratePercent；未发 HTTP 请求。
- Coverage note: HTTP 200 与响应序列化映射仍为缺口。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 服务层抛出 `NOT_FOUND`，不返回资料或计数；未发 HTTP 请求。
- Coverage note: HTTP 404 映射仍为缺口。

#### Scenario: 无权查看目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::unauthorizedTargetIsForbidden
- Assertion scope: 服务层在 `canViewPersonCalendar` 不通过时抛出 `FORBIDDEN`；未发 HTTP 请求，人员目录/资料可见性未单独断言。
- Coverage note: HTTP 403 映射与人员目录可见性仍为缺口。

#### Scenario: 非法月份

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetOverviewApiTest.java::invalidMonthIsValidationFailed
- Assertion scope: 服务层对非 `YYYY-MM` 抛出 `VALIDATION_FAILED` 并定位 `month`；未发 HTTP 请求，也未断言统计查询未执行。
- Coverage note: HTTP 400 映射与“不读取统计”仍为缺口。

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
- Assertion scope: 服务层返回对象包含姓名/电话/邮箱、month、completed/executable/applicable，并断言指定敏感字段不存在；未做完整字段白名单或 HTTP 序列化断言。
- Coverage note: 完整字段白名单与 HTTP 响应映射仍为缺口。

### Requirement: 任务详情提供审核资格投影

本段 `[X]` 只表示 locator 存在且断言已核对，不代表测试已运行或通过；结果留在测试日志/CI。

#### Scenario: 待审核任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligiblePendingReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailSerializesReviewEligibility
- Assertion scope: 待审核任务由当前组织范围内严格上级读取时 `reviewEligible=true`；详情 JSON 实际包含该字段。
- Coverage note: 组织范围真实 SQL 由 `OrganizationSubordinateSqliteTest` 覆盖 `canReview`，未直接断言详情投影字段；API 用例只验证序列化。

#### Scenario: 本人不能审核自己的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForCreator
- Assertion scope: 创建者读取自己的待审核任务 `reviewEligible=false`；同一用户直接审核仍返回 `FORBIDDEN`。

#### Scenario: 不可审核状态一律为 false

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForNonReviewableStates
- Assertion scope: 合格上级读取进行中、已驳回与已关闭任务时 `reviewEligible=false`；同一用例逐态读取三种状态。

#### Scenario: 待关闭任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligibleClosureReviewer
- Assertion scope: 员工申请关闭后，当前组织范围内严格上级读取待关闭详情 `reviewEligible=true`。

#### Scenario: 组织范围外或创建者同级更高不授予审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForAssociatedButDeniedReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForPeerOrHigherCreator
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment
- Assertion scope: 关联但组织范围被拒绝的查看者得到 false；创建者同级/更高的关联查看者得到 false；SQLite 用例分别证明团队长拒绝同部门其他团队、部门老总拒绝其他部门时 `canReview=false`。
- Coverage note: 服务层用受控替身模拟两种拒绝；SQLite 覆盖 `canReview` 的部门/团队边界，未直接构造投影字段的 SQLite 断言。

#### Scenario: 权限变化后实时重算

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::leadershipMembershipAndStatusChangesRevokeImmediately
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize
- Assertion scope: 首次读取为 true 后改变职位，再次读取同一任务得到 false；两个 SQLite 用例只断言 `subordinateIds` 随负责人、成员关系、团队/部门状态、部门关系失效与账号停用变化，不断言 `canReview` 或详情投影。
- Coverage note: 账号停用、负责人/成员关系变化的投影级重算尚未直接构造用例；此处明确区分“下级集合 / canReview / 详情投影”三层，不把前者宣称为后者。

#### Scenario: 投影不是审核授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityDoesNotBypassReviewAuthorization
- Assertion scope: 在 `reviewEligible=false` 的关联查看者上直接调用审核仍返回 `FORBIDDEN`，投影未改变写授权。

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

## 组织范围下级定义回归（2026-11-02）

下级定义以 `backend--role-permission` 为准；不再使用职位较低本身作为跨组织授权证据。生产组织查询与任务、日志及附属目标授权由 `OrganizationSubordinateSqliteTest` 覆盖本人负责团队/部门、同部门其他团队与跨部门拒绝、直属员工、多组织并集、组织/关系/账号失效及负责人变更；本人有效任务关联仍保留，不能据此获得审核权。具体测试方法、命令、执行结果和未完成的 MySQL 集成验证见 `docs/validation/department-tree-permissions-20261102.md`。历史通过记录不替代本次结果，SQLite 不证明 MySQL 方言或并发锁行为。

## 2026-11-03 编辑重审与任务业务异常补充映射

### Requirement: 任务状态

#### Scenario: 状态转换矩阵

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview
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
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 分别断言创建（员工/部门老总/团队长/顶级职位）进入待审核或进行中、待审核接受与驳回、驳回后重提进入待审核或进行中、进行中实际编辑在需要/不需要审核时的两种去向、关闭申请审核通过/驳回、待关闭拒绝编辑类动作与标签增删拒绝、已关闭拒绝后续动作（含已关闭标签写入 409）、无实际上级账号仍按职位判定。
- Coverage note: 未新增单一矩阵驱动测试；矩阵是合取合同。待关闭标签增删由 `toBeClosedTagWriteRejected` 覆盖；标签免审由 `tagEditOnNoReviewCreatorStaysInProgress` 覆盖；已关闭标签移除/关系保持、内容免审分支仍为部分覆盖或 `[ ]`；不声称所有转换行均已完整断言。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::onlyCreatorCanResubmit
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingRejectedTaskKeepsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitPreservesOriginalContentAndRelations
- Assertion scope: 现有用例断言同一任务 id、更新后的名称、待审核或进行中的去向，非创建者不能重提，一般编辑不改写已驳回状态；原文与关联关系保留没有显式断言，计划用例将断言原详情与关联不变。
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
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 内容或关联人实际变化后，需要审核的创建者进入待审核，免审创建者的关联人路径保持进行中；`tagEditOnNoReviewCreatorStaysInProgress` 断言免审创建者的标签编辑保持进行中；MySQL 用例断言返回状态与审计详情记录重审后的状态。
- Coverage note: 标签免审分支已覆盖；内容免审分支仍标为 `[ ]`；本条不把关联人/标签覆盖外推为内容免审覆盖。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 关联人集合实际变化后，需要审核的创建者回到待审核，免审创建者的关联人路径保持进行中；`editingTagsReopensReview` 断言任务标签新增和移除都回到待审核，重复增删保持进行中；`tagEditOnNoReviewCreatorStaysInProgress` 断言免审创建者标签编辑保持进行中。
- Coverage note: 关联人需审/免审与标签需审/免审均已覆盖；不再保留标签免审缺口。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: `pendingClosureRejects...` 断言待关闭任务拒绝一般编辑、重提、替换关联人、逻辑删除与重复申请；批准/驳回用例断言关闭审核仍可用；`toBeClosedTagWriteRejected` 断言标签增删返回 409、标签集合为空、状态仍待关闭，但未比较内容/关联人/完成时间或保留非空已有标签。
- Coverage note: 编辑、关联人、删除、审核与标签增删拒绝路径已覆盖；内容/关联人/完成时间不变与非空已有标签保留仍为缺口。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::taskClosedWhileWaitingForUserLockIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskRelationConcurrencyMysqlTest.java::replaceAssigneesAndTaskDeletionDoNotDeadlock
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::editSeesConcurrentlyTerminatedState
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::editReadsTaskUnderRowLock
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::contentEditAfterConcurrentApprovalReadsCurrentState
  - [ ] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editAfterConcurrentDeletionReturnsNotFound
- Assertion scope: 关联人路径断言等锁期间待审核变进行中后按当前状态成功重判、等锁期间关闭时返回 `STATE_CONFLICT` 且关系不变；内容路径断言锁读时已关闭的冲突，`editReadsTaskUnderRowLock` 断言内容编辑和重判都走锁定读取；删除并发用例只断言最终任务逻辑删除、无有效关联，不单独断言编辑读到的错误码。
- Coverage note: 关联人成功/冲突、删除并发清理、内容锁定读取已覆盖；内容成功分支与“删除后编辑返回 `NOT_FOUND` 且无半写”标为 `[ ]`；`replaceAssigneesAndTaskDeletionDoNotDeadlock` 只证明不死锁/关系清理，不是重判或错误码断言。`newActiveAssigneeAfterPreLockReadIsRejected` 与 `assigneeReplayComparesCurrentSetInsideTaskLock` 属于关联集合并发，已移到“关联人实际变化触发重判”。标签锁前状态变化映射在 `backend--tag-target` 下，标为 `[ ]`。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::closureRequiresCreatorAndIndependentStrictSuperior
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: `pendingClosureRejects...` 断言待关闭任务拒绝一般编辑、重提、终止、关联人替换、逻辑删除与重复申请；`approval...` 断言接受关闭申请后转为已关闭并记录完成时间；`rejection...` 断言驳回后恢复进行中且可再次申请；`closureRequiresCreator...` 断言关闭申请仅创建者可发起、创建者本人不能审核自己的申请，但未构造其他同级审核者；`toBeClosedTagWriteRejected` 断言待关闭任务标签增删均返回 409、标签集合为空、状态仍待关闭，但未比较内容/关联人/完成时间，也未验证非空已有标签保留。
- Coverage note: 待关闭编辑/关联/删除、标签增删拒绝与关闭审核接受/驳回已覆盖；标签请求前后的内容/关联人/完成时间保持及非空已有标签保留仍为缺口；严格职位边界未由 `closureRequiresCreator...` 单独证明。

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

### Requirement: 任务集合读取支持我的任务与事件类型过滤

#### Scenario: 我的任务只含我创建或我关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 内存假仓储与 SQLite 实际 JPQL 都返回我创建与我有效关联的并集，未关联我且非我创建的任务与失效关联不出现；SQLite 断言 total 与取页同源。

#### Scenario: 事件类型按查看者派生

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: PERSONAL 只含我创建的任务；COMPANY 在全部可见下含他人创建但未关联我的任务，在我的任务下只剩他人创建并关联我的任务；SQL 按 creatorId 派生，不新增存储列。

#### Scenario: 我的任务与事件类型组合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 两个条件的交集只含他人创建并关联我的任务，我创建但未关联我的任务被排除。

#### Scenario: 组合条件与总数同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 状态边界与我的任务取交集，total 等于同谓词条数；契约反射确认四条摘要查询的 value 与 countQuery 都含两个片段，关键词、日期、逻辑删除与排序键未变。

#### Scenario: 未知事件类型被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unknownEventTypeIsValidationFailure
- Assertion scope: eventType=TEAM 返回 400 与 VALIDATION_FAILED，错误字段含 eventType，服务层未被调用。

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsMineOnlyAndEventType
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listPassesKeywordAndRangeToService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 缺省 mineOnly=false、eventType=null 交服务层；既有 associatedOnly、关键词与日期仍原样转发，associatedUserId 与 associatedOnly 的冲突仍是带两个字段的 400；不传新参数时集合总数不变。
