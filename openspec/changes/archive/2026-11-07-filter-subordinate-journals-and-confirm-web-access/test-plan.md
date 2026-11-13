# Test Plan

Mapping only. `[X]` means the named existing test/check was read and its declared assertions
match the mapping; `[ ]` means the test, mapping, or assertions are pending or unconfirmed.
Checkboxes do not record execution, pass/fail, or recency.

## backend--journal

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

## backend--role-permission

### Requirement: Web 准入不赋予额外服务权限

#### Scenario: 员工登录与受限服务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::employeeCanLoginToAdminConsole
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::employeeAdminLoginIsGrantedWithoutPositionGate
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::employeeWebAdmissionDoesNotGrantCompanyGoalWrites
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::普通业务权限不足不触发退出管理端
- Assertion scope: 员工有效凭据登录管理端得到签发会话和 `ADMISSION_GRANTED`；HTTP 返回同样结果；员工调用公司目标写权限被 `403`；前端遇到普通业务 `FORBIDDEN` 不清除管理端会话、不误报准入拒绝。
- Coverage note: `RolePermissionMysqlTest` 受 MySQL 条件启用；没有单个端到端测试同时完成“Web 登录 + 调受限服务 + 断言 403”，现有覆盖由登录、权限矩阵和 UI 三组测试组合。design/proposal 所述 Web 任务导航退役没有对应 delta Scenario，本计划不把它算作已覆盖；现有 admin 路由/导航测试可作为后续核对入口。

## frontend--field-journal

### Requirement: 下级日志筛选控件

#### Scenario: 空结果后改筛选

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::空列表仍可按人员筛选并重置，条件从第一页生效
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::切换筛选后旧请求不能覆盖新结果
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::320宽放大文字时筛选控件可换行且不溢出
  - [X] pandora_actions/test/api_field/journal_api_test.dart::下级日志人员和日期筛选使用服务端参数而非当前页过滤
  - [ ] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::读取失败后筛选控件仍可用（planned, 未创建）
- Assertion scope: 空态下仍可输入人员关键词并应用，请求从 offset 0 开始；重置后 creatorKeyword/start/end 均为 null；旧筛选响应不能覆盖新结果；320 宽 1.6 字号下开始/结束日期控件仍存在且无溢出异常；API 用例断言 creatorKeyword/start/end/page 走服务端查询参数。
- Coverage note: 日期范围的实际选择/应用、逆序日期提示和分页刷新保留条件没有单独断言；现有失败用例 `读取失败可重试，重试后显示列表` 只断言错误与重试，未断言筛选控件仍可用；这两项由待创建的计划用例覆盖。
