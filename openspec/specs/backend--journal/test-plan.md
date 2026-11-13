# backend--journal 测试覆盖

规格：[spec.md](spec.md)


## Current Mapping

### Requirement: 日志按下级范围提供只读列表

#### Scenario: 上级读到下级日志

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::subordinateListExcludesSelfAndHigherPositions
  - [ ] pandora_server/src/com/pandora/server/tests/JournalControllerTest.java::subordinateListCarriesAuthorFacts
- Assertion scope: MySQL 用例断言团队长只读到一名下属、姓名/职位/日期齐全；控制器用例只验证响应映射与缺省参数。未断言「最近十个业务日」的完整窗口与多页排序。 只验证单页响应；没有多页、日期倒序与 id 兜底的执行断言。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 本人日志不在该列表

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::subordinateListExcludesSelfAndHigherPositions
- Assertion scope: 同一日期下同时有本人、下属、上级日志；断言 `total=1` 且只返回下属。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 无下属职位得到空集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::subordinateListExcludesSelfAndHigherPositions
- Assertion scope: 员工调用返回 `total=0`，不是权限拒绝。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 日期区间非法

- Test/check:
  - [ ] 待确定测试定位
- Assertion scope: 新端点复用 `JournalReader.range`，但本轮没有针对 `/subordinates` 的 start>end 或非法日期请求测试。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 无查看权

- Test/check:
  - [ ] 待确定测试定位
- Assertion scope: 当前 `jrnl` 查看矩阵没有任何职位配置为 `stp`；没有可构造的拒绝路径测试。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 日志读写采用日志资源权限

#### Scenario: 查看下级日志

- Test/check:
  - [ ] 待确定测试定位
- Assertion scope: 既有 `hie` 权限行为未在本轮重审；新列表只复用 `JournalAccess.scope`。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 日志业务异常按统一错误族映射

#### Scenario: 日志失败按操作条件映射

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalWritePolicyMysqlTest test`
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalMysqlTest test`
- Assertion scope: 400/403/404/409 在对应分支返回，且不写入被拒请求的数据。
- Coverage note: 表格是跨用例的汇总契约，由两个测试类的多个方法分别覆盖，没有单一用例逐行核对全部错误码；`INTERNAL_ERROR` 仍由既有存储失败用例继承，本变更未新增断言。

#### Scenario: 窗口外改写被拒且与不存在区分

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
- Assertion scope: 窗口外改写返回 409 且原文不变；不存在的日志返回 404，两者 code 不同。

#### Scenario: 历史日志改写被拒且与不存在区分

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::existingJournalOlderThanWindowIsRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
- Assertion scope: D-1 且创建满 24 小时的日志改写返回 409、原文保持；不存在的日志返回 404，两者 code 不同。

#### Scenario: 当天重写是成功而非冲突

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::todayCreateAndUpdateReuseSameRow`
- Assertion scope: 同一天再次提交更新同一条记录并成功，记录数仍为 1。

#### Scenario: 报告失败不改变原文保存结果

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest='*Journal*' test`
- Assertion scope: 原文保存成功时响应 `saved=true`，报告失败通过报告读取呈现，原文可查。
- Coverage note: 报告链路用例不在本变更改动的测试类中，未逐条核对断言，行保持未确认。

#### Scenario: 原文保存失败不触发报告

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest='*Journal*' test`
- Assertion scope: 权限、日期或存储失败时返回对应 code，不返回保存成功，也不投递报告。
- Coverage note: 同上，未逐条核对报告投递断言。

### Requirement: 补写创建的并发唯一与跨日复核

#### Scenario: 两个并发首次补写

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentMissingBackfillHasOneWinner`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillDoesNotOverwriteTags`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillWithoutTagsPreservesWinningContent`
- Assertion scope: 并发补写只产生一条记录，一方 409，先成功写入的正文与标签不被覆盖。

#### Scenario: 新建期间跨日但仍在补写窗口

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::createAcrossMidnightInsideBackfillWindowCommits`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::createAcrossMidnightInsideBackfillWindowCommitsAsBackfill`
- Assertion scope: 保存过程中业务日推进一天后仍按目标日期创建成功，记录数为 1。
- Coverage note: 这两个用例只断言结果与条数；「创建时刻等于本次写入的服务端瞬时」与「随后按窗口可编辑」由真实时钟的 `JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow` 覆盖，跨日链路本身仍不断言时间戳。

#### Scenario: 新建期间跨出补写窗口

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::createAcrossMidnightOutsideWindowRollsBack`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::createAcrossMidnightOutsideWindowRollsBack`
- Assertion scope: 目标日期在写入期间超出 D-2 时返回 409，记录数为 0。

