# Test Plan

<!-- Mapping only. Each concrete test/check locator has its own nested checkbox:
     [X] mapping confirmed valid (existing test/check + assertions); [ ] pending or unconfirmed.
     This is not execution/pass/fail and not automatic full-scenario coverage.
     Add rows or a Coverage note when the scenario needs several tests or has partial coverage. -->

## backend--journal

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

## frontend--field-journal

### Requirement: 补写确认与建后编辑窗口

#### Scenario: 确认补写

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly`
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写语义保存先确认再写入`
- Assertion scope: 保存前出现确认弹窗（标题「确认补写历史日志？」，正文含「保存后 24 小时内仍可编辑」）且 `saveCount` 为 0；确认后只写入一次，初始标签随首次保存提交，成功后显示「补写成功，已保存。」。
- Coverage note: `confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly` 断言的成功后只读属于「创建时刻缺失」的兜底路径；窗口内可编辑由 `backfilledEntryStaysEditableWithinWindow` 覆盖。

#### Scenario: 取消确认

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::cancelBackfillConfirmationKeepsDraftAndSendsNothing`
- Assertion scope: 取消后 `saveCount` 为 0，正文草稿保留，不进入只读视图。

#### Scenario: 补写成功且在窗口内

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::backfilledEntryStaysEditableWithinWindow`
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::补写日期跨到三天前仍可按创建时刻在窗口内保存`
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::补写的本人日志在创建后24小时内可从全文编辑`
- Assertion scope: 替身回传创建时刻且未满 24 小时时，补写成功后页面保留正文输入与保存勾；修改后再保存记录数仍为 1 且正文更新；业务日期跨到 D-3 后仍可保存；全文页显示修改和标签入口。
- Coverage note: 全文页用例断言标签入口，未断言标签增删结果。替身默认不回传创建时刻，`confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly` 仍覆盖旧接口的只读兜底。

#### Scenario: 创建时刻缺失时按今天兜底

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::reopenBackfilledDateShowsReadOnlyFullTextWithTags`
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::初始无改动时保存禁用，输入后启用，改回原文再次禁用`
- Assertion scope: 缺少创建时刻且目标为历史日期时，重开显示只读全文与已有标签，不显示正文输入、保存勾与标签增删入口；今天编辑页仍按可编辑渲染，保存入口随变动启用。
- Coverage note: 第二行只证明今天编辑入口可用，未构造「今天日志缺少创建时刻」的专门用例；历史只读分支由第一行覆盖。

#### Scenario: 超过建后 24 小时

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::existingHistoricalEntryHasNoEditOrTagAffordance`
  - [X] `pandora_actions/test/field/journal/journal_domain_test.dart::旧创建时刻超过24小时时不可编辑`
- Assertion scope: 创建时刻缺失的历史日志只渲染只读正文（出现只读全文与正文文本，正文输入框、保存按钮、「选择标签」与「保存日志」都不出现）；创建满 24 小时的日志 `editableAt` 为 false，早一秒为 true。
- Coverage note: 第一行走无创建时刻的兜底分支，未构造带旧 `createdAt` 的对象，也未加载标签、未断言取消入口；第二行只断言领域判据，不渲染页面。创建时刻晚于当前瞬时的边界由 `journal_domain_test.dart::缺少创建时刻或创建时刻晚于当前瞬时都不可编辑` 覆盖。

#### Scenario: 历史并发冲突

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::conflictReloadsWinnerAndDiscardsBodyReferencesAndTags`
- Assertion scope: 收到 409 后控制器转为只读、草稿换成先成功的正文与引用、初始标签清空，本页输入不覆盖服务端，不显示保存成功。
- Coverage note: 该行是控制器级用例，页面级「该日期已有日志」提示文案与重新读取后的标签展示都未断言。

### Requirement: 编辑器内可切换今天与近两日

#### Scenario: 切换到昨天

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::编辑器内三日切换只换目标日且保留今天草稿`
- Assertion scope: 编辑器内点按「昨天」后页眉日期变为昨天、正文清空，`saveCount` 仍为 0；点回「今天」后页眉恢复、今天的草稿正文恢复。
- Coverage note: `journal-initial-tags` 在今天创建表单同样渲染，不作为「补写表单」的排他证据，本行也不断言它；未逐一点按「前天」，未断言目标日已有日志时的载入分支。

#### Scenario: 切换到已有日志的日期

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::编辑器内切到昨天已有日志时载入对应正文`
- Assertion scope: 编辑器内切到已有日志的日期且窗口内时载入可编辑正文，超窗时载入只读正文与标签。
- Coverage note: 首页摘要的只读全文路由由单独用例覆盖。

