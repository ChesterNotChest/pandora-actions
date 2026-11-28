# backend--journal Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 日志记录标识原文日期和创建人

#### Scenario: 读取日志身份与内容
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites
- Assertion scope: 读取视图的 id、原文、business_date、creatorId、createdAt 均非空且与提交一致，改写后 createdAt 不变（2 毫秒容差）；创建时刻为服务端瞬时（≠业务日零点）由 JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow 以 60 秒容差覆盖。

#### Scenario: 创建人不存在
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites
- Assertion scope: `save(admin, Long.MAX_VALUE, ...)` 返回 404。
- Coverage note: 只断言状态码，未断言记录数为零；停用创建人路径（404 + `count(journal)=0`）由 JournalUserDisableConcurrencyMysqlTest.java::disabledCreatorWhileWaitingForUserLockIsRejected 覆盖。

### Requirement: 日志以人加日期为单位持久化

#### Scenario: 同一人同一天唯一
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::todayCreateAndUpdateReuseSameRow
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::todayCreateAndUpdateReuseOneRow
- Assertion scope: 同人同日再次提交返回同一 id、`count(journal)=1`，且第二次写入不触发仓储 `save`。

#### Scenario: 并发保存
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::concurrentFirstSaveKeepsOneIdentity
- Assertion scope: `@RepeatedTest(5)` 两线程同日首次保存，最终只有一条记录且两响应指向同一 id。

### Requirement: 日志读写采用日志资源权限

#### Scenario: 查看下级日志
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::queriesUseTenCalendarDaysStablePagesAndHierarchy
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::journalAccessDelegatesWithOwnerFacts
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::journalRequireUsesOnlyOwnerFacts
- Assertion scope: 部门老总能读下属日志；同级 head、员工读他人日志均 `code(403)`，peer 读与改均 403 且原文不变；资源判定只按 owner 事实，不借用下级集合。

#### Scenario: 非管理员写他人日志
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::initialTagsCannotBypassJournalCreatePermission
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalFacadePartitionTest.java::saveTagsWriteFailureRejected
- Assertion scope: 携带合法 `initialTagIds` 仍被 403 拒绝，日志行与标签关系均未写入；`rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites` 断言 403 后原文保持「改写」前的值；门面用例断言写入抛错后不触发报告。
- Coverage note: 无可写权限时 403、journal 与 tag_target 均为 0 已断言，但缺少「403 拒绝路径不投递报告」的断言（仅 400 路径由 failedJournalWriteDoesNotSubmitReport 覆盖）。


### Requirement: 日志原文保存独立于报告生成

#### Scenario: 报告失败不丢失输入
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::reportFailureKeepsSavedBodyAndStatus
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::@DisplayName("后台任务异常：任务内收口为 FAILED，不抛回请求线程")
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalFacadePartitionTest.java::saveTagsSubmitFailureContained
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalFacadePartitionTest.java::rewriteSubmitFailureContained
- Assertion scope: 投递抛错时 `saved=true`、`generation.state=FAILED`，原文仍可读；后台任务内异常收口为 `attemptLog=FAILED` 且不抛回请求线程；facade 层 writer 只调用一次。
- Coverage note: `lastAttempt=FAILED` 的读取侧呈现由 ReportReadRecoveryMysqlTest.java::authenticatedReadRecoversInterruptedAttemptWithSingleConnection 覆盖（`lastAttempt().outcome()=="FAILED"`、`canRetry`）。

#### Scenario: 原文保存失败
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::failedJournalWriteDoesNotSubmitReport
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalFacadePartitionTest.java::saveTagsWriteFailureRejected
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalFacadePartitionTest.java::rewriteWriteFailureRejected
- Assertion scope: 无效初始标签导致写入失败时抛业务异常且 `submissions=0`；`JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack` 另断言 count=0 与 `verifyNoInteractions(reports)`；facade 层原样抛出且不投递。

#### Scenario: 保存不等待模型
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::@DisplayName("保存立即返回 accepted/IN_PROGRESS，后台任务尚未调用模型")
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::saveReturnsBeforeModelAndOriginalIsAlreadyCommitted
- Assertion scope: 返回 `saved=true`、`accepted=true`、`state=IN_PROGRESS`、`report=null` 且此时 `verifyNoInteractions(insight)`；HTTP 200 响应同字段，原文已提交并可立即 GET 读回。`JournalControllerTest.java::@DisplayName("投递成功：HTTP 200，accepted/IN_PROGRESS 不表示已生成")` 另断言 controller 层映射。

