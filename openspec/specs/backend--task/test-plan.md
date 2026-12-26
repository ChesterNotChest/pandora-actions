# backend--task Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
- Assertion scope: 其名称、创建者、所属部门、当前负责人、开始时间、结束时间、全天标记与状态均被记录，当前负责人等于创建者
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 完成时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
- Assertion scope: 其完成时间被记录为该任务从进行中转为已完成的时刻，驳回只恢复进行中且不记录完成时间
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务名称与详情按 UTF-16 单元限长

#### Scenario: 名称 200/201 边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::nameAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::nameUtf16Boundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
- Assertion scope: 创建 200 接受、201 返回 400 并定位 name；编辑与重提共用同一 200/201 上限，超限不进入服务层；代理对按 UTF-16 单元计数。

#### Scenario: 详情 20,000/20,001 边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::detailAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::detailUtf16Boundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
- Assertion scope: 创建 20,000 接受、20,001 返回 400 并定位 detail；编辑与重提共用同一上限；代理对按 UTF-16 单元计数。

#### Scenario: 按 UTF-16 单元而非码点计数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::nameUtf16Boundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::detailUtf16Boundary
- Assertion scope: 100 个 emoji（200 个 UTF-16 单元）按 200 接受；101 个（202 个单元）拒绝，不把代理对按单个码点少算。

#### Scenario: 三个写入入口一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::nameAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskTextLimitHttpTest.java::detailAsciiBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
- Assertion scope: 创建、一般编辑与驳回重提分别对超限名称/详情返回 400 并定位字段；编辑与重提在控制器校验前即失败，不出现某入口放宽。

### Requirement: 进度不由任务承载

#### Scenario: 任务无进度存储列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::任务表与实体没有来源、进度、优先级列，状态检查含五态
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::派生截止列存在，但不是创建/编辑/详情/摘要的接口字段
- Assertion scope: 实体字段、任务表列与详情/摘要响应都没有 progress/progressPercent 字段；进度只能由 status 表达。

### Requirement: 任务负责人申请验收进行中的任务

#### Scenario: 申请后审核通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 申请后审核驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 禁止越权或重复申请

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::closureRequiresCreatorAndCurrentReviewer
- Assertion scope: 越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据；当前审核人就是负责人时按自审规则处理
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 最高层创建者免审完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 直接 CLOSED、记录完成时间并发送自动完成结果；否则进入待验收；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 顺延后的负责人可申请验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingAcceptanceSuccessionFounderRejectsThenNewResponsibleEditsAndCloses
- Assertion scope: 新负责人按当前审核人规则进入待验收或自审完成，旧创建人不能以一个已失效的历史身份抢先或重复申请
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 完成率分子仅统计已完成任务

#### Scenario: 审核驳回不增加完成任务数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::rejectionDoesNotCountAsCompleted
- Assertion scope: 计划断言：该任务状态为已驳回，不增加完成率分子

#### Scenario: 完成率排除未进入执行的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::onlyPendingOrRejectedMeansNotApplicable
- Assertion scope: 计划断言：分母为零并显示暂无可统计任务，不将这些任务算作未完成

#### Scenario: 完成率按截止月份归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::tasksAreGroupedByEndTimeNotByCreatedTime
- Assertion scope: 计划断言：该任务计入本月分母，并按当前状态决定是否计入分子

#### Scenario: 不传月份取配置业务时区当前年月

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::defaultMonthIsTheCurrentCalendarMonth
- Assertion scope: 计划断言：统计月为配置业务时区的当前年月，统计范围仍是全公司

#### Scenario: 公司完成率跨创建者且不按可见范围收窄

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
- Assertion scope: 计划断言：公司完成率仍统计全部按本段状态口径纳入的任务，不按调用者可见范围、创建者或关联人收窄

#### Scenario: 历史月份仍是公司范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
- Assertion scope: 计划断言：返回该配置业务时区自然月的全公司聚合，不因月份或调用者改变范围

#### Scenario: 公司聚合与个人 AI 任务统计相互独立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：公司接口统计全公司，个人 AI 页只统计本人有效关联且可查看任务；两者不互相替代，也不新增个人接口

#### Scenario: 非法月份被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::malformedMonthIsValidationFailure
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明 `month`，不返回统计结果

### Requirement: 任务具有 UTC 起止时刻

#### Scenario: 起止时刻保持同一瞬时

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::leavesNormalTasksUntouched
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::successUsesUnifiedEnvelope
- Assertion scope: 非全天任务提交 09:00+08 后读回 01:00Z，表示同一瞬时；接口输出 UTC Z 毫秒。

#### Scenario: 完成时间按 UTC 记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
  - [X] pandora_server/src/com/pandora/server/tests/shared/TimeStorageMysqlTest.java::taskInstantStoresUtcMillis
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEffectiveEndTimeMigrationMysqlTest.java::backfillsEffectiveEndTime
- Assertion scope: 关闭通过时完成时间取服务端时钟的 Instant；MySQL 任务时刻按 UTC 毫秒落库；派生截止列回填同样按 UTC。

#### Scenario: 业务日与时区分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMonthBoundaryTest.java::octoberBoundaryUsesBusinessOffset
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCompletionRateTest.java::tasksAreGroupedByEndTimeNotByCreatedTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::spansEveryBusinessDay
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::createsAllDayTaskKeepingRawInstants
- Assertion scope: 业务日 10-24 的全天任务读回 UTC 10-23T16:00Z–10-24T15:59:59.999Z，说明业务日归属按 +08:00、时刻仍以 UTC 表示；跨日任务覆盖每个业务日；月度归属按业务时区边界。

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::statusBoundaryDecidesTheSetBeforeSorting
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：先得到该集合再排序，待审核、已驳回及归档任务不因排序需要被纳入该集合
- Coverage note: rangeStatusAndPaginationShareOneSet 直接覆盖 IN_PROGRESS/CLOSED 闭集分页与状态过滤；statusBoundaryDecidesTheSetBeforeSorting 覆盖待审核不因排序被纳入；archivedCollectionFilters... 覆盖归档排除。缺少的是 REJECTED 状态在排序/集合中的直接观察，不再要求单一聚合 locator。

#### Scenario: 日历范围只返回相交任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::allDayTasksMatchTheirBusinessDay
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listRangeUsesClosedIntersection
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：返回与该区间有任意时间交集、当前用户为有效负责人/关联人或命中部门组织锚点的可见未归档任务，完全落在区间外或已归档的任务不进入分页与总数
- Coverage note: allDayTasksMatchTheirBusinessDay 只构造区间内 IN_PROGRESS 的全天/普通任务；listRangeUsesClosedIntersection 已覆盖闭区间相交、区间外任务排除及 total=3；archivedCollectionFilters... 覆盖归档排除。剩余未观察的是权限锚点/人员/组织可见范围，不要求另造聚合测试。

#### Scenario: 关键字过滤后分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
- Assertion scope: 计划断言：名称或详情包含关键字的可见未归档任务进入结果，分页总数与过滤后的集合一致

#### Scenario: 进行中先于已完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::inProgressSortsBeforeClosed
- Assertion scope: 计划断言：进行中任务排在已完成任务之前，不因已完成任务截止时间更近而反转

#### Scenario: 截止时间与创建时间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::ordersByEffectiveDeadlineAcrossPages
- Assertion scope: 计划断言：结束时间较早者在前；结束时间相同时创建时间较新者在前

#### Scenario: 混合全天与普通任务按对外截止排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::ordersByEffectiveDeadlineAcrossPages
- Assertion scope: 计划断言：普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致，归档任务不参与排序

#### Scenario: 同日全天任务的有效截止相同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
- Assertion scope: 计划断言：视为同一有效截止，按创建时间新者先、再按 id 兜底

#### Scenario: 稳定兜底

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
- Assertion scope: 计划断言：按任务 id 得到确定顺序，两次查询结果一致

#### Scenario: 排序不使用优先级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
- Assertion scope: 计划断言：其中没有优先级，任务也不因任何优先级取值改变次序

### Requirement: 对外截止时刻是写入时物化的排序键

#### Scenario: 派生列按业务时区物化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::derivedDeadlineIsMaterializedForCreateAndEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEffectiveEndTimeMigrationMysqlTest.java::backfillsEffectiveEndTime
- Assertion scope: 创建/编辑全天任务时派生列写为结束业务日末的 UTC 瞬时（15:59:59.999Z），原始 end_time 保持提交值；普通任务派生列等于 end_time。

#### Scenario: 存量回填与运行时同口径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskEffectiveEndTimeMigrationMysqlTest.java::backfillsEffectiveEndTime
- Assertion scope: V36 回填值与 BusinessTime.effectiveEnd 一致；同一 end_time 的存量与新建任务得到同一排序键，且不留下 8 小时偏移。

#### Scenario: 派生列不进入接口契约

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::effectiveEndTimeIsNotPartOfApiRequestsOrResponses
- Assertion scope: 创建/编辑请求与详情/摘要响应都没有 effectiveEndTime 记录分量；实体保留物化列，调用方不能覆盖排序或未过期判定。

### Requirement: 任务集合读取支持关键词过滤

#### Scenario: 关键词跨名称与详情 OR

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
- Assertion scope: 同一关键词对名称/详情/有效关联人姓名或账号做 OR；大小写不敏感、trim 后生效；同一任务多字段命中只计一次。

#### Scenario: 空关键词不搜索

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listBlankKeywordDoesNotFilter
- Assertion scope: 纯空白关键词等价于不搜索，其它过滤条件照常生效。

