# backend--task 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的关键词过滤 Requirement/Scenario；未涉及的既有条件未逐条重审。覆盖状态是断言覆盖，不等同于运行通过。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 任务集合读取支持关键词过滤 | 关键词跨名称与详情 OR | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：关键词对名称与详情 OR，大小写不敏感，trim 后生效<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::keywordMatchesNameOrDetailLiterally | Service 原子串和大小写；SQLite 真实执行 JPQL，断言名称与详情各命中一条。 |
| 任务集合读取支持关键词过滤 | 空关键词不搜索 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：空白关键词等价于不搜索 | 纯空白关键词返回全部可见任务，未把空串拼进过滤。 |
| 任务集合读取支持关键词过滤 | 百分号与下划线按字面量 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：% 与 _ 是字面量，不充当通配符<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::keywordMatchesNameOrDetailLiterally | 断言 `%`/`_` 只命中真实包含该字符的任务。 |
| 任务集合读取支持关键词过滤 | 不搜索创建人姓名 | 已覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：不搜索创建人姓名 | 以创建人姓名搜索返回 0；关联人搜索另行覆盖，创建人不单独成为字段。 |
| 任务集合读取支持关键词过滤 | 关联人命中仍须符合权限与状态 | 已覆盖 | [TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::关联人姓名账号模糊匹配，排除无效关系及停用人员，计数和分页一致<br>[TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::集合读取：关键词搜索仍受查看范围约束 | SQLite 断言姓名/账号、大小写、分页 total/last、失效关联与停用账号、状态交集，以及受限查看分支不因姓名命中扩大范围；Service 断言关键词仍受查看范围约束。SQLite 结果不冒充 MySQL 方言验证。 |

## 最近验证

- 时间：2026-10-23 +08:00。
- 版本：`e43a8da` 加本轮工作区修复与测试；本台账与修复同批提交。
- 主 spec SHA256：`8b1b942d80e095e57093147343c6e814de1a3318603415ccfe3b272c797f0c2f`。
- 命令与环境：Windows 10，Java 17.0.11，在 `pandora_server` 下执行 `.\mvnw.cmd -q '-Dtest=TaskSearchSqliteTest' test` 与 `.\mvnw.cmd -q '-Dtest=TaskServiceTest' test`；SQLite 使用类内内存库，不连接开发库或远端。
- 结果：`TaskSearchSqliteTest` 3 项通过、0 失败、0 跳过；`TaskServiceTest` 43 项通过、0 失败、0 跳过。未运行全量后端套件；最新 CI 未设置 `PANDORA_MYSQL_TEST`，MySQL 相关用例被跳过，因此 backend 绿不能作为 MySQL 方言验证。日志：`.cache/pr-review-20261023/reports/logs/backend-targeted-1.log`、`.cache/pr-review-20261023/reports/logs/backend-taskservice.log`。
- 限制或尚未运行项：本台账只证明关键词相关场景；未运行 MySQL 方言、真实 HTTP 与全量后端套件；CI 的 MySQL 用例为跳过，不是通过。