### Requirement: 已保存日志提供独立评论区

#### Scenario: 窗口外历史正文只读但可以评论

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalReadOnlyStillAllowsComments`
- Assertion scope: 历史日志显示只读正文与已有标签、没有「修改日志」入口，同时保留评论输入与「发表」动作。
- Coverage note: 该用例的日志不带创建时刻，走「缺少 `createdAt`」的只读兜底；「不能删除评论」由 `annotation_sections_test.dart` 的删除入口用例覆盖，「重触发报告」未断言。

#### Scenario: 当天日志尚未保存

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::unsavedTodayDoesNotSubmitComment`
- Assertion scope: 当天只有本地草稿时，页面渲染正文输入但不出现评论输入与「发表」。
- Coverage note: 只断言界面没有评论入口，未在请求侧断言不会用日期或临时 id 冒充目标。

#### Scenario: 所有日志评论不可删除

- Test/check:
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::journal本人及他人评论均无删除入口，新发表后仍不可删除`
- Assertion scope: 本人与他人的已加载评论都不出现「删除」文案，新发表成功后仍不出现删除入口。
- Coverage note: 「不提供旧接口、逻辑删除或兼容开关回退」无客户端断言，只由不存在客户端删除方法间接保证。

#### Scenario: 评论区布局与刷新

- Test/check:
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::日志评论区共用卡片，刷新为图标，输入框内字数及发表且失败保留`
- Assertion scope: 显示「评论区」标题且不显示「发表评论」标题；刷新为图标按钮（辅助技术名称「刷新评论」）；列表含分隔线；框内显示 4/1000000 且与「发表」同行；提交失败保留输入。
- Coverage note: 「标题与刷新按钮同排」「输入框与列表同属一张卡片」「分隔线为灰色细线」三项未断言，映射依据是上列文本、图标与同行关系。

#### Scenario: 新发表评论待分页

- Test/check:
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::日志新评论独立标记，刷新失败保留，翻页纳入服务端顺序且去重`
- Assertion scope: 新评论显示「已发表」独立标记，刷新失败后仍保留；加载到同 id 后标记消失、按服务端顺序排列且不重复。

### Requirement: 日志支持共享多标签且不写入原文

#### Scenario: 日志标记与引用不同

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::todayTagEditDoesNotChangeBodyReferenceOrReport`
- Assertion scope: 窗口内通过「添加标签」只走标记，保存计数仍为 0，正文不变，页面仍保留修改入口。
- Coverage note: 该用例的日志不带创建时刻，走的是「今天可编辑」兜底路径，未构造窗口内 `createdAt`；也未在请求侧断言「不增加任务引用」与「不启动报告」，只断言没有保存写入且正文不变。

#### Scenario: 历史日志只读标签

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::existingHistoricalEntryHasNoEditOrTagAffordance`
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalJournalShowsTagsWithoutOrdinaryEditing`
- Assertion scope: 窗口外历史日志不显示正文输入、保存按钮、「选择标签」与「保存日志」；已保存标签以文本呈现，且不出现「添加标签」与「修改日志」入口。
- Coverage note: 两行都走「缺少 `createdAt` 的历史日期兜底」，未构造创建时刻已满 24 小时的对象；领域判据由 `journal_domain_test.dart::旧创建时刻超过24小时时不可编辑` 覆盖，页面级超窗只读仍无自动化用例。

### Requirement: 日志按月查看历史

#### Scenario: 新增

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_page_test.dart`
- Assertion scope: 保存后的日志在对应月份月历可查，点击进入全文。
- Coverage note: 未逐条核对该文件断言。

#### Scenario: 按月查看历史

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_page_test.dart`
- Assertion scope: 切换月份并点击已写日期打开全文，返回后保留月份。
- Coverage note: 未逐条核对断言。

#### Scenario: 月历首页无查看全部

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_page_test.dart`
- Assertion scope: 首页不出现「历史日志 · 查看全部」入口，月份切换可用。
- Coverage note: 未逐条核对断言。

#### Scenario: 历史列表直接访问

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_policy_test.dart`
- Assertion scope: 深链进入历史列表按日期倒序分页，窗口外条目只读、窗口内保留编辑资格。
- Coverage note: 未逐条核对断言。

