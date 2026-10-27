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

## 最近验证

### 2026-10-23 合并后定向验证（PR #35 × dev）

- 时间：2026-10-23 02:22 +08:00（本地定向，非全量）。
- 版本：合并 `origin/dev@c849f803` 后的工作树；提交后见本分支 merge commit。
- 主 spec SHA256：`194ACC4D97138DEEF73A795EAE3656051B1C186DCA2D711851BC67706007B526`。
- 命令与环境：`pandora_server/mvnw.cmd "-Dtest=TaskServiceTest,TaskApiTest,TaskRepositoryQueryContractTest,JournalControllerTest,TaskSearchSqliteTest,JournalRecentEditTest" test`；Java 17，SQLite 内存库；生产 MySQL 未连接。
- 结果：6 个类合计 84 通过、0 失败、0 跳过；本规格相关 `TaskServiceTest` 44、`TaskApiTest` 23、`TaskRepositoryQueryContractTest` 6、`TaskSearchSqliteTest` 4（含 `associatedOnly` 与关键词关联人两组）。日志：`.cache/integrate-pr32-pr35-20261023/view-backend-targeted.log`。
- 限制：合并后定向运行覆盖 `associatedOnly` 与关键词的既有断言；`associatedOnly` 与关键词/日期三者同时执行的组合仍无独立用例，保留「部分覆盖」。MySQL 方言、真实 HTTP 与全量后端套件未在本轮本地运行。

### 2026-10-23 dev #31 既有验证

- 时间：2026-10-23 +08:00。
- 版本：`e43a8da` 加本轮工作区修复与测试；本台账与修复同批提交。
- 主 spec SHA256：`8b1b942d80e095e57093147343c6e814de1a3318603415ccfe3b272c797f0c2f`（#31 合并前内容）。
- 命令与环境：Windows 10，Java 17.0.11，在 `pandora_server` 下执行 `.\mvnw.cmd -q '-Dtest=TaskSearchSqliteTest' test` 与 `.\mvnw.cmd -q '-Dtest=TaskServiceTest' test`；SQLite 使用类内内存库，不连接开发库或远端。
- 结果：`TaskSearchSqliteTest` 3 项通过、0 失败、0 跳过；`TaskServiceTest` 43 项通过、0 失败、0 跳过。未运行全量后端套件；最新 CI 未设置 `PANDORA_MYSQL_TEST`，MySQL 相关用例被跳过，因此 backend 绿不能作为 MySQL 方言验证。日志：`.cache/pr-review-20261023/reports/logs/backend-targeted-1.log`、`.cache/pr-review-20261023/reports/logs/backend-taskservice.log`。
- 限制或尚未运行项：本台账只证明关键词相关场景；未运行 MySQL 方言、真实 HTTP 与全量后端套件；CI 的 MySQL 用例为跳过，不是通过。

### 2026-10-23 PR #35 既有验证

- 时间：2026-10-23 00:47 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`F3B5E3D8C01A5124ADC02F7165073EEFCB6400BA10A791AE0A525883A11FFBE0`（#35 合并前内容）。
- 命令与环境：`pandora_server/mvnw.cmd "-Dtest=TaskServiceTest,TaskApiTest,TaskRepositoryQueryContractTest,JournalControllerTest,TaskSearchSqliteTest" test`；Java 17，SQLite 内存库；生产 MySQL 未连接。
- 结果：定向套件 79 通过、0 失败、0 跳过（`TaskSearchSqliteTest` 3、`TaskServiceTest` 44、`TaskApiTest` 与 `TaskRepositoryQueryContractTest`、`JournalControllerTest` 3）；见 `reports/view-backend-targeted.log`。
- 限制：MySQL 方言用例未在本轮本地运行；`JournalMysqlTest` 等需 `PANDORA_MYSQL_TEST=true` 且不属本规格。未运行全量后端。

## 2026-10-23 本人创建且关联的任务

- `associatedOnly=true` 只要求本人有效关联，不再排除本人创建；状态、权限范围、关键词与日期交集保持原筛选。
- `TaskServiceTest::associatedOnlyKeepsMyApprovedAssociations` 与 `TaskSearchSqliteTest::associatedOnlyFiltersCreatorStatusAndDisabledRelations` 验证本人创建且关联的任务被包含，取页与总数一致；仅创建未关联、失效关联与未通过状态仍被排除。
- `calendar_api_test.dart` 新增本人创建且关联任务的客户端保留断言，继续检查请求中的状态与关联过滤参数。

## 2026-10-24 删除受任务状态约束

- `TaskDeletionTest::pendingReviewTaskCannotBeDeleted`、`TaskDeletionTest::rejectedTaskCannotBeDeleted` 覆盖待审核与已驳回：均返回 `STATE_CONFLICT`，记录仍可读取、`disabled` 未被写入、状态不变。
- 进行中（`authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt`）与已关闭（`closedTaskCanStillBeLogicallyDeleted`）可删沿用既有用例；无权（`employeeCannotDeleteAnotherCreatorsTask`）仍是 `FORBIDDEN`，不受状态门槛影响。
- 运行：`./mvnw.cmd -q test -Dtest=TaskDeletionTest` → 6 通过、0 失败。未运行全量后端。
