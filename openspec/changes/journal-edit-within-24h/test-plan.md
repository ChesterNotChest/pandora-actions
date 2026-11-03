# 测试台账：日志建后 24 小时编辑窗口

## 后端

| Requirement | Scenario | 覆盖状态 | 测试位置 | 验证范围 |
|---|---|---|---|---|
| 日志创建窗口与建后 24 小时编辑窗口 | 今天新建或更新 | 已覆盖 | `JournalWritePolicyMysqlTest.todayCreateAndUpdateReuseSameRow`、`JournalRecentEditTest.todayCreateAndUpdateReuseOneRow` | 同 id、创建人、日期；不产生第二行 |
| 日志创建窗口与建后 24 小时编辑窗口 | 补写昨天或前天 | 已覆盖 | `JournalWritePolicyMysqlTest.backfillYesterdayAndDayBeforeCreatesOnceThenEditable`、`JournalRecentEditTest.backfillCreatesMissingHistoryOnly` | D-1/D-2 各创建一条；再次提交更新同一条 |
| 日志创建窗口与建后 24 小时编辑窗口 | 补写成功后仍在窗口内 | 已覆盖 | `JournalWritePolicyMysqlTest.backfilledHistoryStaysEditableWithinWindow`、`JournalRecentEditTest.backfilledJournalStaysEditableWithinWindow` | 正文可改、标签资格为 true、标签关系保持 |
| 日志创建窗口与建后 24 小时编辑窗口 | 超过建后 24 小时 | 已覆盖 | `JournalRecentEditTest.existingJournalOlderThanWindowIsRejected`、`AnnotationMysqlTest.backfilledJournalTagEditsRejectedAfterWindow` | 409、原文与标签不变 |
| 日志创建窗口与建后 24 小时编辑窗口 | 窗口外与未来日期 | 已覆盖 | `JournalWritePolicyMysqlTest.rejectsOutsideWindowAndFuture`、`JournalRecentEditTest.futureAndOlderThanBackfillWindowAreRejectedBeforeWriting` | D-3、未来日期 409、不写入 |
| 补写创建的并发唯一与跨日复核 | 两个并发首次补写 | 已覆盖 | `JournalWriteConcurrencyMysqlTest.concurrentMissingBackfillHasOneWinner`、`concurrentBackfillDoesNotOverwriteTags` | 一条成功、一条 409、不覆盖先成功正文 |
| 补写创建的并发唯一与跨日复核 | 新建期间跨日但仍在补写窗口 | 已覆盖 | `JournalCrossDayPolicyTest.createAcrossMidnightInsideBackfillWindowCommits`、`JournalRecentEditTest.createAcrossMidnightInsideBackfillWindowCommitsAsBackfill` | 按新业务日复核后仍创建成功 |
| 补写创建的并发唯一与跨日复核 | 新建期间跨出补写窗口 | 已覆盖 | `JournalCrossDayPolicyTest.createAcrossMidnightOutsideWindowRollsBack`、`JournalRecentEditTest.createAcrossMidnightOutsideWindowRollsBack` | 回滚、不产生日志、409 |
| 补写创建的并发唯一与跨日复核 | 更新期间跨日但仍在编辑窗口 | 已覆盖 | `JournalCrossDayPolicyTest.updateAcrossMidnightInsideEditWindowCommits`、`JournalRecentEditTest.updateAcrossMidnightWithinWindowSucceeds` | 提交成功、业务日期与 id 不变 |
| 补写创建的并发唯一与跨日复核 | 更新期间超出编辑窗口 | 已覆盖 | `JournalMysqlTest.crossingEditWindowDuringWriteRollsBackOriginal`、`JournalRecentEditTest.todayJournalOlderThanWindowIsRejected` | 事务中途满 24 小时后回滚、原文保留 |
| 日志附属写入与评论边界 | 补写后窗口内的标签入口 | 已覆盖 | `AnnotationMysqlTest.backfilledJournalTagEditsAllowedWithinWindow`、`journalTagEligibilityUsesCreationWindow`、`tagEligibilitySurvivesMidnightWithinWindow` | 资格 true、增删成功、跨日不失效 |
| 日志附属写入与评论边界 | 超出窗口的标签入口 | 已覆盖 | `AnnotationMysqlTest.backfilledJournalTagEditsRejectedAfterWindow`、`historicalAndClosedTargetsAllowCommentsButNotTags` | 资格 false、409、评论仍可写 |

## 前端

| Requirement | Scenario | 覆盖状态 | 测试位置 | 验证范围 |
|---|---|---|---|---|
| 补写确认与建后 24 小时可编辑 | 确认补写 | 已覆盖 | `test/field/journal/journal_backfill_test.dart`（补写入口与日期选择器）、`field_journal_page_test.dart` | 确认门、只写入一次、成功后仍在窗口内 |
| 补写确认与建后 24 小时可编辑 | 取消确认 | 已覆盖 | `journal_backfill_test.dart`（取消后不写入） | 无请求、无新记录、草稿保留 |
| 补写确认与建后 24 小时可编辑 | 超过建后 24 小时 | 已覆盖 | `journal_backfill_test.dart`（历史已有日志只读）、`journal_editor_controller_test.dart` | 只读全文、无保存入口 |
| 编辑器内可切换今天与近两日 | 切换到昨天 | 已覆盖 | `field_journal_page_test.dart`（`journal-day-switch`、`journal-day-tab-*`） | 切换目标日、草稿按日隔离 |
| 编辑器内可切换今天与近两日 | 切换到已有日志的日期 | 已覆盖 | `journal_backfill_test.dart`、`journal_editor_controller_test.dart` | 窗口内可编辑、超窗只读 |
| 补写与当天编辑的跨日规则 | 历史补写跨日仍在窗口 | 已覆盖 | `journal_editor_controller_test.dart`（东八区跨日组）、`journal_cross_day_policy_test.dart` | 仍可提交一次、成功后窗口内可改 |
| 补写与当天编辑的跨日规则 | 今天编辑跨日 | 已覆盖 | `journal_cross_day_policy_test.dart`、`journal_backfill_test.dart` | 不写入、保留草稿、提示载入今天 |

## 缺口

- 前端没有针对「创建时刻刚好满 24 小时」的纯窗口边界用例，控制器层只覆盖窗口内外两端。
- 服务端 `created_at` 依赖数据库与应用时钟一致；当前只用固定时钟的单元用例覆盖，没有时钟漂移的集成验证。
