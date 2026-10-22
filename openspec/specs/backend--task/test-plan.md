# backend--task 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录 PR #35 新增或直接影响的 Requirement/Scenario；未列出的既有场景未在本轮重审。覆盖状态表示断言是否证明了场景，运行结果另见「最近验证」。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 任务集合读取支持仅本人关联的过滤 | 只返回我关联且不是我创建的任务 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | 服务层断言只保留任务 B；SQLite 实际执行断言创建者与仅创建者身份均被排除。 |
| 任务集合读取支持仅本人关联的过滤 | 关联关系失效后不再出现 | 已覆盖 | [TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | SQLite 实际执行：`task_user.disabled=1` 的任务不进入集合；`total` 同步为 2。 |
| 任务集合读取支持仅本人关联的过滤 | 与状态过滤同时生效 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | 待审核与已驳回即使有有效关联也被排除；进行中与已关闭保留。 |
| 任务集合读取支持仅本人关联的过滤 | 不传参数时行为不变 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations（默认 total=5）<br>::listIncludesTasksAssociatedWithSelfOrSubordinates | 服务层验证默认仍按创建者 ∪ 有效关联人返回；未做页面级回归。 |
| 任务筛选、total 与分页使用同一集合 | 状态、关键词与日期同时 AND | 部分覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::listCombinesStatusKeywordAndRangeWithAnd<br>[TaskRepositoryQueryContractTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java)::associatedOnlyFilterNarrowsVisibilityInSql | 既有 AND 用例不含 `associatedOnly`；契约测试只断言 JPQL 文本，没有把 `associatedOnly` 与关键词/日期一起执行。 |
| 任务筛选、total 与分页使用同一集合 | total 与分页同一集合 | 已覆盖 | [TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations<br>::rangeStatusAndPaginationShareOneSet | SQLite 实际执行 `countQuery` 与取页；断言 `total=2` 且结果两页同源。 |
| 任务集合读取支持关键词过滤 | 关键词跨名称与详情 OR | 待复核 | — | 本轮只新增 `associatedOnly`；既有场景未重审，避免用全套通过推断断言覆盖。 |
| 任务集合读取支持关键词过滤 | 空关键词不搜索 | 待复核 | — | 同上。 |
| 任务集合读取支持关键词过滤 | 百分号与下划线按字面量 | 待复核 | — | 同上。 |
| 任务集合读取支持关键词过滤 | 不搜索创建人姓名 | 待复核 | — | 同上。 |

## 最近验证

- 时间：2026-10-23 00:47 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`F3B5E3D8C01A5124ADC02F7165073EEFCB6400BA10A791AE0A525883A11FFBE0`。
- 命令与环境：`pandora_server/mvnw.cmd "-Dtest=TaskServiceTest,TaskApiTest,TaskRepositoryQueryContractTest,JournalControllerTest,TaskSearchSqliteTest" test`；Java 17，SQLite 内存库；生产 MySQL 未连接。
- 结果：定向套件 79 通过、0 失败、0 跳过（`TaskSearchSqliteTest` 3、`TaskServiceTest` 44、`TaskApiTest` 与 `TaskRepositoryQueryContractTest`、`JournalControllerTest` 3）；见 `reports/view-backend-targeted.log`。
- 限制：MySQL 方言用例未在本轮本地运行；`JournalMysqlTest` 等需 `PANDORA_MYSQL_TEST=true` 且不属本规格。未运行全量后端。