#### Scenario: 更新期间跨日

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::updateAcrossMidnightInsideEditWindowCommits`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::updateAcrossMidnightWithinWindowSucceeds`
- Assertion scope: 修改期间跨过业务日界但距创建不足 24 小时，提交成功、正文落库、业务日期与 id 不变。

### Requirement: 日志附属写入与评论边界

#### Scenario: 补写后的标签入口

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsAllowedWithinWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::journalTagEligibilityUsesCreationWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::tagEligibilitySurvivesMidnightWithinWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejectedAfterWindow`
- Assertion scope: 窗口内资格为 true 且增删成功、正文不变；业务日前移不影响资格；跨过业务日界仍可编辑；超过 25 小时资格为 false 且写入 409、标签关系不变。

#### Scenario: 历史日志评论

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalJournalCommentsRemainAvailable`
- Assertion scope: 只读历史日志仍可读取与发表评论（服务层返回成功），同时标签写入 409、资格为 false；正文保持原文，标签关系不变。
- Coverage note: 两处用例调用服务层而非 HTTP，未断言状态码；「删除本人评论」未在本行断言，由 `backend--comment` 的既有用例覆盖。

### Requirement: 日志创建可原子设置初始标签

#### Scenario: 创建时带初始标签

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalInitialTagMysqlTest test`
- Assertion scope: 创建请求携带两个既有标签时，正文、引用、日志行与两条有序标签关系一起提交，返回标签。
- Coverage note: 未逐条核对该类断言，行保持未确认；「后续增删按 24 小时窗口」由 AnnotationMysqlTest 的窗口用例覆盖。

#### Scenario: 无效初始标签整体回滚

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalInitialTagMysqlTest test`
- Assertion scope: 无效或停用标签返回 `VALIDATION_FAILED`，日志行与标签关系均不写入。
- Coverage note: 未逐条核对该类断言。

#### Scenario: 更新传入初始标签

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalInitialTagMysqlTest test`
- Assertion scope: 目标已存在时再次携带非空初始标签返回 409，正文、引用与既有标签不变。
- Coverage note: 未逐条核对该类断言。

#### Scenario: 旧客户端不误清标签

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalInitialTagMysqlTest test`
- Assertion scope: 省略 `initialTagIds` 的更新成功且既有标签保持不变。
- Coverage note: 未逐条核对该类断言。

#### Scenario: 并发补写不写标签覆盖

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillDoesNotOverwriteTags`
- Assertion scope: 并发补写只有一个创建成功并写入自己的标签，后到请求 409 且不替换首份标签。

#### Scenario: 初始标签不绕过日志创建权限

- Test/check:
  - [ ] `cd pandora_server && ./mvnw.cmd -o -Dtest=JournalInitialTagMysqlTest test`
- Assertion scope: 无创建资格但携带合法初始标签时返回 403，不创建日志或标签关系。
- Coverage note: 未逐条核对该类断言。

### Requirement: 日志创建窗口与建后 24 小时编辑窗口

#### Scenario: 今天新建或更新

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::todayCreateAndUpdateReuseSameRow`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::todayCreateAndUpdateReuseOneRow`
- Assertion scope: 已有今天日志时更新同一条，id、创建人与业务日期不变，正文更新为新提交内容且不新增行；缺行时创建一条并写入日期、创建人与正文。

#### Scenario: 补写昨天或前天

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenEditable`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::backfillCreatesMissingHistoryOnly`
- Assertion scope: D-1/D-2 各创建一条，日期等于目标日，再次提交得到同 id 与同日期，记录数仍为 1。
- Coverage note: 创建时刻的显式断言由 `JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow` 覆盖（接近当前瞬时且不等于业务日零点）；跨日链路本身仍由时钟替身间接覆盖。

#### Scenario: 补写成功后仍在窗口内

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfilledHistoryStaysEditableWithinWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::backfilledJournalStaysEditableWithinWindow`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenEditable`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow`
- Assertion scope: 补写后可按 id 改写，id 不变，标签资格为 true，标签关系保持；`backfillYesterdayAndDayBeforeCreatesOnceThenEditable` 额外断言业务日期等于目标日；`backfillStampsServerInstantAndStaysEditableWithinWindow` 断言创建时刻是本次写入瞬时、改写后不变且正文更新。

#### Scenario: 超过建后 24 小时

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::existingJournalOlderThanWindowIsRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::todayJournalOlderThanWindowIsRejected`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalTagEditsRejectedAfterWindow`
- Assertion scope: 创建满 25 小时的日志按日期与按 id 改写均 409，满 30 小时的今天日志按日期改写 409；标签资格 false 且标签写入 409；3 天夹具与 25 小时标签夹具断言正文与标签关系不变；管理员对窗口外日志按 id 改写同样 409。
- Coverage note: 拒绝路径上未单独断言引用、id、创建人与日期。
- Coverage note: 「创始人也不得绕过」没有独立用例，只由管理员路径覆盖；「不触发报告」没有专门断言。

