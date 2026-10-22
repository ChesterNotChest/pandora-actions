# backend--journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录 PR #35 新增的下级日志列表要求；未列出的既有场景未在本轮重审。覆盖状态表示断言是否证明了场景，运行结果另见「最近验证」。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 日志按下级范围提供只读列表 | 上级读到下级日志 | 部分覆盖 | [JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::subordinateListExcludesSelfAndHigherPositions<br>[JournalControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalControllerTest.java)::subordinateListCarriesAuthorFacts | MySQL 用例断言团队长只读到一名下属、姓名/职位/日期齐全；控制器用例只验证响应映射与缺省参数。未断言「最近十个业务日」的完整窗口与多页排序。 |
| 日志按下级范围提供只读列表 | 本人日志不在该列表 | 已覆盖 | [JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::subordinateListExcludesSelfAndHigherPositions | 同一日期下同时有本人、下属、上级日志；断言 `total=1` 且只返回下属。 |
| 日志按下级范围提供只读列表 | 无下属职位得到空集合 | 已覆盖 | [JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::subordinateListExcludesSelfAndHigherPositions | 员工调用返回 `total=0`，不是权限拒绝。 |
| 日志按下级范围提供只读列表 | 日期区间非法 | 未覆盖 | — | 新端点复用 `JournalReader.range`，但本轮没有针对 `/subordinates` 的 start>end 或非法日期请求测试。 |
| 日志按下级范围提供只读列表 | 无查看权 | 未覆盖 | — | 当前 `jrnl` 查看矩阵没有任何职位配置为 `stp`；没有可构造的拒绝路径测试。 |
| 日志按下级范围提供只读列表 | 分页 total 与排序同源 | 部分覆盖 | [JournalControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalControllerTest.java)::subordinateListCarriesAuthorFacts | 只验证单页响应；没有多页、日期倒序与 id 兜底的执行断言。 |
| 日志读写采用日志资源权限 | 查看下级日志 | 待复核 | — | 既有 `hie` 权限行为未在本轮重审；新列表只复用 `JournalAccess.scope`。 |

## 最近验证

- 时间：2026-10-23 00:47 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`81A0896C49B474C64C27826A17B2F9C7B924A5CA12F76A5A06BE9F2D8276AF08`。
- 命令与环境：`pandora_server/mvnw.cmd "-Dtest=TaskServiceTest,TaskApiTest,TaskRepositoryQueryContractTest,JournalControllerTest,TaskSearchSqliteTest" test`；其中 `JournalControllerTest` 3 通过、0 失败、0 跳过。`JournalMysqlTest` 在本轮默认环境未运行（`PANDORA_MYSQL_TEST` 未设置，CI 亦跳过）。
- 结果：控制器映射用例通过；MySQL 用例的断言只按代码复核，未宣称本机通过。
- 限制：真实 MySQL、多页/默认十日窗口、非法日期与无查看权路径未运行。