#### Scenario: 队列拒绝保留原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::@DisplayName("队列拒绝：记录 FAILED，保存仍成功，原文不回滚")
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::submitRunsOutsideOriginalTransactionAndFailureIsContained
- Assertion scope: 执行器拒绝时 `accepted=false`、`state=FAILED`、`code=INTERNAL_ERROR`、`attemptLog=FAILED`，`saved` 仍为 true；投递在事务外执行，异常/拒绝两种情况下原文均可读。`JournalControllerTest.java::@DisplayName("队列拒绝仍是保存成功 200，generation=FAILED")` 断言 HTTP 层。

### Requirement: 日志不产生 AI 拆解的衍生记录

#### Scenario: 用户提交包含多个工作事项
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites
- Assertion scope: 多事项原文按提交内容整体保存，未分裂为多条日志。
- Coverage note: 含 `@任务 12` 与两个事项的原文整体读回、当天仅一条已断言，但缺少「不存在 AI 拆解衍生记录/表」「AI 不自动建立任务关联」的结构性断言（ReportJournalContextTest 仅覆盖引用解析）。


### Requirement: 日志按创建人及日期区间查询

#### Scenario: 最近十天中有缺席日期
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::queriesUseTenCalendarDaysStablePagesAndHierarchy
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::recentUsesInclusiveTenDayWindow
- Assertion scope: 种 0/2/5/9/10 天数据后 `total=4`，两页倒序返回实际存在的四天，第 10 天被排除、不伪造补足十条；单元测试直接断言 `recent` 以 today-9 至 today 作为计数窗口。

#### Scenario: 日期区间越界
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::subordinatePersonAndDateFiltersKeepScopeSelfExclusionAndCounts
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalControllerTest.java::@DisplayName("按创建人读取日志必须显式提供起止日期")
- Assertion scope: `/subordinates` 逆序日期 `code(400)`；`/api/journals` 缺起止日期返回 400。`queriesUseTenCalendarDaysStablePagesAndHierarchy` 另断言 `reader.page(..., today, today-1, ...)` 为 400。

### Requirement: 日志按业务日期提供绿墙聚合读数

#### Scenario: 同人同日重写只计一次
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::greenWallCountsVisibleOriginalsOnceWithoutDeletedOrPersonalDetails
- Assertion scope: 同日两次保存后聚合为 `List.of(JournalDayCount(today,1))`，不因改写增加计数。

#### Scenario: 只给聚合不给明细
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::greenWallCountsVisibleOriginalsOnceWithoutDeletedOrPersonalDetails
- Assertion scope: 反射断言聚合 record 的组件恰为 `date,count`，不含原文、创建人等可定位个人的字段。

#### Scenario: 聚合不扩大查看范围
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::queryScopeUsesCurrentRoleFactsBeforeCountingPagingAndAggregation
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::greenWallRejectsNoJournalViewCriterionWithoutReadingRepository
- Assertion scope: 职位提升后 page 返回 403 且 greenWall 求和减 1，空 scope 返回 0/空集合，peer 日志不计入聚合；同时用 Mock 权限仓储构造 `EMPLOYEE` 的 `jrnl:view` 缺行（等价于 `stp`），直接调用 `greenWall` 返回 `FORBIDDEN`/403，且不访问日志、创建人、标签仓储，证明拒绝先于任何读取短路。
- Coverage note: 生产种子矩阵五个职位均为 `hie`/`mng`；MySQL 用例验证真实范围收窄，Mock 用例构造真实拒绝分支，不代表生产职位默认触发；无 HTTP 403 映射断言。

### Requirement: 日志业务异常按统一错误族映射

#### Scenario: 日志失败按操作条件映射
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalErrorMappingApiTest.java::mapsValidationAuthNotFoundConflictAndInternalFamilies
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalErrorMappingApiTest.java::unexpectedFailureDoesNotExposeExceptionOrInternalMessage
- Assertion scope: 各错误族返回对应 HTTP 状态与 code，被拒请求不写入数据；意外异常的500响应不含堆栈、异常类名或内部标记。

