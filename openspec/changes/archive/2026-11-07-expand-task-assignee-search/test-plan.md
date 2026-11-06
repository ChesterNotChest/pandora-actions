# Test Plan

Mapping only. `[X]` means the named existing test/check was read and its declared assertions
match the mapping; `[ ]` means the test, mapping, or assertions are pending or unconfirmed.
Checkboxes do not record execution, pass/fail, or recency.

## backend--task

### Requirement: 关联人扩展关键词匹配

#### Scenario: 扩展匹配不改变授权分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::matchesLiteralPinyinInitialsAndPhone
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::acceptsOneCodePointInsertionDeletionOrReplacementInNameAndAccount
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::shortSymbolsEmptyAndPhoneTyposDoNotBecomeBroadMatches
  - [X] pandora_server/src/com/pandora/server/tests/TaskKeywordMatcherTest.java::matchesPolyphonicReadingsAndInitialsWithoutCombinatorialExpansion
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [X] pandora_server/src/com/pandora/server/tests/LiteralKeywordMysqlTest.java::expandedAssigneeKeywordsPreserveAuthorizationAndPaginationOnMysql
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 全拼、首字母、无声调多音字、姓名插入/替换及账号插入/删除/替换、电话字面匹配通过；单字仍按字面命中，`%`、`_`、空串、电话错字不扩展匹配；MySQL 用例在管理员/外部人员两种身份下断言授权交集、状态/日期交集、total/分页、失效关联与停用账号；SQLite 用例在 `unrestricted=true` 夹具下只证明状态/日期交集与分页一致，不证明授权交集；`keywordMatchesActiveAssignees` 证明失效关联/停用账号不参与；四条摘要 JPQL（含人员查询）的 value/countQuery 含关键词、日期、逻辑删除、我的任务/事件类型片段与排序，但该契约用例未断言 creator/associated 可见范围。
- Coverage note: `LiteralKeywordMysqlTest` 受 `PANDORA_MYSQL_TEST=true` 条件启用；其授权证据来自管理员可见、外部人员 0 结果。姓名删除组合未单列（现有用例覆盖姓名插入/替换与账号插入/删除/替换）。

## frontend--field-task-overview

### Requirement: 搜索提示覆盖关联人扩展匹配

#### Scenario: 拼音或电话搜索

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_visibleList_returnsHome
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::关键词防抖、旧响应隔离、清空重查
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::拼音或电话关键词从第一页请求并保留状态分页（planned, 未创建）
- Assertion scope: 任务总表实际显示“搜索任务、关联人姓名/账号/拼音/电话”；现有测试用中文关键词验证 350ms 防抖、作用域保持 `mine`、旧请求不覆盖新结果、清空后重新请求。
- Coverage note: 现有测试没有单独覆盖拼音/电话输入，也没有断言关键词变化后请求页码为 0、分页状态与关键词共同保留；待创建的计划用例覆盖这两项。提示文案本身由 `pandora_actions/lib/field/features/task_overview/task_overview_page.dart:208` 实现，测试只覆盖渲染结果。