#### Scenario: 窗口外与未来日期

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::rejectsOutsideWindowAndFuture`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::futureAndOlderThanBackfillWindowAreRejectedBeforeWriting`
- Assertion scope: D-3 与未来日期返回 409，`save` 未被调用，记录数不变。
- Coverage note: 未断言「不触发报告」，也未在 D-3 已有日志上断言原文不变。

#### Scenario: 升级回填历史创建时刻

- Test/check:
  - [ ] `pandora_server/src/resources/db/migration/V43__journal_created_at.sql`
  - [X] `pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged`
- Assertion scope: 迁移按业务日零点减 8 小时回填 `created_at`，随后收紧为 `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`；窗口判定侧由显式 `created_at` 夹具断言超出窗口即 409。
- Coverage note: 迁移文件本身没有自动化用例执行并断言回填结果，第一行是待补的机械检查；历史行落在窗口外由第二行夹具间接体现，回填数值本身未断言；「当前业务日的行回填为当日零点后仍可编辑」也未断言。

### Requirement: 日志记录标识原文日期和创建人

#### Scenario: 读取日志身份与内容

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
- Assertion scope: 读取接口返回标识、原文、业务日期与创建人，原文与提交内容一致；保存响应与读取视图的 `createdAt` 均非空且两者一致，改写后不变。
- Coverage note: 本行覆盖读写与改写前后的 `createdAt` 一致（2 毫秒容差）；「创建时刻等于写入瞬时」由 `JournalCrossDayPolicyTest.java::backfillStampsServerInstantAndStaysEditableWithinWindow` 以 60 秒容差覆盖。

#### Scenario: 创建人不存在

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites`
- Assertion scope: 指向不存在创建人的保存返回 404。
- Coverage note: 未断言记录数或孤立行，只断言状态码；不存在创建人由 `creator_id` 外键与用户存在性校验共同保证。

### Requirement: 下级日志按人员日期筛选

#### Scenario: 人员与日期共同过滤

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::subordinatePersonAndDateFiltersKeepScopeSelfExclusionAndCounts
  - [X] pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::subordinateListExcludesSelfAndHigherPositions
  - [X] pandora_server/src/com/pandora/server/tests/JournalControllerTest.java::subordinateListCarriesAuthorFacts
  - [ ] pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java::subordinateDefaultTenBusinessDaysEmptyFilterAndTieOrdering（planned, 未创建）
- Assertion scope: 人员关键词与日期范围共同过滤后只返回可见非本人日志；本人和更高职位不进入结果；大小写不敏感，`%` 是字面量；逆序日期返回 400；total 与分页同源，跨页内容不重复；HTTP 响应断言 `id`、`creatorId`、`creatorName`、`positionName`、`date`、`total`，未断言正文/摘要。
- Coverage note: `JournalMysqlTest` 受 `PANDORA_MYSQL_TEST=true` 条件启用；`JournalControllerTest` 没有传入/断言 `creatorKeyword`、`start`、`end` 的 HTTP 参数透传，筛选参数在 controller 层的契约未被单独断言。默认最近十个业务日、空串等价未筛选、同日按 id 倒序没有直接断言：`subordinateListExcludesSelfAndHigherPositions` 只在单条今天记录下调用 null 日期，`subordinatePersonAndDateFilters...` 使用显式日期。待创建的计划用例覆盖这三项。

### Requirement: 下级日志摘要整页携带标签

#### Scenario: 单次批量读取与错误边界

- Test/check:
  - [X] pandora_actions/test/api_field/journal_api_test.dart::journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::subordinateJournalTagsAreBatchedAndFailuresRemainVisible
  - [ ] pandora_actions/test/api_field/journal_api_test.dart::下级日志标签 id 被映射（planned, 未创建）
- Assertion scope: 客户端调用 `/api/journals/subordinates` 只发出一次列表请求；服务端一页三条只对当前页 id 调用一次 `forTargets`，有标签/无标签结果正确，空页不查询，批量异常继续抛出；客户端断言 `content`/`colorTagHex`，未断言映射后的 `TagLabel.id`/`tagId`。
- Coverage note: `AnnotationMysqlTest` 受 `PANDORA_MYSQL_TEST=true` 条件启用；`journal_api_test.dart` 的 JSON 带 `tagId`，但测试只断言 `content`/`hex`，标签 id 映射由待创建的计划用例覆盖。