#### Scenario: 窗口外改写被拒且与不存在区分
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalErrorMappingApiTest.java::outsideWindowConflictVersusMissingNotFound
- Assertion scope: 窗口外日志改写返回 409、不存在日志返回 404，两者 code 不同且原文保持；`JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites` 在同一用例内并存 409 与 `code(404, rewrite(..., Long.MAX_VALUE, ...))`。

#### Scenario: 历史日志改写被拒且与不存在区分
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalErrorMappingApiTest.java::existingHistoricalLogConflictVersusMissingNotFound
- Assertion scope: D-1 且创建满 24 小时的日志改写为 409、不存在日志为 404；`JournalRecentEditTest.java::existingJournalOlderThanWindowIsRejected`（25 小时，save/rewrite 均 409）与 `JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged`（409 且原文/jt 标签为空）补充数据效果。

#### Scenario: 当天重写是成功而非冲突
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::todayRewriteSucceedsAndKeepsSingleRow
- Assertion scope: 窗口内再次提交返回成功并保持单行、同 id；`todayCreateAndUpdateReuseSameRow` 与 `JournalRecentEditTest.java::todayCreateAndUpdateReuseOneRow` 另断言记录数仍为 1。

#### Scenario: 报告失败不改变原文保存结果
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::reportFailureKeepsSavedBodyAndStatus
- Assertion scope: 保存响应 `saved=true`、`generation.state=FAILED`，原文可查；`JournalServiceTest.java::@DisplayName("后台任务异常：任务内收口为 FAILED，不抛回请求线程")` 与 ReportReadRecoveryMysqlTest.java::authenticatedReadRecoversInterruptedAttemptWithSingleConnection（`lastAttempt=FAILED`）分别覆盖后台收口与读取侧呈现。

#### Scenario: 原文保存失败不触发报告
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::failedJournalWriteDoesNotSubmitReport
- Assertion scope: 写入失败抛业务异常且投递计数为 0；`JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack` 断言 count=0 与 `verifyNoInteractions(reports)`。

### Requirement: 日志按下级范围提供只读列表

#### Scenario: 上级读到下级日志
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::subordinateListExcludesSelfAndHigherPositions
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalControllerTest.java::@DisplayName("下级日志列表：缺省日期与分页交给读取器，响应带创建人姓名与职位")
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::subordinateDefaultWindowUsesInclusiveTenDays
- Assertion scope: team_lead 只读到本人负责的 1 名下属、`total=1`，每条含姓名/职位/日期；controller 断言缺省日期与分页交由读取器并映射响应字段；单元测试断言缺省下级窗口为 today-9 至 today。
- Coverage note: 未断言多页结果与同日按 id 兜底排序（旧计划的 planned 用例 subordinateDefaultTenBusinessDaysEmptyFilterAndTieOrdering 仍不存在）。


#### Scenario: 本人日志不在该列表
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::subordinatePersonAndDateFiltersKeepScopeSelfExclusionAndCounts
- Assertion scope: 同时种本人与下属日志时本人在 total 之外；`subordinateListExcludesSelfAndHigherPositions` 另断言本人与更高职位日志不进入结果（`total=1`）。

#### Scenario: 无下属职位得到空集合
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::subordinateListExcludesSelfAndHigherPositions
- Assertion scope: 员工调用返回 `total=0` 与空集合，不是 403。

#### Scenario: 日期区间非法
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::subordinatePersonAndDateFiltersKeepScopeSelfExclusionAndCounts
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalErrorMappingApiTest.java::malformedSubordinateDateIsRejectedBeforeReading
- Assertion scope: 逆序区间返回 `code(400)`，非法日期格式同样返回400且不调用读取器，不返回无边界全部日志。

#### Scenario: 无查看权
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::subordinateListRejectsNoJournalViewCriterion
- Assertion scope: 该单元用例用 Mock 权限仓储构造 `EMPLOYEE` 的 `jrnl:view` 缺行（等价于 `stp`），调用看下级日志入口返回 `FORBIDDEN`/403，且不访问日志仓储；证明 `JournalAccess.scope` 的拒绝分支可构造并被守护。
- Coverage note: 生产种子矩阵五个职位均为 `hie`/`mng`，该用例通过 Mock 权限矩阵构造真实拒绝分支，不代表生产职位默认会触发；无 HTTP 403 映射断言。