#### Scenario: 未进入不预取历史

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_policy_test.dart`
- Assertion scope: 停留在首页时不请求历史列表，也不呈现加载态。
- Coverage note: 未逐条核对断言。

### Requirement: 正文右上角文字保存仅在变动时启用

#### Scenario: 保存圆形入口与变动状态

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::初始无改动时保存禁用，输入后启用，改回原文再次禁用`
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::保存中显示进度并禁止重复提交`
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用`
- Assertion scope: 只有存在未保存变动时保存启用；改回原样禁用；保存中显示进度且不重复提交；保存成功后保存勾禁用。

### Requirement: 保存成功与报告生成状态分离

#### Scenario: 报告后台生成中

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::报告生成中但原文已保存：正文保留，保存勾灰显并提示生成中`
- Assertion scope: 提示已保存与生成中，正文保留，保存勾灰显，不出现「已生成」。

#### Scenario: 报告任务提交失败

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::报告失败但原文已保存：分别反馈且不保留 dirty`
- Assertion scope: 原文保留并提示已保存、报告未开始，保存结果不改判失败。

#### Scenario: 保存后不丢正文

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::保存中显示进度并禁止重复提交`
- Assertion scope: 保存期间互斥、正文与引用保留，基线按已保存内容更新。
- Coverage note: 该用例只覆盖提交中的互斥与保留，没有单独断言「保存成功后基线更新」，由「初始无改动时保存禁用」的保存后灰显间接覆盖。

#### Scenario: 不伪造已生成

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/field_journal_page_test.dart`
- Assertion scope: 未读取到成功报告时不显示「已生成」，进入页面或刷新后再读取。
- Coverage note: 未逐条核对断言，行保持未确认。

### Requirement: 补写与当天编辑的跨日规则

#### Scenario: 历史补写跨日仍在窗口

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写跨日仍在窗口可提交一次，跨出窗口不发写入且保留草稿`
- Assertion scope: 跨日后目标日仍在新业务日的 D-2 时提交一次成功并写入该日期。
- Coverage note: 该用例提交成功后还断言只读（替身不回传创建时刻），属于「创建时刻缺失」兜底路径；窗口内可编辑由 `backfilledEntryStaysEditableWithinWindow` 覆盖。

#### Scenario: 历史补写跨出窗口

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写跨日仍在窗口可提交一次，跨出窗口不发写入且保留草稿`
- Assertion scope: 跨日后目标日期早于新业务日 D-2 时不发写入，草稿保留。

#### Scenario: 今天编辑跨日

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::跨过东八区日界后保存勾禁用，并给出载入今天入口`
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::历史已有日志只读，今天页跨日后不静默降级为补写`
- Assertion scope: 跨日后保存勾禁用并出现载入今天入口；控制器返回 `dayRolledOver` 且不写入，草稿保留，不转成历史补写。

### Requirement: 日志首页使用本人月历

#### Scenario: 按日期操作

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_policy_test.dart`
- Assertion scope: 点击已有日志按窗口进入可编辑或只读全文，今天缺失进入新建，D-1/D-2 缺失进入确认补写。
- Coverage note: 未逐条核对该文件的点击分支断言，行保持未确认。

#### Scenario: 窗口外空日期

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写`
- Assertion scope: 窗口外空日期只提示不可补写，不提供创建入口。

#### Scenario: 六周小屏日期行可读且可滚动

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏`
- Assertion scope: 日期行高度随字号增大，六周月份在小屏可纵向滚动。

#### Scenario: 普通屏保持一屏

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏`
- Assertion scope: 五周月份在普通屏保持一屏，不需要正文滚动。

#### Scenario: 月历标记

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::savedDateFillTodayBorderSelectedState`
- Assertion scope: 已保存日期有填充、今天有边框、选中态不显示圆角框，草稿不计为已写。

#### Scenario: 月份读取失败

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::monthFailureKeepsSkeletonAndRetry`
- Assertion scope: 读取失败保留骨架并显示可重试错误，不把失败日期显示成未写。

### Requirement: 日志创建选择初始标签

#### Scenario: 创建时选择标签

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly`
- Assertion scope: 创建请求携带两个初始标签的 id 一并提交；该用例的替身不回传创建时刻，故成功后进入兜底只读视图。
- Coverage note: 本行编码的是「创建时刻缺失」的兜底路径；回传创建时刻后保留编辑入口的路径由 `journal_backfill_policy_test.dart::backfilledEntryStaysEditableWithinWindow` 覆盖。

#### Scenario: 标签无效时整体保存失败

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal`
- Assertion scope: 无效初始标签返回字段错误并保留草稿，不显示保存成功。
- Coverage note: 未定位到直接断言该分支的用例，行保持未确认。

