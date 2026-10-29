# 测试映射

本文件只记录规格场景到测试的映射，不记录运行结果；实际命令、通过与跳过数量见 `verification.md`。

## 1. 后端：任务创建原子写入初始标签

| 规格场景 | 测试 |
|---|---|
| 选中已有标签随创建保存并保序 | `pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags` |
| 重复标识去重且保持首次出现顺序 | 同上；`TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered` 同时校验数据库顺序 |
| 未选标签不建立关系 | `TaskInitialTagTest.java::omittedOrEmptyInitialTagsWriteNoRelations`；`TaskInitialTagMysqlTest.java::omittedInitialTagsCreatesTaskWithoutRelations` |
| 未知或停用标签整体失败 | `TaskInitialTagTest.java::unknownOrDisabledInitialTagFailsBeforeTaskWrite`；`TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask` |
| 标识不是正整数 | `TaskInitialTagTest.java::nonPositiveInitialTagFailsBeforeTaskWrite` |
| 创建权限不因初始标签放宽 | `TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission`：权限拒绝先于标签写入，任务与关系都不留下；`TaskServiceTest`/`TaskPermissionTest` 保留既有创建权限回归 |
| 标签写入失败不留半写任务 | `TaskInitialTagTest.java::relationWriteFailureIsNotReportedAsSuccess`（不以内存替身冒充事务回滚）；真实事务回滚由 `TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget` 验证；MySQL 行锁场景另见 `TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask` |
| 创建时标签校验失败整体回滚 | `TaskInitialTagSqliteTest.java::relationWriteFailureRollsBackTaskAndTagTarget`；`TaskInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBackTask` |
| HTTP 请求把 `initialTagIds` 交给服务层 | `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createPassesInitialTagsToService` |
| 契约包含 `TaskCreateRequest.initialTagIds` | `pandora_server/src/com/pandora/server/tests/TaskCloseContractTest.java::contractIncludesClosureStateAndReviewSemantics` |
| 审计白名单允许 `initialTagCount` | `pandora_server/src/com/pandora/server/tests/AuditDetailPolicyTest.java::knownUsefulKeysAndBaselineAreAllowed` |
| 既有创建、关联、编辑、重提、关闭不回归 | `TaskServiceTest`、`TaskApiTest`、`TaskClosedLifecycleSqliteTest`、`TaskTextLimitHttpTest`、`TagServiceTest` |

## 2. 前端：新建任务标签入口与提交

| 规格场景 | 测试 |
|---|---|
| 多标签保存（既有详情行为） | `pandora_actions/test/field/annotations/annotation_sections_test.dart::连续选择多标签，移除首个再添加时排在末尾` |
| 入口与选中效果 | `pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_exposesExistingTagEntryAndShowsSelection`；截图 `date_editor_visual_test.dart::APP 新建任务标签入口与选中效果 390x844 浅色截图` |
| 只选已有标签且无管理入口 | `task_create_tags_test.dart::newTask_tagPickerOnlySelectsExistingTags` |
| 目录读取失败仍可无标签创建 | `task_create_tags_test.dart::newTask_tagCatalogFailureCanRetryAndCreateWithoutTags` |
| 读取所有分页标签（11+ 页） | `task_create_tags_test.dart::newTask_tagCatalogReadsThroughEleventhPage`：请求页为 0–10，第 11 页标签可选 |
| 空页但 last=false 不无限请求 | `task_create_tags_test.dart::newTask_emptyPageWithMoreStopsAndShowsRetry`：请求停在 0–1，显示分页错误，重试可恢复 |
| 创建失败保留选择并定位字段 | `task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError` |
| 提交中不可修改标签 | `task_create_tags_test.dart::newTask_submittingDisablesTagChanges` |
| 创建请求一次携带标签 | `task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce`；`pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体` |
| 编辑与重提不带初始标签 | `task_detail_api_test.dart::任务创建、编辑关联人、删除全部走生成 DTO 请求体`（PUT 断言）；`apiTaskDetail_resubmitRoundTrip_preservesStoredMinutes`（重提断言） |
| 服务端字段错误映射到标签区 | `task_detail_api_test.dart::任务校验失败把服务端全部字段错误映射到表单字段` |
| 既有创建页交互不回归 | `pandora_actions/test/field/task_detail/task_create_page_test.dart` 全部用例 |
| 日志初始标签复用不回归 | `pandora_actions/test/field/journal/journal_initial_tags_test.dart` 全部用例 |

## 3. 契约与截图

| 验收项 | 证据生成方式 |
|---|---|
| 服务端契约与客户端快照一致 | `TaskCloseContractTest` 导出 `/v3/api-docs` 后与 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 规范化比较 |
| 生成客户端可重复生成 | 在隔离副本中重新运行 `dart run build_runner build`，内容差异只应出现在 `TaskCreateRequest` 的生成代码 |
| 创建页截图 | `date_editor_visual_test.dart` 通过 `RepaintBoundary` 输出到 `.cache/compact-picker-screenshots/`，并复制到本变更 `assets/` |