### Requirement: 下级日志按人员日期筛选

#### Scenario: 人员与日期共同过滤
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalMysqlTest.java::subordinatePersonAndDateFiltersKeepScopeSelfExclusionAndCounts
- Assertion scope: 仅返回符合条件的可见非本人日志，员工结果为空且 total 与分页使用同一谓词。
- Coverage note: 关键词+日期、大小写不敏感、`%` 字面量、total 与分页同源、跨页不重复已断言；默认最近十个业务日边界另由 subordinateDefaultWindowUsesInclusiveTenDays 覆盖；空串等价未筛选与同日 id 倒序未单列。


### Requirement: 下级日志摘要整页携带标签

#### Scenario: 单次批量读取与错误边界
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::subordinateJournalTagsAreBatchedAndFailuresRemainVisible
  - [X] pandora_actions/test/api_field/journal_api_test.dart::journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要
- Assertion scope: 一页 3 条只调用一次 `forTargets(JOURNAL, 3 ids)`，空页零交互，批量异常继续抛出；客户端只发出一次列表请求并映射标签 id=9、正文和颜色。

### Requirement: 补写创建的并发唯一与跨日复核

#### Scenario: 两个并发首次补写
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWriteConcurrencyMysqlTest.java::concurrentMissingBackfillHasOneWinner
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillWithoutTagsPreservesWinningContent
- Assertion scope: 1 成功 1 返回 409，胜者正文（与标签）不被后到请求覆盖，记录数为 1。

#### Scenario: 新建期间跨日但仍在补写窗口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalCrossDayPolicyTest.java::createAcrossMidnightInsideBackfillWindowCommits
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::createAcrossMidnightInsideBackfillWindowCommitsAsBackfill
- Assertion scope: 真实事务下业务日推进一天后仍按目标日期创建成功，count=1。
- Coverage note: 这两个用例只断言结果与条数；「创建时刻为本次写入的服务端瞬时、之后按 24 小时窗口可编辑」由 JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow 覆盖。

#### Scenario: 新建期间跨出补写窗口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalCrossDayPolicyTest.java::createAcrossMidnightOutsideWindowRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::createAcrossMidnightOutsideWindowRollsBack
- Assertion scope: 目标日期超出 D-2 时返回 409 且记录数为 0，事务回滚。

#### Scenario: 更新期间跨日
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalCrossDayPolicyTest.java::updateAcrossMidnightInsideEditWindowCommits
- Assertion scope: 修改期间跨业务日界但距创建不足 24 小时，提交成功、正文落库、business_date 与 id 不变；`JournalRecentEditTest.java::updateAcrossMidnightWithinWindowSucceeds` 断言同类路径，`JournalMysqlTest.java::crossingEditWindowDuringWriteRollsBackOriginal` 断言写入中途满 24 小时即 409 且原文与 disabled 不变。

### Requirement: 日志附属写入与评论边界

#### Scenario: 补写后的标签入口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::backfilledJournalTagEditsAllowedWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::journalTagEligibilityUsesCreationWindow
- Assertion scope: 窗口内资格为 true、标签增删成功且正文不变；业务日前移不影响资格，满 25 小时后资格 false 且写入 409、标签关系不变；`tagEligibilitySurvivesMidnightWithinWindow` 与 `backfilledJournalTagEditsRejectedAfterWindow`（`dates.now()+25h`）补充跨日与窗口外边界。

#### Scenario: 历史日志评论
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::historicalJournalCommentsRemainAvailable
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 历史日志可读取与发表评论、正文与标签不变；同目标标签写入 409、资格为 false。
- Coverage note: 「删除本人评论」未在此处断言，由 backend--comment 的既有用例覆盖。

### Requirement: 日志创建可原子设置初始标签

#### Scenario: 创建时带初始标签
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
- Assertion scope: `[b,a,b]` 去重后按请求顺序写为 `[b,a]`，tag_target 的 selection_order 为 1/2，正文/引用/日志行/关系同事务提交且 count=1；`founderAndEmployeeCanSelectExistingTagsOnOwnCreate` 断言创始人与员工均可在本人创建时选择既有标签。