#### Scenario: 百分号与下划线按字面量

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listKeywordTreatsPercentAndUnderscoreLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskKeywordMatcherTest.java::shortSymbolsEmptyAndPhoneTyposDoNotBecomeBroadMatches
- Assertion scope: % 与 _ 只命中真实包含该字符的任务，不作为通配符；单字符符号不扩展为人员模糊匹配。

#### Scenario: 不搜索创建人姓名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listKeywordDoesNotSearchCreatorName
- Assertion scope: 以创建人姓名搜索返回 0；创建人身份本身不成为搜索字段。

#### Scenario: 关联人命中仍须符合权限与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listKeywordStillHonorsViewScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
- Assertion scope: 关联人姓名/账号命中仍受查看范围、状态与日期过滤；失效关联、停用账号不参与；total 与分页同源。

### Requirement: 任务集合读取支持时刻交集

#### Scenario: 时刻闭区间交集

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listRangeUsesClosedIntersection
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskRepositoryQueryContractTest.java::associatedOnlyFilterNarrowsVisibilityInSql
- Assertion scope: 任务开始不晚于 rangeEnd 且结束不早于 rangeStart 才进入集合，边界相等算相交；JPQL 与 SQLite 执行使用同一谓词。

#### Scenario: 日期参数成对且顺序合法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listRejectsInvalidRangeParameters
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::malformedRangeStartIsValidationFailure
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::queryNanosTextIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::queryOffsetOutOfRangeIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::rangeWithoutOffsetIsValidationFailure
- Assertion scope: 只给一端、格式非法、缺 offset、超毫秒精度或 start>end 都返回 400 并定位 rangeStart/rangeEnd，不读取集合。

#### Scenario: 全天任务按业务日相交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::allDayTasksMatchTheirBusinessDay
- Assertion scope: 同日 18:00–09:00 的全天任务在中午单点查询仍命中且 total=1；按归整后的业务日覆盖整天，不因原始时分倒挂漏查。

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd
- Assertion scope: 计划断言：只有同时满足查看范围、状态边界、关键词与日期交集的任务进入集合

#### Scenario: total 与分页同一集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
- Assertion scope: 计划断言：各页来自同一过滤后集合，`total` 是该集合总数，跨页不重不漏

### Requirement: 有有效部门归属的成员可创建任务

#### Scenario: 普通员工创建任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::createRequiresEffectiveDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeCreationEntersPendingReview
- Assertion scope: 计划断言：服务端取创建者当前部门；提交不同部门时整单返回 `VALIDATION_FAILED(departmentId)`；合法创建时负责人取创建者，按当前审核人进入待审核或即时进行中，有效关联人可按查看权限看到真实状态

#### Scenario: 最高层创建任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legalDepartmentCreateReachesService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：任务所属部门为该选择值并固定、负责人为创建者；省略、显式 null 或指向归档/不存在部门时返回 `VALIDATION_FAILED(departmentId)`；按当前审核人解析处理，解析为本人时即时自审通过

#### Scenario: 无部门普通人员不能创建

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：一律返回 `VALIDATION_FAILED(departmentId)`，不创建任务或关联、不发起审核或通知；客户端指定部门不能补足本人部门资格，也不使用创始人/管理员的选择路径

#### Scenario: 普通创建人伪造部门被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::createRequiresEffectiveDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(departmentId)`，不写任务；部门不能由客户端自由选择

#### Scenario: 负责人字段不可提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legalDepartmentCreateReachesService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：整单按非法字段拒绝，负责人只能初始化为创建者

### Requirement: 上级可向下级无条件派发任务

#### Scenario: 上级派发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::superiorDispatchIsVisibleToSubordinate
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::rootDispatchUsesExplicitDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
- Assertion scope: 计划断言：保存下级为显式关联人且不需要下级确认；任务按上级当前有效部门固定、负责人为上级，按当前审核人解析判定去向，不因派发自动通过，下级也不因此取得编辑权

#### Scenario: 顶层用户显式选择部门派发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::rootDispatchUsesExplicitDepartment
- Assertion scope: 计划断言：创建任务所属部门为 D 且固定，创建人及初始负责人为实际派发人，下级只建立显式关联；不读取顶层用户的空部门充当任务归属，审核与通知沿用当前规则

#### Scenario: 无部门顶层用户拒绝空部门请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::rootCreateAndDispatchRejectMissingOrNullDepartment
- Assertion scope: 计划断言：返回 VALIDATION_FAILED(departmentId)，整单不写任务、关联、版本、审核轮次或通知，不从下级部门、旧任务、历史关联或默认部门推导

#### Scenario: 无部门员工不能用显式部门绕过资格

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：仍返回 VALIDATION_FAILED(departmentId)，不创建任务、不写关联或通知；普通人员不能使用顶层用户的显式选部门路径，须先取得有效部门归属

### Requirement: 任务审核人按当前任务负责人与组织事实解析

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview
- Assertion scope: 部门老总、团队长与员工创建任务均保存为 `PENDING_REVIEW`，不因职位较高而免审；响应 `notice` 不再按实际审核人数量生成。
- Coverage note: 顶级职位的免审路径见下一条。

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 管理员与创始人创建直接进入 `IN_PROGRESS`；管理员创建持久化一条操作者为实际管理员的 `TASK_REVIEW_APPROVED`，不产生 `TASK_REVIEW_REQUESTED`；后续编辑才进入待审核并由创始人审核。
- Coverage note: 未单独删除创始人账号验证“管理员创建不依赖是否存在创始人”；现有断言已证明管理员创建直接进行中且无审核请求。

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 团队负责人空缺时回退部门负责人，部门负责人本人被排除后回退创始人；移除实际账号后仍按结构槽解析；不自动通过，不生成“缺少审核人”提示。

#### Scenario: 审核范围不可配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::reviewPolicyTypeIsRetired
- Assertion scope: 旧 `TaskReviewPolicy` 源文件不存在且生产/测试源码无引用；`application.yml` 不出现 `review` 加 `start/level/layer` 的审核起始层配置。
- Coverage note: 该检查针对源码与部署配置；运行期动态覆盖入口未另设 API 检查。

#### Scenario: 当前负责人是普通团队成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 团队成员由所属团队有效负责人审核；团队负责人空缺或离职时回退部门负责人，不选同部门其他团队负责人。
- Coverage note: 部门负责人也空缺时回退创始人的同一条链路未在该用例直接构造；部门直属成员的“负责人空缺回退创始人”在 `teamDeptFounderFallback` 中另有断言。

#### Scenario: 当前负责人是部门直属成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentHeadDepartureOnDirectEmployeeTaskMovesToFounderThenNewHead
- Assertion scope: 部门直属成员由部门负责人审核，不虚构团队负责人；部门负责人空缺或离职时由创始人审核，同一开放请求在补任新负责人后转交且任务状态、负责人和轮次不变。

#### Scenario: 当前负责人是部门负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 部门负责人本人不作为自己的上级，审核人回退创始人；任务保持待审核，不自动通过。

#### Scenario: 当前负责人是创始人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 创始人兜底为本人并允许自审；管理员负责人仍解析到创始人审核；创始人创建进入进行中。

#### Scenario: 同部门换团队后审核人变化但负责人不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
- Assertion scope: 同部门换团队后负责人、创建人、任务部门、状态和通知轮次不变；旧团队负责人被拒绝，新团队负责人可读取并处理同一开放请求；历史结果与评论收件关系不重建。

#### Scenario: 离职顺延后创始人审核部门负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 员工离职后任务负责人顺延部门老总，任务仍待审核；旧团队长失权，创始人取得同一开放请求并实际审核；状态不自动通过，只追加一条顺延版本。
- Coverage note: 由部门负责人兜底为任务负责人后由创始人审核；未构造部门负责人之上还有更近负责人的分支。

#### Scenario: 旧审核人不能继续审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCurrentFactsMysqlTest.java::oldTeamLeaderCannotApproveAfterCommittedHrChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::oldTeamLeadCannotReviewClosureAfterTeamMove
- Assertion scope: 真实 MySQL 当前事实下旧团队长审核返回 `FORBIDDEN`，任务状态、负责人、关联、标签与通知均不变且不追加版本；历史创建人/普通关联/全局身份同样不能审核待审或待验收任务，失败后详情与关联行保持一致。

### Requirement: 上级审核是有状态约束的独立动作

#### Scenario: 上级通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::acceptMovesPendingToInProgress
- Assertion scope: 计划断言：任务原子转为进行中，已有任务—用户关系保持不变

#### Scenario: 上级驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
- Assertion scope: 计划断言：任务原子转为已驳回，原文及关联保留，不把驳回记录为完成

#### Scenario: 并发通过与驳回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
- Assertion scope: 计划断言：仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定

#### Scenario: 一般编辑不能代替审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::editingCannotBypassReview
- Assertion scope: 计划断言：拒绝该状态变更；仅当其本人就是当前审核人时按自审通过处理，不以一般编辑权限绕过审核

#### Scenario: 没有实际上级账号不改变审核状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 计划断言：由创始人兜底审核，任务仍进入或保持待审核，不自动通过、不降级为无审核流程

#### Scenario: 已完成任务不能被审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
- Assertion scope: 计划断言：拒绝该状态转换，任务保持已完成且内容与关联关系不变

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 任务失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::creationPersistenceFailureReturnsInternalError
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果
- Coverage note: HTTP creationPersistenceFailure 只验证 500 映射；真实 createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject 覆盖 Service.create 后段失败时 task/task_user/tag_target/task_version/audit 全回滚，并验证 task 非空负责人/部门与外键约束；其他变更入口不声称由同一方法全覆盖。

#### Scenario: 越界取值被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::validationFamily
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，任务与关联不被写入

