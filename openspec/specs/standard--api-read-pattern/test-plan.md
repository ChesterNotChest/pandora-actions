# standard--api-read-pattern Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果，运行结果见测试日志与 CI。

## Current Mapping

### Requirement: 读取分场景返回集合摘要与单对象详情两类

#### Scenario: 摘要按场景够用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries
- Assertion scope: 集合读取由仓储直接返回摘要，不额外加载详情字段。

#### Scenario: 非分页读取保持原形状

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 按两端查询的关系读取保持既有形状，不因统一分页合同被改成页对象。

#### Scenario: 详情是该场景的详细获取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::detailCarriesLeaderName
- Assertion scope: 详情补充负责人姓名与状态，字段多于摘要。

#### Scenario: 同一对象标识一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::detailSerializesReviewEligibility
- Assertion scope: 列表与详情使用同一个任务标识，详情投影与列表项可对应。

#### Scenario: 以人员列表与人员详情为例

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::summaryCarriesNoAffiliationFields
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::detailExposesProfileFieldsWithoutAge
- Assertion scope: 人员列表摘要 `UserDtos.Summary` 不包含 departments/teams 归属字段；人员详情返回有效的部门/团队归属投影，并暴露资料字段而不暴露年龄。
- Coverage note: 未用同一个真实请求同时抓取列表项与详情做逐字段对照；摘要与详情形状由各自服务/控制器用例证明。

### Requirement: 集合与详情使用同一资源权限

#### Scenario: 无权对象不入列表

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded
- Assertion scope: 无查看权限的对象不进入集合，即使存在关联关系。

#### Scenario: 详情无权被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::disabledRelationNoLongerGrantsView
- Assertion scope: 关联失效后详情返回 FORBIDDEN，与集合读取同源。

### Requirement: 过滤与排序稳定可复现

#### Scenario: 两次请求顺序一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::sameStatusOrdersByEndTimeThenCreatedTime
- Assertion scope: 同状态下按结束时间、再按创建时间排序，重复请求顺序稳定。

#### Scenario: 跨页不重不漏

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 分页边界遍历稳定，不重复不遗漏。

### Requirement: 内容关键词跨字段 OR 与独立筛选 AND

#### Scenario: 同一关键词在多个内容字段间 OR

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively
- Assertion scope: 关键词对名称与详情做 OR，大小写不敏感，trim 后生效。

#### Scenario: 内容条件与独立筛选 AND

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd
- Assertion scope: 状态、关键词与日期范围之间是 AND。

#### Scenario: 去重、稳定排序与同条件 total

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::statusBoundaryDecidesTheSetBeforeSorting
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::sameStatusOrdersByEndTimeThenCreatedTime
- Assertion scope: 先按条件确定集合再排序，排序稳定；total 与过滤条件一致。
- Coverage note: 未单独断言关键词命中多字段时的去重。

#### Scenario: 空关键词不限制内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listBlankKeywordDoesNotFilter
- Assertion scope: 空白关键词等价于不搜索。

#### Scenario: 特殊字符按字面匹配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::searchSpecialCharactersAreLiteral
- Assertion scope: `%`、`_`、`!` 作为关键词时按字面匹配，`%` 不展开为任意字符、`_` 不展开为单字符通配。
- Coverage note: 覆盖人员搜索；任务侧另有 `TaskServiceTest.listKeywordTreatsPercentAndUnderscoreLiterally`，未把两者合并为一个参数化用例。

#### Scenario: 未声明字段不参与搜索

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively
- Assertion scope: 关键词只匹配名称与详情两个内容字段。
- Coverage note: 该用例断言命中范围，未显式断言「其他字段即使包含关键词也不命中」。

### Requirement: 分页结束、空结果与不存在有明确判据

#### Scenario: 到达末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::lastPageIsExplicit
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::tagPageDistinguishesLastAndOutOfRange
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationJournalTagBoundaryTest.java::tagPageAcceptsSizeBoundary
- Assertion scope: 末页由显式标记给出，不靠条数猜测。标签分页验证首页、末页和越界空页，越界时不读该页；每页 1、2、50、99、100 条时 total 恒为 2，只有每页 1 条的首页仍有下一页。

#### Scenario: 空结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::emptyResultIsSuccess
- Assertion scope: 没有可见对象时返回成功空集合，不是错误。

#### Scenario: 对象不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readMissingDepartmentIsNotFound
- Assertion scope: 详情对不存在对象返回 NOT_FOUND，与空集合区分。

### Requirement: 内部命名不限定，外部资源与分页遵守统一合同

#### Scenario: 命名不同但合同成立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::listReturnsUnifiedEnvelope
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentControllerTest.java::readByUserReturnsRelations
- Assertion scope: 部门集合与用户部门关系使用不同的方法命名，但都返回统一信封与同一分页合同。