#### Scenario: 无效初始标签整体回滚
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack
- Assertion scope: 返回 400/`VALIDATION_FAILED`，`fields` 定位 `initialTagIds`，journal 与 tag_target 均 0 行，且 `verifyNoInteractions(reports)`。

#### Scenario: 更新传入初始标签
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::updateWithNonEmptyInitialTagsConflicts
- Assertion scope: 目标已存在时携带非空 `initialTagIds` 返回 409，正文与既有标签均不变。
- Coverage note: 未断言「引用编码」在冲突路径上保持不变。

#### Scenario: 旧客户端不误清标签
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::omittedInitialTagsPreserveExistingTags
- Assertion scope: 省略 `initialTagIds` 的更新成功，既有标签既不删除也不重排。

#### Scenario: 并发补写不写标签覆盖
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillDoesNotOverwriteTags
- Assertion scope: 并发补写只有一个创建成功并写入自己的标签，后到请求 409，胜者关系数=1。

#### Scenario: 初始标签不绕过日志创建权限
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalInitialTagMysqlTest.java::initialTagsCannotBypassJournalCreatePermission
- Assertion scope: 无创建资格时携带合法初始标签仍返回 403，journal 与 tag_target 均为 0 行。
- Coverage note: 未断言该 403 路径「不投递报告」。

### Requirement: 日志创建窗口与建后 24 小时编辑窗口

#### Scenario: 今天新建或更新
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::todayCreateAndUpdateReuseSameRow
- Assertion scope: 今天缺失时新建、已有时更新同一条，id/创建人/日期不变且 count=1；`JournalRecentEditTest.java::missingTodayIsCreated` 与 `::todayCreateAndUpdateReuseOneRow` 断言同一契约。

#### Scenario: 补写昨天或前天
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenEditable
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow
- Assertion scope: D-1/D-2 各创建一条并返回成功，创建时刻≈now±60s 且不等于业务日零点；`JournalRecentEditTest.java::backfillCreatesMissingHistoryOnly` 断言只为缺失历史日期创建。

#### Scenario: 补写成功后仍在窗口内
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::backfilledJournalStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::backfilledHistoryStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::journalEditWindowHasInclusiveStartAndExclusiveEnd
- Assertion scope: 补写后 24 小时内再次提交按 id 更新成功，id/创建人/业务日期不变、不产生第二条；标签资格保持 true 且既有标签保留；编辑窗口按毫秒五点覆盖：0ms、1ms、12h、上界前 1ms 均可编辑，满 24h 与上界后 1ms 拒绝。

#### Scenario: 超过建后 24 小时
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::existingJournalOlderThanWindowIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::journalEditWindowRejectsNullAndFutureCreation
- Assertion scope: 满 24/25/30 小时日志按日期与按 id 改写均 409，正文与标签关系不变；`todayJournalOlderThanWindowIsRejected` 覆盖今天日期但创建过久的场景。
- Coverage note: 没有「创始人也不得绕过」的独立用例（仅管理员路径）；拒绝路径未断言「不触发报告」。


#### Scenario: 窗口外与未来日期
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalWritePolicyMysqlTest.java::rejectsOutsideWindowAndFuture
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::futureAndOlderThanBackfillWindowAreRejectedBeforeWriting
- Assertion scope: D-3 及更早、D 之后的新建一律 409 且不写入、不覆盖既有日志。
- Coverage note: D-3 与未来日期 409、count=0、`verify never save` 已断言；缺 D-3 已有日志原文不变与「不投递报告」断言。


#### Scenario: 升级回填历史创建时刻
- Test/check:
  - [X] 核对 pandora_server/src/resources/db/migration/V43__journal_created_at.sql 的 UPDATE journal 与 created_at 非空约束
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::existingJournalOlderThanWindowIsRejected
- Assertion scope: 脚本回填值为业务日减8小时，再将创建时刻改为非空；服务用例以显式旧创建时刻验证编辑窗口拒绝。
- Coverage note: 真实旧表执行 V43 后回填值、历史日及当天编辑资格没有独立迁移用例。