#### Scenario: 无权限与不存在相区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
- Assertion scope: 计划断言：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且无权限文案不透露任务内容

#### Scenario: 已完成任务的动作按权限与状态分别失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteKeepsRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict
- Assertion scope: 计划断言：分别返回 `FORBIDDEN`、`NOT_FOUND`、`STATE_CONFLICT`，状态冲突时任务、关系与标签保持不变

#### Scenario: 待验收任务的动作按状态失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联、标签与状态保持不变；关闭审核接受/驳回仍可用

#### Scenario: 并发审核只有一个成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
- Assertion scope: 计划断言：一个请求成功转换，另一个返回 `STATE_CONFLICT`，已完成的决定不被覆盖

#### Scenario: 持久化失败不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::creationPersistenceFailureReturnsInternalError
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR`，整体回滚，不留下无关联、无负责人或通知半写任务，也不把失败伪装成成功
- Coverage note: HTTP creationPersistenceFailure 只验证 500 映射；真实 createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject 覆盖 Service.create 后段失败时 task/task_user/tag_target/task_version/audit 全回滚，并验证 task 非空负责人/部门与外键约束；其他变更入口不声称由同一方法全覆盖。

#### Scenario: 负责人非法由数据约束或冲突拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject
- Assertion scope: 计划断言：返回明确校验/冲突且不写入半套；已完成或归档任务保留存在但已失效的负责人属于合法历史事实，读取不修复

### Requirement: 任务进度以状态表达

#### Scenario: 进度按状态呈现

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::effectiveEndTimeIsNotPartOfApiRequestsOrResponses
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::acceptMovesPendingToInProgress
- Assertion scope: 详情/摘要只返回真实 status，不含 progress/progressPercent；接受待审核任务后返回进行中，不把它伪装成完成。
- Coverage note: 后端不生成进度百分比；进度区域的文字呈现属于前端展示层，本条只核对后端状态与响应形状；具体状态转换由“任务状态”场景覆盖。

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
- Assertion scope: 计划断言：返回任务 A 和任务 B；不返回仅由本人历史创建但未关联、负责人已顺延的任务

#### Scenario: 关联关系失效后不再出现

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
- Assertion scope: 计划断言：该任务不再进入集合，集合总数与分页同步减少；负责人身份若仍有效只按不传该参数的查看锚点决定是否可见

#### Scenario: 与状态过滤同时生效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：只有我有效关联、且状态为进行中或已完成的任务进入集合，待审核与已驳回即使存在有效关联也不出现

#### Scenario: 不传参数时行为不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::listDefaultsMineOnly
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::listDefaultsAssociatedOnlyToFalse
- Assertion scope: 计划断言：集合按当前查看锚点与权限范围返回，不因本参数新增收窄，也不恢复历史创建人可见旧口径

### Requirement: 关联人扩展关键词匹配

#### Scenario: 扩展匹配不改变授权分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskKeywordMatcherTest.java::matchesLiteralPinyinInitialsAndPhone
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskKeywordMatcherTest.java::acceptsOneCodePointInsertionDeletionOrReplacementInNameAndAccount
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskKeywordMatcherTest.java::shortSymbolsEmptyAndPhoneTyposDoNotBecomeBroadMatches
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskKeywordMatcherTest.java::matchesPolyphonicReadingsAndInitialsWithoutCombinatorialExpansion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/integration/LiteralKeywordMysqlTest.java::expandedAssigneeKeywordsPreserveAuthorizationAndPaginationOnMysql
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineFragment
- Assertion scope: 全拼、首字母、无声调多音字、姓名插入/替换及账号插入/删除/替换、电话字面匹配通过；单字仍按字面命中，`%`、`_`、空串、电话错字不扩展匹配；MySQL 用例在管理员/外部人员两种身份下断言授权交集、状态/日期交集、total/分页、失效关联与停用账号；SQLite 用例在 `unrestricted=true` 夹具下只证明状态/日期交集与分页一致，不证明授权交集；`keywordMatchesActiveAssignees` 证明失效关联/停用账号不参与；四条摘要 JPQL（含人员查询）的 value/countQuery 含关键词、日期、逻辑删除、我的任务片段与排序，但该契约用例未断言 creator/associated 可见范围。
- Coverage note: `LiteralKeywordMysqlTest` 受 `PANDORA_MYSQL_TEST=true` 条件启用；其授权证据来自管理员可见、外部人员 0 结果。姓名删除组合未单列（现有用例覆盖姓名插入/替换与账号插入/删除/替换）。

### Requirement: 全天任务以业务日覆盖

#### Scenario: 创建全天任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::createsAllDayTaskKeepingRawInstants
- Assertion scope: all_day=true 与原始时刻照常落库；响应 allDay=true，开始为业务日 00:00、结束为业务日 23:59:59.999（UTC 16:00/15:59:59.999Z）。

#### Scenario: 跨日全天任务覆盖每一天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::spansEveryBusinessDay
- Assertion scope: 开始日 10-24、结束日 10-26 的全天任务读回覆盖三天，开始为 10-23T16:00Z、结束为 10-26T15:59:59.999Z。

#### Scenario: 全天任务覆盖整个查询区间

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::allDaySpanningWholeQuerySharesFilterCountAndPagination
- Assertion scope: 原始开始早于查询起点且原始结束晚于查询终点的两条全天任务均命中；窗口前后、错误状态和归档部门任务排除。每页一条、末页空集合的 total 均为 2，顺序和末页标记一致。

#### Scenario: 编辑不传 allDay 保持原值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::editKeepsAllDayUnlessExplicitlyCleared
- Assertion scope: 编辑请求 allDay=null 时保持 all_day=true，读取仍覆盖整日；显式 false 才取消。

#### Scenario: 只改文本不覆盖库内原始时分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::editingTextOnlyKeepsRawInstants
- Assertion scope: 只改名称并把详情返回的整日边界回传时，库内仍保留 06:30Z–07:30Z 原始时分。

#### Scenario: 只改日期时沿用隐藏时分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::editingDateKeepsStoredMinutes
- Assertion scope: 日期改到 10-26 后，库内写为业务 10-26 的 14:30–15:30，时分不变。

#### Scenario: 全天任务编辑保留秒和毫秒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::allDayDateEditPreservesMillisecondsAndRejectsMicros
- Assertion scope: 全天任务改日期保留 14:30:25.123/15:30:45.987 的秒与毫秒；读取仍按业务日边界归整。

#### Scenario: 全天任务拒绝超过毫秒精度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::allDayDateEditPreservesMillisecondsAndRejectsMicros
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::allDayMicroPrecisionRejectedOnCreateAndResubmit
- Assertion scope: 创建、编辑与重提全天任务时 startTime 含非零微秒都返回 VALIDATION_FAILED 并定位 startTime；创建不留下任务，重提失败后任务仍为已驳回。

#### Scenario: 全天任务同日不同时分合法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::validatesAllDayRangesByBusinessDay
- Assertion scope: 同日 18:00–09:00 的全天任务创建成功，读取按整日归整；不按原始时分判逆序。

#### Scenario: 结束日早于开始日被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::validatesAllDayRangesByBusinessDay
- Assertion scope: 开始日 10-25、结束日 10-24 返回 VALIDATION_FAILED 并定位 endTime，不写入任务。

#### Scenario: 非全天任务原样返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskAllDayTest.java::leavesNormalTasksUntouched
- Assertion scope: 非全天任务 09:00–10:00 读回 01:00Z–02:00Z，与提交瞬时一致，不归整到整日。

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：只返回员工A有效关联且查看者本来可见的任务，分页与 total 同源，状态、时间与排序口径不变

#### Scenario: 未关联的任务不混入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：只返回后者，不因目标人员是创建人而纳入前者

#### Scenario: 目标人员无任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：返回成功的空分页与 `total=0`，不返回他人任务补齐

#### Scenario: 参数冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，不读取任务集合

#### Scenario: 旧调用不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::existingListQueriesWithoutTargetRemainUnchanged
- Assertion scope: 计划断言：既有 `associatedOnly`、权限范围、状态、日期、排序和分页行为保持不变

### Requirement: 目标人员任务的人员级授权

#### Scenario: 本人目标允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonApiTest.java::selfTargetIsAllowed
- Assertion scope: 服务层对 target=自己返回成功结果，只含本人有效关联任务；未发 HTTP 请求，也未有 HTTP 200 断言。
- Coverage note: HTTP 200 映射仍为缺口。

#### Scenario: 管理员读取他人目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonMysqlTest.java::adminTargetIsAllowedAndCountMatchesPage
- Assertion scope: 服务层允许管理员读取下属目标；只含目标有效关联任务，count/total 与 TaskViewScope 取页同源、分页稳定；未发 HTTP 请求。
- Coverage note: HTTP 200 映射仍为缺口。

#### Scenario: 除本人外的同级或更高职位人员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonApiTest.java::peerOrHigherOtherTargetIsForbidden
- Assertion scope: 服务层对非管理员指定除本人外同级/更高目标抛出 `FORBIDDEN`；未发 HTTP 请求，人员目录可见性未单独断言。
- Coverage note: HTTP 403 映射与人员目录可见性仍为缺口。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetPersonApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 服务层对不存在或停用目标抛出 `NOT_FOUND`，不返回空集合；未发 HTTP 请求。
- Coverage note: HTTP 404 映射仍为缺口。

### Requirement: 目标员工月概览与任务计数

#### Scenario: 上级读取目标概览

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::supervisorReadsOverviewCountsAndAllowedProfileFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::omittedMonthUsesCurrentBusinessMonth
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewMysqlTest.java::countsTargetEffectiveAssociationsWithinViewerScopeAndMonth
- Assertion scope: 服务层返回姓名/电话/邮箱、month、completed/executable/applicable；计数只来自目标有效关联且查看者可见、截止日在该月的任务；不传 month 时固定业务时钟下按当前业务月查询；不返回 ratePercent；未发 HTTP 请求。
- Coverage note: HTTP 200 与响应序列化映射仍为缺口。

#### Scenario: 目标不存在或停用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::missingOrDisabledTargetIsNotFound
- Assertion scope: 服务层抛出 `NOT_FOUND`，不返回资料或计数；未发 HTTP 请求。
- Coverage note: HTTP 404 映射仍为缺口。

#### Scenario: 无权查看目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::unauthorizedTargetIsForbidden
- Assertion scope: 服务层在 `canViewPersonCalendar` 不通过时抛出 `FORBIDDEN`；未发 HTTP 请求，人员目录/资料可见性未单独断言。
- Coverage note: HTTP 403 映射与人员目录可见性仍为缺口。

#### Scenario: 非法月份

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::invalidMonthIsValidationFailed
- Assertion scope: 服务层对非 `YYYY-MM` 抛出 `VALIDATION_FAILED` 并定位 `month`；未发 HTTP 请求，也未断言统计查询未执行。
- Coverage note: HTTP 400 映射与“不读取统计”仍为缺口。

#### Scenario: 计数口径与目标关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewMysqlTest.java::countsOnlyTargetEffectiveAssociationsWithinViewerScope
- Assertion scope: 同月已完成/进行中/待审核/已驳回/仅他人关联夹具；completed 只计已完成，executable 只计进行中+已完成，待审核/已驳回/未关联目标不进入。

#### Scenario: 零分母与最小响应

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::zeroDenominatorAndNoRatePercent
- Assertion scope: completed=0、executable=0、applicable=false；不返回 0% 或 ratePercent。

#### Scenario: 响应字段最小化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskTargetOverviewApiTest.java::responseOnlyAllowedFieldsNoIdCardBirthdayMbti
- Assertion scope: 服务层返回对象包含姓名/电话/邮箱、month、completed/executable/applicable，并断言指定敏感字段不存在；未做完整字段白名单或 HTTP 序列化断言。
- Coverage note: 完整字段白名单与 HTTP 响应映射仍为缺口。

### Requirement: 创建任务可原子写入初始标签

#### Scenario: 选中已有标签随创建保存并保序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::initialTagOrderDeterminesFirstTagColor
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
- Assertion scope: 创建响应与读取按 B、A 返回标签；首个标签颜色由 B 决定；任务与两条 tag_target 同时存在，选择顺序持久化。

#### Scenario: 重复标识去重且保持首次出现顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
- Assertion scope: 输入 [B,A,B] 只建立 B、A 两条关系，顺序为 B、A；重复标识不报错、不重排。

#### Scenario: 未选标签不建立关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::omittedOrEmptyInitialTagsWriteNoRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagMysqlTest.java::omittedInitialTagsCreatesTaskWithoutRelations
- Assertion scope: 省略或空数组时任务按既有规则创建成功，不建立 tag_target，也不读取/创建标签定义。

#### Scenario: 未知或停用标签整体失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::nonPositiveInitialTagFailsBeforeTaskWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask
- Assertion scope: 不存在、停用或非正整数的 initialTagIds 返回 VALIDATION_FAILED 并定位 initialTagIds；任务与标记关系都不写入。

#### Scenario: 创建权限不因初始标签放宽

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission
- Assertion scope: 无任务创建权限时即使携带有效 initialTagIds 仍返回 FORBIDDEN；不创建任务/关系，标签目录可读不替代创建授权。

#### Scenario: 标签写入失败不留半写任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget
- Assertion scope: 标记关系持久化失败时整次创建回滚：任务行与 tag_target 都不留下，客户端得到真实失败而不是成功。

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::detailSerializesReviewEligibility
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
- Assertion scope: 计划断言：`reviewEligible` 为 true，且不需要客户端扫描部门、团队或成员目录

#### Scenario: 本人不能审核自己的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::reviewEligibilityFalseForCreator
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::uniqueCurrentReviewerAndSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 计划断言：`reviewEligible` 为 false；若创始人兜底或负责人本人就是审核人，则为 true 并允许自审

#### Scenario: 不可审核状态一律为 false

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::reviewEligibilityFalseForNonReviewableStates
- Assertion scope: 计划断言：`reviewEligible` 为 false，不因职位、历史审核关系或负责人身份放行；归档任务不通过普通 getter 返回

#### Scenario: 待验收任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::reviewEligibilityTrueForEligibleClosureReviewer
- Assertion scope: 计划断言：`reviewEligible` 为 true

#### Scenario: 组织范围外或创建者同级更高不授予审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::reviewEligibilityFalseForPeerOrHigherCreator
- Assertion scope: 计划断言：`reviewEligible` 为 false，投影不扩大审核范围

#### Scenario: 权限变化后实时重算

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::detailSerializesReviewEligibility
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
- Assertion scope: 计划断言：在独立组织/人事写命令已修正事实后，`reviewEligible` 只读重算并反映最新结果，不复用旧响应或组织缓存；查询本身不写库、不触发顺延，负责人非法时安全 false/明确错误

#### Scenario: 投影不是审核授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::detailSerializesReviewEligibility
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
- Assertion scope: 计划断言：服务端仍按当前唯一审核人拒绝，投影不改变实际授权，也不授予任务查看权

### Requirement: 任务审核流转原子产生通知事件

#### Scenario: 六种业务事件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
- Assertion scope: 计划断言：生成下表对应事件并按通知规格确定当前收件人；自审通过使用审核通过结果，同次初始或新增关联可独立产生关联通知，不另发内容更新
- Coverage note: C 已接入 B 的当前审核人和真实通知发布链；以上方法按各自断言范围覆盖事件、自审、无变化或人事修正边界。执行记录留在 review.md。

#### Scenario: 失败和无变化不产生通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::conflictingStateDoesNotLeaveNotification
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::alreadyPendingDoesNotReplaceExistingNotificationRound
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
- Assertion scope: 计划断言：不留下新通知、收件关系或虚假处理记录；合法新增关联按查看型事件规则单独通知，不能误生成审核请求
- Coverage note: C 已接入 B 的当前审核人和真实通知发布链；以上方法按各自断言范围覆盖事件、自审、无变化或人事修正边界。执行记录留在 review.md。

#### Scenario: 顺延与人事变化不自动通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::taskLevelRefreshRebuildsOnlyOpenRequestRelations
- Assertion scope: 计划断言：不产生审核通过/驳回或验收完成事件，不新建轮次，只刷新现有请求的当前收件资格
- Coverage note: C 已接入 B 的当前审核人和真实通知发布链；以上方法按各自断言范围覆盖事件、自审、无变化或人事修正边界。执行记录留在 review.md。

### Requirement: 每轮请求独立且全部入口处理统一结案

#### Scenario: 驳回后重新提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::conditionalUpdateLossIsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 计划断言：新建一轮审核请求并按当前唯一审核人投递，旧请求保留原处理人、结果和所有人的独立读态，不重复激活旧收件关系
- Coverage note: 当前映射同时包含 B 动作边界与 C 的真实通知回归；旧轮次、读态和共享处理快照按所列方法核对，执行结果留在 review.md。

#### Scenario: 从普通详情处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::conditionalUpdateLossIsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead
- Assertion scope: 计划断言：同一轮请求通知统一显示已处理，实际处理人据实记录，不遗漏结果通知
- Coverage note: 当前映射同时包含 B 动作边界与 C 的真实通知回归；旧轮次、读态和共享处理快照按所列方法核对，执行结果留在 review.md。

#### Scenario: 无历史请求记录的存量任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::conditionalUpdateLossIsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::manualReviewWithoutRequestKeepsProcessorMetadata
- Assertion scope: 计划断言：按当前相关性发送结果通知，允许没有关联请求通知；不补造历史请求或给新负责人补发旧事件
- Coverage note: 当前映射同时包含 B 动作边界与 C 的真实通知回归；旧轮次、读态和共享处理快照按所列方法核对，执行结果留在 review.md。

### Requirement: 通知来源处理必须匹配当前开放轮次

#### Scenario: 两名收件人同时处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::opposingConcurrentDecisionsHaveOneWinnerAndOneResult
- Assertion scope: 同轮相反处理只有一个成功，任务/共享结果一致且仅一份结果事件。

#### Scenario: 旧链接不能审核新请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::oldRoundCannotBecomeValidWhenTaskIsPendingAgain
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::rejectResubmitAndCloseCyclesKeepDistinctSharedRequests
- Assertion scope: 新轮次不接受旧令牌，旧请求保留历史处理状态。

### Requirement: 查看型任务变化不替代审核状态机

#### Scenario: 审核期间新增关联或评论

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::taskCommentPersistsRecipientsWithoutChangingOpenRequest
- Assertion scope: 待审核任务新增关联或评论分别投递查看型通知，原活动请求保持不变；重复关联不重发，新增关联者能按当前权限查看目标。

#### Scenario: 沿用 dev 的关联人及标签实际重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::mergedAssigneeAndTagEditsPublishNewRequestsOnlyForRealReopen
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::alreadyPendingDoesNotReplaceExistingNotificationRound
- Assertion scope: 关联和标签实际重审各产生新请求，合法审核人可处理；无变化和已待审核不重复建立请求，不发布内容更新。

### Requirement: 创建任务请求必须包含关联人

#### Scenario: 缺省关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::创建任务必须至少一个关联人：缺省与空数组都 400，且不进入服务层
- Assertion scope: 缺省 `assigneeUserIds` 返回 400 `VALIDATION_FAILED`，`error.fields.assigneeUserIds` 为「请至少选择一个关联人」，`verifyNoInteractions(taskService)` 证明不进入服务层创建逻辑。

#### Scenario: 空关联人数组

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::创建任务必须至少一个关联人：缺省与空数组都 400，且不进入服务层
- Assertion scope: `assigneeUserIds: []` 与缺省同错同文案，同样 400 且不进入服务层。

#### Scenario: 至少一个关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::创建成功：统一响应体的 success 为 true，数据位于 data
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::一条任务被创建后，名称、创建者、起止、全天与状态都可读回
- Assertion scope: 携带 `assigneeUserIds: [2]` 的创建请求按既有规则成功创建并写入关联关系，任务摘要与详情可读回。

#### Scenario: 契约表达必填与数量下限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskOpenApiContractTest.java::两份契约快照都把关联人声明为必填且至少一项
- Assertion scope: 服务端与客户端两份 `openapi.json` 快照中 `TaskCreateRequest.required` 含 `assigneeUserIds` 且 `minItems=1`，生成客户端同形。

#### Scenario: 编辑与重提不受影响

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::驳回后修改名称并重提：保留原详情、关联与同一任务标识
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::免审创建者的内容编辑保持进行中
- Assertion scope: `TaskEditRequest` 形状不含关联人字段，编辑与重提不携带 `assigneeUserIds` 也能成功，既有 `task_user` 关联保持不变。

### Requirement: 当前用户独立任务置顶

#### Scenario: 隔离与幂等持久化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskPinTest.java::isolatedPersistence
- Assertion scope: 实际仓储重复置顶/取消唯一行逻辑停用、新服务实例读回；B状态不变，任务/关联/十大顺序无写入

#### Scenario: 授权与非法请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskPinTest.java::authorizationAndValidation
- Assertion scope: 覆盖匿名、无权限、删除、缺省/null/未知字段，拒绝并断言无写入

### Requirement: 显式个人排序先于分页

#### Scenario: 跨页置顶与过滤

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskPinTest.java::filteredPagination
- Assertion scope: 计划断言：符合全部筛选的置顶任务出现在未置顶任务之前，组内原四键稳定；不符合筛选或失权或不满足状态条件的任务不返回，total与分页不重不漏

#### Scenario: 其他视图不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskPinTest.java::otherViewsUnchanged
- Assertion scope: 计划断言：原四键与原授权集合不受A置顶影响，不伪造其他用户置顶状态；个人十大任务的顺序不变

### Requirement: 任务逻辑删除等同进入已完成

#### Scenario: 待审核任务不能被删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingTaskCannotBeTerminated
- Assertion scope: 计划断言：拒绝请求，任务仍为待审核，内容、负责人及关联保持不变

#### Scenario: 已驳回任务不能被删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::rejectedTaskCannotBeTerminated
- Assertion scope: 计划断言：拒绝请求，任务仍为已驳回，不能绕过修改并重新提交

#### Scenario: 进行中任务只经验收完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::creatorTerminatesInProgressTask
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
- Assertion scope: 计划断言：按既有验收流程进入待验收，或实际操作者等于当前审核人时直接进入已完成；记录完成时间的时机、审核与通知沿用验收合同，不设置删除标记、不停用关联

#### Scenario: 已完成任务不存在再次删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
- Assertion scope: 计划断言：拒绝请求，原任务、负责人、状态、完成时间、关联与个人名单顺序保持不变，任务仍可按当前查看权限读取

#### Scenario: 无权者先被权限拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::onlyCreatorCanTerminate
- Assertion scope: 计划断言：返回无权，不因身份取得申请验收资格，也不存在独立删除能力

#### Scenario: 最高层负责人完成仍沿用验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：按当前负责人资格与动态审核人执行验收合同；若进入已完成则保留任务与关联，不产生独立删除结果

### Requirement: 任务独立删除字段与接口完整退役

#### Scenario: 新迁移直接移除任务删除列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::taskDisabledColumnIsRetired
- Assertion scope: 计划断言：`task.disabled` 不存在，任务主键、状态、完成时间、负责人及关系保留；不新增替代删除字段，也不改写已执行迁移

#### Scenario: 任务实体与仓储无删除标记依赖

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskRepositoryQueryContractTest.java::taskQueriesHaveNoDisabledPredicate
- Assertion scope: 计划断言：不存在任务 `disabled` 字段、`disable()`/`isDisabled()`、任务表删除标记谓词或 `findByIdAndDisabledFalse*` 方法；已完成任务按当前权限和状态筛选读取

#### Scenario: 独立删除接口与客户端同时移除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::taskDeleteSurfaceIsRetired
- Assertion scope: 计划断言：不注册任务 DELETE 操作，不存在 TaskService.disable 或客户端独立删除方法；旧请求不能执行成功或转接验收，任务与关联保持不变

#### Scenario: 完成不执行删除级联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：任务删除专用的 `disableTaskRelationsForTask` 调用链及 `TASK_DISABLE` 发布路径已移除，不设置 `task_user.disabled` 或清空 `display_order`；负责人固定、任务和关联保留，其他业务的关联失效按原合同保留

#### Scenario: 测试及种子不恢复旧删除能力

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::currentFixturesDoNotRestoreTaskDisabled
- Assertion scope: 计划断言：当前任务模型不定义或读取 `task.disabled`，不保留“已完成后删除成功、关联失效或任务消失”的成功断言；已完成不可编辑及任务完成保留关系的测试按本轮合同设计

### Requirement: 任务固定部门与负责人初始化

#### Scenario: 创建固定部门与负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::创建固定部门与负责人
- Assertion scope: 任务所属部门仍为 D、负责人仍按系统事实决定，创建者历史字段不变，任务不随人移动
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 负责人初始为创建人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::createRequiresEffectiveDepartment
- Assertion scope: `responsible_user_id` 与 `creator_id` 相同，客户端不能通过创建载荷覆盖
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 编辑不能改部门或负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::编辑不能改部门或负责人
- Assertion scope: 请求按只读/非法字段拒绝，任务部门、创建者、当前负责人及既有关系不变
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 无部门普通人员被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 返回 `VALIDATION_FAILED(departmentId)`，不创建任务，也不写入空部门或空负责人
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 任务查看锚点

#### Scenario: 有效负责人人员锚点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 计划断言：该负责人本人及其组织树祖先可查看任务，祖先不因此获得编辑

#### Scenario: 有效关联人人员锚点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeSeesTaskAssociatedByHigherCreator
- Assertion scope: 计划断言：关联人本人及其组织树祖先可查看任务；损坏或无关分支的关联人不提供锚点

#### Scenario: 部门组织锚点命中负责人与根

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 计划断言：D 的负责人和创始人/管理员经 D 组织锚点可查看任务，即使不是关联人；普通成员和其他团队负责人不命中

#### Scenario: 同部门普通成员不命中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment
- Assertion scope: 计划断言：不能仅凭同部门归属查看任务；部门目录可见性和团队停用不授予任务权限
- Coverage note: personAndDepartmentAnchorUnion 明确构造同部门普通成员 EMPLOYEE 并断言 departmentHeadTask（dept10/owner DEPT_HEAD）不可查看；viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment 另覆盖停用团队使 slf/crt 范围归零。部门目录 UI 可见性未直接构造，保留该部分 partial。

#### Scenario: 候选池普通成员不命中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：其顶层直属位置只使其在自身人员锚点查询中仅向上命中创始人/管理员，不命中任何部门任务的组织锚点

#### Scenario: 创建人历史锚点已废止

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：不返回任务详情、不进入列表、不发送结果通知；合法部门锚点或有效关联关系可另行授权

### Requirement: 任务负责人有效性与自动顺延

#### Scenario: 负责人离职立即顺延部门负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：同一事务把 `responsible_user_id` 替换为部门负责人并只追加一条不可变版本记录，旧负责人失去任务权限，任务状态与已有版本不变 真实 HTTP 路径补充：员工创建即待审后立即离职，任务负责人顺延、状态与请求轮次不变，只追加一条顺延版本，创始人处理原审核请求。

#### Scenario: 无部门负责人顺延创始人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::vacantLeaderFallsBackToFounderWithoutAutoApproval
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
- Assertion scope: 计划断言：把负责人替换为创始人；不选择普通成员、关联人或其他部门负责人 真实 HTTP 路径补充：空缺部门中的员工创建待审任务后离职，创始人接任但不自动通过，同一请求由创始人显式审核。

#### Scenario: 负责人跨部门调出不高于原部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::crossDepartmentMoveSucceedsTaskToOriginalDepartmentHead
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：立即顺延到任务原部门负责人或创始人，不因仍有多少有效关联人而跳过 真实 HTTP 路径补充：员工调往有部门老总的其他部门后，原任务仍归原部门，负责人变为原部门老总；原团队长及调出员工不能继续操作，创始人审核原请求。

#### Scenario: 负责人成为根仍有效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：其仍是有效负责人，不触发顺延；查看继续按人员锚点或部门组织锚点

#### Scenario: 有效关联人不阻止顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：仍替换负责人字段，关联关系和展示顺序保留；任务查看由新负责人继续，而非由关联人自动变成编辑者

#### Scenario: 同部门换团队不顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：负责人字段不变，只重算审核人与通知收件资格 真实 HTTP 路径补充：更换团队只切换原开放请求的当前审核人，不追加顺延版本，负责人、创建人和固定任务部门不变。

#### Scenario: 复职不恢复旧负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：不恢复其旧任务负责人身份；旧任务保持顺延结果，复职只按新归属参与未来事实 真实业务路径补充：原负责人复职并回原部门后，任务继续由顺延后的部门老总负责，恢复的普通关联仅可查看，不能编辑。

#### Scenario: 顺延后新部门负责人不自动抢回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::founderFallbackNotReclaimedByLaterDepartmentHeadAppointment
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：现任创始人仍有效，不因新负责人到任自动反向顺延或改写任务 真实业务路径补充：空缺部门员工离职顺延创始人后再补任部门老总，任务仍由创始人负责、原请求与轮次不变、顺延版本仍一条，创始人实际审核。

#### Scenario: 待验收仍系统顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingAcceptanceSuccessionFounderRejectsThenNewResponsibleEditsAndCloses
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorDepartureSucceedsToDepartmentHeadAndFounderCompletes
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：系统替换负责人并在同一事务只追加一条不可变版本记录，状态、完成时间、内容、关联与已有版本不变，人工编辑仍冻结；验收驳回后由新负责人维护进行中任务 真实 HTTP 路径补充：团队长先审核，员工申请验收后离职；保留待验收状态、空完成时间和原验收请求，负责人交部门老总、创始人验收通过才完成。 真实业务路径补充：待验收离职顺延不重审，创始人驳回后回进行中，由新负责人实际编辑、重审、再申请验收并完成，旧会话不能维护。

#### Scenario: 归档优先跳过顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：先按归档合同保留任务原部门、状态与历史负责人，不执行普通顺延；归档由部门删除派生，不改任务字段；仅清空本部门任务 task_user.display_order，关联行/disabled保留，普通 getter 排除该任务

#### Scenario: 顺延不改生命周期字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::rejectedTaskSuccessionDoesNotRebuildHistoricalResultOrCommentRecipients
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::inProgressResponsibleCrossDepartmentMovesToOriginalHeadWithoutNewRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：状态、完成时间、名称、详情、起止时间、标签、关联、审核轮次与已有版本均不变，只在同一事务追加一条不可变版本记录；用户组织事实不变，不产生组织任命或人事事件 真实业务路径补充：已驳回时离职、进行中时跨部门均只顺延负责人并追加一条版本，原状态、空完成时间、轮次与请求指针不变；之后显式重提或编辑才创建新审核请求。

#### Scenario: 顺延不新增普通关联人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：只改 `responsible_user_id`，不新增普通 `task_user`、不新增归档来源、不通知“新增关联”

#### Scenario: 顺延失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
- Assertion scope: 计划断言：包含版本追加在内的任一步失败，组织事实、任务负责人、任务关系、版本与通知均不留下半写；整个事务回滚，不保留本次新增版本，并保留修正前可重试状态

#### Scenario: 已完成负责人离职不顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::closedTaskKeepsHistoryThroughResponsibleDepartureAndRejectsReopen
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：任务负责人仍为 X，状态与完成时间不变；X 的查看资格按现有在职与组织规则过滤，不为其补关联或另设查看例外 真实业务路径补充：经审核及验收完成的任务在负责人离职后保留历史负责人、完成状态与完成时间，无顺延版本，编辑、重提和再次审核均被拒绝。

#### Scenario: 已完成负责人跨部门调动不顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::closedTaskResponsibleCrossDepartmentKeepsHistoryAndOnlyOriginalAnchorReads
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：负责人字段仍为 X，现有部门匹配过滤使 X 及其新上级不能凭该人员锚点查看；原部门组织锚点继续按既有规则授权 真实业务路径补充：已完成负责人调出和返回均不改历史负责人、状态与完成时间；调出期间本人及新部门老总不能查看，原部门老总仍可查看。

#### Scenario: 完成与离职并发按锁内状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：完成先提交时后续修正跳过顺延并保留完成时负责人；顺延先提交时完成操作按锁内当前负责人和审核资格重验，若合法完成则固定该负责人；不得完成后再改负责人

### Requirement: 任务负责人完整性不自动修复

#### Scenario: 负责人为空或引用不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：阻断上线/写入并报告可定位数据，不把空负责人当无维护主体，也不在读取时随机选人

#### Scenario: 离职未顺延的脏数据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：完整性检查失败并阻断切换或要求显式修复；读取不自动写库，也不把历史创建人回退成负责人

#### Scenario: 跨部门未顺延

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：视为未完成修正并报告异常，不按该负责人提供有效编辑/审核资格；显式修正后才恢复可维护状态

#### Scenario: 读取不偷偷修复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：读取不改变任务、组织、关联或通知数据；按安全拒绝/异常报告处理，不产生顺延或通知副作用

#### Scenario: 归档历史负责人失效仍合法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：允许归档只读访问；不因历史负责人当前失效判为脏数据，不顺延或改写原部门、创建人、负责人、状态和历史；普通编辑、审核和验收仍禁止

#### Scenario: 已完成历史负责人失效仍合法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：该记录合法，负责人不变，不因未顺延阻断检查或读取；查看由当前有效锚点决定，无权者不得读取

### Requirement: 组织与人事变化触发任务修正

#### Scenario: 人员归属变化触发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::sameDepartmentTeamChangeMovesOpenRequestReviewer
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
- Assertion scope: 计划断言：受影响任务的负责人有效性、审核人和通知关系按当前事实修正，旧路径立即失权
- Coverage note: 真实 SQLite 链已覆盖 A 单值人事命令 → B 顺延/审核人 → C 开放请求收件关系；完整联合命令的 MySQL 原子性用例尚未单列；实际 SQLite 联合事务断言不扩大为 MySQL 并发断言。

#### Scenario: 负责人任免触发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::sameDepartmentTeamChangeMovesOpenRequestReviewer
- Assertion scope: 计划断言：其影响范围内的任务先检查负责人顺延，再重算当前唯一审核人，旧审核人收件资格失效
- Coverage note: 真实 SQLite 链已覆盖团队长任命后的当前唯一审核人切换与旧审核人退出读取；完整联合命令的 MySQL 原子性用例尚未单列。

#### Scenario: 组织删除触发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureRestorePoolTeamDisableAndCompletedBoundary
- Assertion scope: 计划断言：部门归档跳过普通顺延并冻结任务；团队停用只清团队层，保留部门任务并触发审核/通知修正
- Coverage note: 真实 SQLite 链已覆盖部门归档冻结/清序/不补投与团队停用；完整联合命令的 MySQL 原子性用例尚未单列。

#### Scenario: 任务创建与业务变化触发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations
- Assertion scope: 计划断言：同一事务写入业务事实并刷新收件关系，不能只更新页面投影或遗漏通知
- Coverage note: 该 MySQL 方法经真实 TaskService 创建、审核及关联替换链验证新事件与历史关系边界；人事入口与失败回滚由另外列出的方法覆盖。

#### Scenario: 重复并发幂等

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::correctionFailureRollsBackAndReadsAreSideEffectFree
- Assertion scope: 计划断言：每个任务/通知至多一条关系，负责人和审核资格幂等收敛；同一次实际顺延只追加一条不可变版本，重复/并发修正未再次改变负责人不追加；不重复事件、不重置读态/个人删除/处理结果
- Coverage note: SQLite 已覆盖重复命令幂等与不重复关系；完整联合命令的 MySQL 原子性与并发竞争用例尚未单列。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::correctionFailureRollsBackAndReadsAreSideEffectFree
- Assertion scope: 计划断言：整体回滚，不留下组织已变而任务仍指旧负责人或通知仍投旧审核人的半写状态
- Coverage note: SQLite 已用真实触发器证明收件关系写入失败会回滚组织任命与负责人事实；完整联合命令的 MySQL 原子性用例尚未单列。

### Requirement: 部门归档任务冻结且仅管理员读取

#### Scenario: 归档保留任务与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：仅因所属部门的删除事实，其任务被视为归档；任务字段、原状态、负责人、关联行/disabled及历史均不改写，仅在同一归档事务清空本部门任务 display_order；不新增归档字段或管理员关联 真实业务路径补充：部门归档同时保留待审核与已完成任务的原状态、负责人、创建人、所属部门与完成信息，普通 getter 不返回，管理员归档接口可只读查阅。
- Coverage note: 现有投影测试只覆盖任务/只读字段；清序与关系保留已由 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations、TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots 覆盖。

#### Scenario: 归档任务只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：普通 getter 无法取得该任务，写入不执行；管理员归档 getter 仅返回只读数据，不能转交普通写流程；任务字段、关联行/disabled不变，display_order归档时已清空且写操作不恢复 真实业务路径补充：归档任务的普通详情与编辑请求均为 NOT_FOUND，归档详情不可审核；普通关联、通知收件、任务状态及版本快照在归档与只读查阅前后保持。
- Coverage note: 归档只读投影不观察清序；清序/行保留由已执行 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations 与 native 清理测试覆盖。

#### Scenario: 仅管理员从归档区读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：管理员经独立只读查询取得部门及组织树，在部门节点读取该部门的归档任务；非管理员在查询前被拒绝，不能凭关联身份或历史权限调用 真实业务路径补充：管理员归档列表与详情能读到两种原状态的归档任务，创始人调用管理员归档入口被拒绝。

#### Scenario: 团队停用不归档部门任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::teamDeletionOnlyClearsTeamAndKeepsTaskOpenRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskRepositoryQueryContractTest.java::normalAndArchiveGettersHaveDisjointScopes
- Assertion scope: 计划断言：仅清理团队层人员归属与负责人槽；同部门任务仍可由普通 getter 按现有权限查询，不因团队删除归档，也不清个人顺序 真实业务路径补充：通过团队删除接口清空团队归属，原部门仍有效，任务普通详情可读且不进入归档集合；原请求交部门老总实际审核。
- Coverage note: 现有测试覆盖团队层与普通 getter；个人顺序边界由 TaskUserServiceTest::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders 覆盖。该测试仅组织 facts 变化后调用 B 读取，不代表完整 A 离职/团队写入口。

#### Scenario: 普通 getter 覆盖所有读取形态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskRepositoryQueryContractTest.java::normalAndArchiveGettersHaveDisjointScopes
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：归档后普通 getter 的全部形态均排除该部门任务；不能由总数、直接 id、批量查询或无状态筛选绕过，管理员的普通查询也不例外

#### Scenario: 自动工作不调用归档 getter

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：归档任务不进入候选，不调用其顺延、审核重算、通知刷新等自动写工作；不读取管理员归档 getter，不改变状态、轮次、负责人、关联或通知历史

#### Scenario: 归档与任务写入并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
- Assertion scope: 计划断言：按同一一致性边界串行或重新校验；删除提交后不能以先前取得的普通任务对象继续写入，最终归档任务只保留删除前已提交的事实
- Coverage note: 现有并发方法已适配真实 DepartmentService 路径；清序与归档同事务、清理失败回滚由 TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots / ::departmentArchiveOrderCleanupRollsBackAndIsIdempotent 与 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback 覆盖。

#### Scenario: 归档清空个人顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveClearsDisplayOrdersAndFreesSlots
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelations
- Assertion scope: 计划断言：部门归档事务清空本部门任务全部非空 task_user.display_order，释放 1..10 槽位；task_user 行、disabled、任务字段、历史、审核与通知保持，顺序位可由新活跃任务复用，其他部门与团队停用不受影响 真实业务路径补充：先通过个人十大业务接口将关联任务置入名单，部门归档后顺序为空、本人名单不再返回该任务，普通关联行保留。
- Coverage note: 组合覆盖：OrganizationTaskNotificationSqliteTest::departmentArchiveClearsOrdersWithoutNotificationRefresh（组织锁内同事务与不补投）、TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations、TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots。

### Requirement: 任务旧归属与旧创建者契约退役

#### Scenario: 编辑携带归属字段被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 整单返回 400，不写入任何字段；任务部门、负责人、创建人与状态保持原值
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 创建人与负责人均可筛选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::creatorAndResponsibleFiltersIntersectVisibleScope
- Assertion scope: 分别按历史创建人、当前负责人过滤，组合时取交集；筛选只收窄当前普通可见集合，分页与 total 使用相同条件
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 筛选不恢复历史创建人权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::identityFiltersDoNotGrantVisibility
- Assertion scope: 即使筛选 creatorId 为本人或 responsibleUserId 为历史负责人，普通 getter 也不返回无权或归档任务，不因参数获得额外权限
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 旧事件筛选参数被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 返回 400 并定位参数；不把合法的 creatorId 或 responsibleUserId 查询参数视为任务写入字段
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 详情不返回旧数组

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::detailUsesSingleDepartmentAndCurrentOwnerWithoutLegacyArrays
- Assertion scope: 只含单个 departmentId、creatorId、responsibleUserId；不返回 departments、teams、负责人数组或旧关系集合
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 客户端无旧调用

- Test/check:
  - [X] python scripts/ci/check_task_client_contract.py
- Assertion scope: 普通写请求不发送禁止的归属/负责人字段，人工交接只走专用申请及审核操作；列表支持 creatorId 与 responsibleUserId 筛选，不再发送 eventType
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 任务状态与动作约束

#### Scenario: 状态转换矩阵

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::acceptMovesPendingToInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::待验收交接不改变验收
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::founderWithoutAffiliationRequiresExplicitDepartment
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorWithoutAffiliationCreatesTaskReviewedByFounder
- Assertion scope: 系统仅允许下表所列转换
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 状态取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::taskStatusValueSetIsClosed
- Assertion scope: 其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 待审核不能直接完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingTaskCannotBeTerminated
- Assertion scope: 拒绝该状态转换，审核动作仍须由当前唯一审核人执行
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 驳回后修改并重新提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::resubmitPreservesOriginalDetailAndRelations
- Assertion scope: 保留同一任务标识、原文、部门与关联，按提交时审核人解析进入待审核或即时进行中
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已通过任务编辑后重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
- Assertion scope: 当前负责人重新判定；本人是当前审核人时即时通过，否则回到待审核；不再按操作者职位免审
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 职位变化不追溯既有状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
- Assertion scope: 该任务既有状态保持不变；只有未完成且未归档任务的失效负责人才触发顺延，之后的重新提交、实际编辑或权限修正按变化后的当前事实重算
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 关联人与标签变更同样重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::editingCannotBypassReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
- Assertion scope: 写入成功后按当前审核人重新判定；本人是审核人则即时通过，否则进入待审核
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 原样重放不触发重新判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::assigneeReorderAndDuplicateReplayDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::unchangedContentDoesNotReopenReview
- Assertion scope: 按幂等成功处理，不触发重新提交判定，也不改变任务状态或通知
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 待验收任务拒绝编辑类动作

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 先判维护资格，无权返回 `FORBIDDEN`；具备维护资格者返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；验收仍可由当前审核人接受或驳回
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已完成任务是生命周期终点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::closedTaskIsFinal
- Assertion scope: 拒绝请求并保持已完成，负责人、内容、完成时间、关联关系、标签和历史均不变
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 已完成即逻辑删除终点且保留记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::closedIsLifecycleStateNotDeleteState
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 任务按已完成状态和当前查看权限正常读取；再次删除被拒绝，不设置删除标记、不停用关联、不清空个人名单顺序；部门归档才清空该部门任务的个人顺序
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 并发状态变化按锁内当前状态判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCurrentFactsMysqlTest.java::oldTeamLeaderCannotApproveAfterCommittedHrChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
- Assertion scope: 按锁内当前状态判定，已完成或其他不可编辑状态返回 `STATE_CONFLICT`；完成不返回任务已删除，也不把负责人顺延到完成之后
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 重判条件更新失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackAssigneesAndAudit
- Assertion scope: 整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务审核/通知回滚，不留下半写
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 最高层不因职位免审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorWithoutAffiliationCreatesTaskReviewedByFounder
- Assertion scope: 不再因职位层级自动免审；仅当其就是当前解析出的审核人时即时自审通过，否则仍进入或保持待审核
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 最高层编辑待审核任务按当前审核人判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingEditByCurrentSelfReviewerImmediatelyApproves
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::contentEditRequestsReviewWithoutPrematureApproval
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorWithoutAffiliationCreatesTaskReviewedByFounder
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::approveImmediatelySupersedesActiveRequestBoundary
- Assertion scope: 转为进行中并发布自动通过结果、失效旧开放请求；不是当前审核人则保持待审核，旧请求不因此结案
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 我的任务按当前负责人与有效关联过滤

#### Scenario: 我的任务只含当前负责人或有效关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::mineOnlyNarrowsTheCollection
- Assertion scope: 计划断言：列表只出现本人当前负责或作为有效关联且当前可查看的未归档任务；仅历史创建但不负责、不关联的任务不出现，分页 total 与列表同源

#### Scenario: 组合条件与总数同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::listDefaultsMineOnly
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::listDefaultsAssociatedOnlyToFalse
- Assertion scope: 计划断言：仍按既有查看范围返回可查看任务，不因本次负责人模型扩大普通集合

#### Scenario: 我的任务可叠加创建人与负责人筛选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::mineOnlyFiltersInSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 计划断言：在本人当前负责或有效关联且可见的集合内按历史创建人与当前负责人继续取交集，分页和 total 同源；eventType 仍返回 400，不因允许筛选恢复历史创建人权限

#### Scenario: 历史创建人不再入选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::mineOnlyNarrowsTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::tasksCreatedButNotAssignedAreExcluded
- Assertion scope: 计划断言：该任务不出现在其“我的任务”、个人十大候选或普通任务集合中，除非其通过当前部门组织锚点另行获得查看权

### Requirement: 当前任务负责人唯一维护及交接申请主体

#### Scenario: 负责人编辑内容和关联标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 按状态机完成写入后重新判定审核，关联人集合与标签仍按既有合同独立保存
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人重提和申请验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 使用其当前负责人身份执行，不要求仍是历史创建人，也不因顺延继承而丧失生命周期资格
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 有效关联人只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 可查看的任务详情正常返回，但上述仍提供的维护接口均返回 `FORBIDDEN`，内容、状态、关联、标签及通知不变；独立任务 DELETE 不属于这些接口，其未注册由退役场景单独检查
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 负责人兼关联人或根可编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 按当前负责人身份允许其合法维护，不因其他身份条款否决；业务状态、审核和其他权限边界不变
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 创建人历史身份不授编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 即使任务详情仍展示创建人历史，其编辑、查看、审核和结果通知资格均不因创建身份恢复
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 审核人不因审核获得编辑

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 只能接受/驳回其当前轮次，不能编辑内容、关联、标签、重提或申请验收
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 人工交接只经专用审核流程

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::人工交接只经专用审核流程
- Assertion scope: 前者只建立待审申请，通过前负责人不变；后者按非法字段拒绝，不能跳过交接审核
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 负责人交接经申请审核后生效

#### Scenario: 申请待审不转移责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请待审不转移责任
- Assertion scope: 任务申请写事务产生一项待审交接并原子发布交接请求事件，失败整体回滚；负责人仍为 A，X 不因被提名获得查看或维护权；任务状态、完成时间、内容审核轮次、验收轮次、创建人、所属部门、关联与标签不变
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 审核通过才更换负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 同一事务将负责人改为 X、结案申请、追加一条不可变任务版本并记录审计；任务其他字段、普通关联及既有内容审核/验收轮次不变，新负责人参与现有权限、审核资格和请求收件关系修正
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 审核未通过相当于没有申请

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核未通过相当于没有申请
- Assertion scope: 交接退出待处理与任务待交接展示，A 仍负责，任务及版本、内容审核/验收状态和轮次不变；不产生交接结果告知，后台申请记录及审计正常保留，A 可重新发起新的申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 已完成或归档禁止交接

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
- Assertion scope: 按既有状态、归档或非法字段规则拒绝；已完成负责人固定，归档读取仅管理员只读，不借交接入口读取或改写
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 待验收交接不改变验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::待验收交接不改变验收
- Assertion scope: 只按交接合同更换负责人，任务仍待验收、完成时间与原验收轮次不变；按新负责人动态解析当前验收人，不自动验收，也不开放内容、关联和标签编辑
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 提名人与审核人不是权限旁路

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::提名人与审核人不是权限旁路
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::交接目标必须属于任务部门
- Assertion scope: 越权返回 FORBIDDEN；离职、无部门或其他部门人员（包括上级）作为目标返回 VALIDATION_FAILED；上述拒绝请求不写任务、申请、版本或通知，旧创建人和管理员身份不额外放行；同部门在职人员可合法申请并产生待审申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 申请资格与审核人重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请资格与审核人重判
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverOperationsTest.java::selfReviewApprovesWithoutPendingNotification
- Assertion scope: 前者合法自审后直接生效且不生成待处理请求；审核人变化后只有新审核人能处理；X 失效时接受返回 STATE_CONFLICT，负责人不变，不能替换为其他候选，审核人仍可驳回结束申请
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 待审核禁止新交接

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverOperationsTest.java::pendingReviewBlocksNewRequestOnly
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::不混用其他轮次
- Assertion scope: 待审核时发起新申请被拒，不保存申请或发送通知；已有交接可以被审核。MySQL 用例真实发起交接后再编辑任务，使任务进入待审核，交接审核仍成功且内容审核通知保持待处理。

### Requirement: 交接幂等并与并发事实一致

#### Scenario: 重复申请与重复处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::重复申请与重复处理
- Assertion scope: 在仍满足当前查看与归档访问边界的前提下返回同一事实结果，不重复申请、通知或版本；每次真实请求按既有合同记录一次审计。同一重试标识的不同载荷、另一目标的并行待审申请或相反审核决定返回 STATE_CONFLICT，重放不得绕过当前访问边界
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 自动修正后旧交接不能覆盖

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
- Assertion scope: 旧申请已失效、接受被拒绝，负责人仍为 B；B 可按同一交接规则申请交给合格 X，不能以旧请求直接转移
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 完成或归档与接受并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::完成或归档与接受并发
- Assertion scope: 按现有锁顺序串行并使用锁后事实；先完成/归档则交接不得改负责人，先交接则后续完成/归档保留交接结果；归档不触发交接通知或清理写入
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 部分失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::部分失败整体回滚
- Assertion scope: 负责人、申请处理事实、版本、通知和审计成功记录均回滚，不留下半完成交接
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 创建任务可原子写入客户关联

#### Scenario: 合法客户随创建一次写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::合法客户随创建写入
- Assertion scope: 拟建断言同一事务内生成 task、task_user、tag_target 和 customer_task；创建响应后详情可读到客户；外部没有创建后绑定调用。

#### Scenario: 空或缺省客户不建立关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::空数组或缺省 customerIds 不建关系
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::创建请求解析可选 customerIds
- Assertion scope: 拟建断言省略和 `[]` 都创建成功且 customer_task 计数为 0；请求解析不把可选字段误判为必填。

#### Scenario: 仅重复标识去重后建立一条

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::重复customerIds去重后写一条
- Assertion scope: 拟建断言 `[5,5]` 去重为 `[5]`，创建成功后 customer_task 恰有一条 customer_id=5，不出现 0 条或 2 条。

#### Scenario: 混合重复标识保序去重

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::混合customerIds按首次出现保序
- Assertion scope: 拟建断言 `[5,6,5,7]` 按首次出现去重为 `[5,6,7]`，建立三条关系；不按数值排序、不重复写客户 5。

#### Scenario: 任一客户无权时整单回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::任一客户无权整单回滚
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::预检后撤销并发返回客户字段错误
- Assertion scope: 拟建断言一个无权/不存在客户使请求返回 `VALIDATION_FAILED(customerIds)`，任务、关联、初始标签和 customer_task 均无记录，审核/通知事实也不产生；预检通过后并发撤销授权的迟到路径仍在锁内返回同一字段错误，不回 403/404 或成功。

#### Scenario: 任务 edit 失败不伪装成客户错误

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::任务edit冲突保持状态冲突
- Assertion scope: 拟建断言客户授权均有效但创建事务内 task edit 复核失败时返回既有状态冲突/权限错误，`error.fields.customerIds` 不存在，任务与客户关系均回滚。

#### Scenario: 创始人也不扩大客户范围

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::创始人不能使用全量客户
- Assertion scope: 拟建断言创始人提交本人 customer_user 外的客户时整次创建失败，不因客户管理权限、组织范围或客户目录可见性获得例外。

#### Scenario: 客户写入不触发重审或通知

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::客户写入不改变审核与通知
- Assertion scope: 拟建断言创建后的任务状态、负责人、审核轮次和通知数量与不带客户的合法创建一致；客户关系本身不追加审核、验收或客户通知。

### Requirement: 任务写按相关用户与部门锁并发并保持组织交接顺延一致

#### Scenario: 不同部门任务写并行不再争用全局门闩

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::differentDepartmentsWriteConcurrentlyWithoutGlobalGuard
- Assertion scope: 真实 MySQL 中两个不同部门、不同负责人的任务编辑：第一个写事务暂停在取得本部门共享锁之后，第二个写事务不等待前者并提交；释放后第一个也提交，两个任务均按编辑写入完整名称/详情并保持负责人、状态、部门与版本数。验证普通写不依赖全局组织写门闩。
- Coverage note: 用例未直接查询 `organization_write_guard` 等待或断言 Hikari 获取超时/池上限，只通过首个写事务持锁期间另一个部门写完成提交验证无全局门闩阻塞。

#### Scenario: 同部门不同任务并行且同一任务串行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::staleResponsibleLockCoverageReturnsConflictWithoutWriting
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskMutationAtomicityMysqlTest.java::contentEditAfterConcurrentApprovalReadsCurrentState
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResubmitConcurrencyMysqlTest.java::concurrentResubmitHasExactlyOneWinner
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskWritePreparationTest.java::locksAllCandidatesInOrderAfterGuardAndBeforeDepartment
- Assertion scope: 锁准备单元测试验证附加用户、当前负责人、部门负责人按 id 升序去重取得用户锁，且该协调器不调用部门锁与全局门闩、不无条件加入创始人；真实 MySQL 用例验证同部门共享锁可同时取得且两任务编辑均提交，并发审核与内容编辑按任务行锁串行后按锁内当前状态重判（编辑看到已批准状态并保留内容）；并发重提在等待任务行后恰一个 200、另一个 409 `STATE_CONFLICT`，落库内容等于成功者；等待任务行期间负责人被另一事务改写时，未覆盖新负责人的事务返回 `STATE_CONFLICT`，不写任务、关联、版本或通知。
- Coverage note: 同部门两任务编辑使用同一负责人，业务写仍会因共享用户行锁串行，未直接断言不同负责人同部门任务写并行完成的时序；未单独构造编辑与交接申请/审核同一任务的并发用例（交接与完成/归档并发见下一场景）。`locksAllCandidatesInOrderAfterGuardAndBeforeDepartment` 仍保留旧方法名，但断言已按无门闩/无创始人新规则核对；任务行后覆盖复核对由 `staleResponsibleLockCoverageReturnsConflictWithoutWriting` 覆盖，不由该单元测试直接断言。

#### Scenario: 组织变更归档交接与顺延仍与任务写串行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskArchiveWriteSerializationMysqlTest.java::organizationChangeSerializesWithTaskWriteThroughUserAndDepartmentLocks
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::完成或归档与接受并发
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::修正与接任人离职并发不遗留无效负责人
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
- Assertion scope: 真实 MySQL 验证部门归档与任务编辑按部门锁串行，归档后编辑被拒且不复活写，归档任务不触发顺延，共享部门锁下两编辑均提交并保留标签/关联/审计；清空部门负责人与任务审核并发时，组织命令先持有组织门闩与用户锁并等待任务部门排他锁，审核等待组织命令持有的旧部门负责人用户锁，释放后组织命令提交清空负责人、审核按锁后当前事实返回 `FORBIDDEN` 且任务不变；交接接受与完成/归档并发按锁内顺序决定，旧交接在自动顺延后失效不可覆盖新负责人，顺延只追加一条版本且不遗留无效负责人；组织命令契约测试断言 `guard.lock()` → 用户锁 → 部门锁 → 团队锁 → 保存/flush/clear → 修正的调用顺序。
- Coverage note: 本场景直接覆盖部门归档、清空部门负责人、交接与顺延；团队停用、人员调岗/离职入口与任务写的并发未另设独立用例，分别沿用既有组织锁/人事变动拦截与任务交接/顺延回归。组织变更用例未单独统计连接池占用或连接获取超时。
