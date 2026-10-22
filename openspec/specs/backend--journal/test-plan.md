# backend--journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本次改变的近三天改写窗口及其错误边界；未涉及的历史查询、权限矩阵和报告衔接行未逐条重审。覆盖状态是断言覆盖，不等同于运行通过。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 日志近三天可改写、窗口外只读 | 近三天重写 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::allowsAllThreeDaysAndKeepsOriginalIdentity<br>[JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites | 单元测试逐一走今天、昨天、前天，断言保留原 id/创建人/日期；MySQL 测试在最新 CI 报告 `Tests run: 9, Skipped: 9`，未执行，不能作为真实事务通过证据。 |
| 日志近三天可改写、窗口外只读 | 窗口外不可编辑 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rejectsFutureOldMissingAndDeletedHistoryBeforeWriting | 断言 D-3、未来日期返回冲突，且在任何写入/恢复前拒绝。 |
| 日志近三天可改写、窗口外只读 | 过去日期缺失或删除 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rejectsFutureOldMissingAndDeletedHistoryBeforeWriting<br>[JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::resubmitRestoresDeletedTodayWithSameIdentityAndGuards | 单元测试断言缺失/已删除的过去日期冲突且不调用 `lockOrCreate`；MySQL 相关用例在最新 CI 被跳过，不构成数据库层验证。 |
| 日志近三天可改写、窗口外只读 | 跨日校验 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rechecksWindowAfterLockAcrossMidnight<br>::rejectsNewJournalCreatedAcrossMidnight<br>[JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::crossingMidnightDuringWriteRollsBackOriginal | 单元测试覆盖行锁后 D-2→D-3 越界回滚，以及今天新建在跨零点后仍位于三天窗口内但已不属于当前业务日时拒绝；MySQL 用例在最新 CI 被跳过，事务回滚仍未被真实数据库执行证明。 |
| 日志 STATE_CONFLICT 映射 | 窗口外改写被拒且与不存在区分 | 已覆盖 | [JournalRecentEditTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java)::rejectsFutureOldMissingAndDeletedHistoryBeforeWriting | 窗口外日期返回业务冲突；不存在的日志 id 返回 not found，两类 code 不同。 |

## 最近验证

- 时间：2026-10-23 +08:00。
- 版本：`7ee24bc` 及本轮文档修正；本台账随文档修正提交，不改历史作者或归档。
- 主 spec SHA256：`4e50eb8a2b009be19c4259f57e4c9b41d46d9c3fa16a402e2dad5346ba9e640a`。
- 命令与环境：Windows 10，Java 17.0.11，在 `pandora_server` 下执行 `.\mvnw.cmd -q '-Dtest=JournalRecentEditTest,TaskSearchSqliteTest' test`；`JournalRecentEditTest` 为 Mockito 纯单元测试，不连接数据库。
- 结果：`JournalRecentEditTest` 4 项通过、0 失败、0 跳过（Surefire；同命令中 `TaskSearchSqliteTest` 3 项通过）；最新 CI 的 `JournalMysqlTest` 报告 **`Tests run: 9, Skipped: 9`**（`PANDORA_MYSQL_TEST` 未设置），并未执行；因此 backend 绿不能作为 MySQL 方言或真实事务通过证据。CI 报告证据：`.cache/pr-review-20261023/reports/logs/backend-reports-39819128385/pandora_server/target/surefire-reports/com.pandora.server.tests.JournalMysqlTest.txt`。
- 限制或尚未运行项：未运行全量后端套件；MySQL 方言与真实事务在本轮本地和最新 CI 均未执行（CI 跳过）；未追踪 Jenkins。
