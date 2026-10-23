# backend--journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：并入 PR #35 新增的下级日志列表要求与 dev #31 的近三天改写窗口及其错误边界；未列出的既有场景未在本轮重审。覆盖状态表示断言是否证明了场景，运行结果另见「最近验证」。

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
| 日志近三天可改写、窗口外只读 | 近三天重写 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::allowsAllThreeDaysAndKeepsOriginalIdentity<br>[JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites | 单元测试逐一走今天、昨天、前天，断言保留原 id/创建人/日期；MySQL 测试在最新 CI 报告 `Tests run: 9, Skipped: 9`，未执行，不能作为真实事务通过证据。 |
| 日志近三天可改写、窗口外只读 | 窗口外不可编辑 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rejectsFutureOldMissingAndDeletedHistoryBeforeWriting | 断言 D-3、未来日期返回冲突，且在任何写入/恢复前拒绝。 |
| 日志近三天可改写、窗口外只读 | 过去日期缺失或删除 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rejectsFutureOldMissingAndDeletedHistoryBeforeWriting<br>[JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::resubmitRestoresDeletedTodayWithSameIdentityAndGuards | 单元测试断言缺失/已删除的过去日期冲突且不调用 `lockOrCreate`；MySQL 相关用例在最新 CI 被跳过，不构成数据库层验证。 |
| 日志近三天可改写、窗口外只读 | 跨日校验 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rechecksWindowAfterLockAcrossMidnight<br>::rejectsNewJournalCreatedAcrossMidnight<br>[JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::crossingMidnightDuringWriteRollsBackOriginal | 单元测试覆盖行锁后 D-2→D-3 越界回滚，以及今天新建在跨零点后仍位于三天窗口内但已不属于当前业务日时拒绝；MySQL 用例在最新 CI 被跳过，事务回滚仍未被真实数据库执行证明。 |
| 日志 STATE_CONFLICT 映射 | 窗口外改写被拒且与不存在区分 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rejectsFutureOldMissingAndDeletedHistoryBeforeWriting | 窗口外日期返回业务冲突；不存在的日志 id 返回 not found，两类 code 不同。 |

## 最近验证

### 2026-10-23 合并后定向验证（PR #35 × dev）

- 时间：2026-10-23 02:22 +08:00（本地定向，非全量）。
- 版本：合并 `origin/dev@c849f803` 后的工作树；提交后见本分支 merge commit。
- 主 spec SHA256：`BB0D18D9D6491B13AD9F8CE41B0F9C46E6B0EA793B149B1C4BAC5006F820873C`。
- 命令与环境：合并后执行 `pandora_server/mvnw.cmd "-Dtest=TaskServiceTest,TaskApiTest,TaskRepositoryQueryContractTest,JournalControllerTest,TaskSearchSqliteTest,JournalRecentEditTest" test`；Java 17，SQLite 内存库；生产 MySQL 未连接。
- 结果：本规格相关 `JournalControllerTest` 3 通过、`JournalRecentEditTest` 4 通过；同命令 6 个类合计 84 通过、0 失败、0 跳过。`JournalMysqlTest` 默认环境仍未运行。日志：`.cache/integrate-pr32-pr35-20261023/view-backend-targeted.log`。
- 限制：真实 MySQL、多页/默认十日窗口、非法日期与无查看权路径未运行。

### 2026-10-23 dev #31 既有验证

- 时间：2026-10-23 +08:00。
- 版本：`7ee24bc` 及本轮文档修正；本台账随文档修正提交，不改历史作者或归档。
- 主 spec SHA256：`4e50eb8a2b009be19c4259f57e4c9b41d46d9c3fa16a402e2dad5346ba9e640a`（#31 合并前内容）。
- 命令与环境：Windows 10，Java 17.0.11，在 `pandora_server` 下执行 `.\mvnw.cmd -q '-Dtest=JournalRecentEditTest,TaskSearchSqliteTest' test`；`JournalRecentEditTest` 为 Mockito 纯单元测试，不连接数据库。
- 结果：`JournalRecentEditTest` 4 项通过、0 失败、0 跳过（Surefire；同命令中 `TaskSearchSqliteTest` 3 项通过）；最新 CI 的 `JournalMysqlTest` 报告 **`Tests run: 9, Skipped: 9`**（`PANDORA_MYSQL_TEST` 未设置），并未执行；因此 backend 绿不能作为 MySQL 方言或真实事务通过证据。CI 报告证据：`.cache/pr-review-20261023/reports/logs/backend-reports-39819128385/pandora_server/target/surefire-reports/com.pandora.server.tests.JournalMysqlTest.txt`。
- 限制或尚未运行项：未运行全量后端套件；MySQL 方言与真实事务在本轮本地和最新 CI 均未执行（CI 跳过）；未追踪 Jenkins。

### 2026-10-23 PR #35 既有验证

- 时间：2026-10-23 00:47 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`81A0896C49B474C64C27826A17B2F9C7B924A5CA12F76A5A06BE9F2D8276AF08`（#35 合并前内容）。
- 命令与环境：`pandora_server/mvnw.cmd "-Dtest=TaskServiceTest,TaskApiTest,TaskRepositoryQueryContractTest,JournalControllerTest,TaskSearchSqliteTest" test`；其中 `JournalControllerTest` 3 通过、0 失败、0 跳过。`JournalMysqlTest` 在本轮默认环境未运行（`PANDORA_MYSQL_TEST` 未设置，CI 亦跳过）。
- 结果：控制器映射用例通过；MySQL 用例的断言只按代码复核，未宣称本机通过。
- 限制：真实 MySQL、多页/默认十日窗口、非法日期与无查看权路径未运行。

## PR #37 批量标签回归（2026-10-23）

新增整页有序 tags：`AnnotationMysqlTest::subordinateJournalTagsAreBatchedAndFailuresRemainVisible` 覆盖单次当前页查询、空页零查询与真实失败边界。
执行结果见 `openspec/verification/2026-10-23-pr37-review-followup.md`，旧运行记录仅适用于历史版本。
