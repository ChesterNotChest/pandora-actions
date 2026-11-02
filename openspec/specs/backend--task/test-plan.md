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