#### Scenario: 更新不设置或清空初始标签

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_backfill_policy_test.dart`
- Assertion scope: 更新未携带初始标签时既有标签顺序不变，不被清空。
- Coverage note: 未逐条核对该文件断言。

#### Scenario: 非创建携带初始标签被拒

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::conflictReloadsWinnerAndDiscardsBodyReferencesAndTags`
- Assertion scope: 已存在日志收到 409 后重新读取服务端数据，不显示保存成功。

### Requirement: 月历首页与按日编辑分区

#### Scenario: 首页月历替换编辑器

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState`
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写`
- Assertion scope: 首页直接渲染七列月历、已保存填充与今天边框、选中态；首页不展开大编辑区，窗口外空日期不提供创建。

#### Scenario: 按日期阅读与补写

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_policy_test.dart`
- Assertion scope: 窗口内已有日志进入可编辑全文，窗口外进入只读，缺失进入确认补写，窗口外空日期只说明限制。
- Coverage note: 未逐条核对断言；窗口分支由控制器与后端用例间接覆盖。

#### Scenario: 按日编辑与唯一记录

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::todayEditUpdatesSameJournal`
- Assertion scope: 保存窗口内已有日志更新同一 id，不新建第二条。

#### Scenario: 返回保留月份与选中日期

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::returnKeepsMonthSelectedDateAndDraft`
- Assertion scope: 返回月历保留浏览月份、选中日期与按日草稿，并重新读取该月。

#### Scenario: 首页近三天摘要按日期状态打开

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::recentThreeDaySummaryUsesTodayBackfillReadOnlyBranches`
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::tappingYesterdayWithoutJournalOpensBackfillForm`
- Assertion scope: 点击近三天摘要中的「昨天」「前天」分别调用 `openJournalRead`（`read:yesterday` / `read:daybefore`）；点击「今天」后出现 `JournalEditorPage`；昨天没有日志时点击进入编辑器页。
- Coverage note: 第一行只断言路由调用与编辑器页类型，未渲染只读全文、未区分补写表单与普通编辑器、未断言返回后刷新摘要与窗口内外分支。

#### Scenario: 键盘或小屏或字号放大时的适配

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::smallScreenKeyboardAndTextScaleRemainReachable`
- Assertion scope: 小屏、键盘弹出与大字号下月历与编辑页可滚动，日期与操作可达。

#### Scenario: 不新增底部顶层入口

- Test/check:
  - [ ] `cd pandora_actions && flutter test test/field/journal/journal_calendar_page_test.dart`
- Assertion scope: 日志子页面不新增底部顶层入口，返回后仍停留在原导航层级。
- Coverage note: 所引用文件没有直接断言底部入口数量的用例，行保持未确认。

### Requirement: 日志只有单一正文

#### Scenario: 日志内容构成

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::日期只出现一次且实际位于页眉，正文只有一个输入区`
  - [X] `pandora_actions/test/field/journal/journal_editor_controller_test.dart::当天已有日志：单一正文预填，未改动时保存禁用`
  - [X] `pandora_actions/test/api_field/journal_content_codec_test.dart::无引用时仍以无标题正文保存并可 roundtrip`
- Assertion scope: 编辑器只有一个正文输入区，不渲染「当天工作」「后续计划」两个字段区；已有日志以单一正文预填；保存编码不写入这两个固定标题。

#### Scenario: 已有分段内容兼容

- Test/check:
  - [X] `pandora_actions/test/api_field/journal_content_codec_test.dart::两段旧原文无损合并为单一正文，plan 与引用都不丢`
  - [X] `pandora_actions/test/api_field/journal_content_codec_test.dart::普通旧原文/仿标记整篇作为正文，不被固定标题拆分`
  - [X] `pandora_actions/test/field/journal/journal_read_controller_test.dart::读取成功：得到原文，且只发生读取（无任何写入）`
- Assertion scope: 旧 v1 两段原文按原顺序合并为同一篇正文且旧计划文字与引用均保留；无法识别的旧原文整篇作为正文不被标题拆分；读取旧内容只发生读取、不发生写入。
- Coverage note: 后端原文始终只有 `content` 单字段，两侧用例覆盖编码合并与只读读取；旧内容在 24 小时窗口内仍可编辑由「补写确认与建后编辑窗口」的场景覆盖。
