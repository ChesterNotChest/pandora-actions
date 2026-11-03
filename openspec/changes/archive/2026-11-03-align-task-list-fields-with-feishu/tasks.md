# Tasks

## 1. 服务端过滤与契约

- [X] 1.1 `TaskRepository` 增加 `MINE_ONLY_FILTER` 与 `EVENT_TYPE_FILTER`，并接入四条摘要查询的 value 与 countQuery；验证：`TaskRepositoryQueryContractTest::allSummaryQueriesCarryMineAndEventTypeFragments`（`backend--task` / 任务集合读取支持我的任务与事件类型过滤 / 组合条件与总数同源）。
- [X] 1.2 `TaskService.list` 增加 `mineOnly`/`eventType` 重载与组合分支，保留旧重载委托默认值；验证：`TaskServiceTest::mineOnlyAndEventTypeNarrowTheCollection` 与 `mineOnlyComposesWithOtherFiltersWithoutWideningScope`（同场景「我的任务只含我创建或我关联」「我的任务与事件类型组合」）。
- [X] 1.3 `TaskController` 暴露可选 `mineOnly` 与 `eventType` 参数；验证：`TaskApiTest::listPassesMineOnlyAndEventTypeToService`、`listDefaultsMineOnlyAndEventType`、`unknownEventTypeIsValidationFailure`（同场景「未知事件类型被拒绝」「不提供参数时行为不变」）。
- [X] 1.4 假仓储与受影响测试同步新签名，并用真实 SQLite 校验 JPQL；验证：`TaskSearchSqliteTest::mineOnlyAndEventTypeFilterInSql` 与全量 `mvnw clean verify` 通过（`backend--task` / 我的任务只含我创建或我关联）。
- [X] 1.5 刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 并重新生成 Flutter 客户端，两份快照哈希一致；验证：`python scripts/ci/check_contract.py`（提交后运行）与 `git diff` 仅含新增参数。

## 2. 客户端数据层

- [X] 2.1 `TaskOverviewRepository` 增加 `OverviewScope`/`OverviewEventType`，`loadPage` 以范围与事件类型替代 `associatedOnly`；验证：`task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true`（`frontend--field-task-overview` / 事件类型筛选 / 只看个人事件）。
- [X] 2.2 `TaskOverviewApiRepository` 映射 `mineOnly` 与 `eventType=PERSONAL|COMPANY`，保持时间区间换算；验证：`task_overview_api_test.dart::范围、事件类型与业务时区日期筛选完整传给服务端，支持跨月周界和重置`（同能力 / 分类下拉组合筛选 / 业务时区与周月边界）。

## 3. 任务表与页面

- [X] 3.1 新增 `task_table/task_table_tokens.dart` 与 `task_table.dart`：五列固定列宽、表头与行同滚、进度备注两行省略、行底色低饱和叠加；验证：`task_table_test.dart::表头与数据行共用同一组列宽令牌`、`完成情况复用统一状态胶囊并显示完整状态名称`、`窄屏下表格保持固定列宽并可横向滚动`（同能力 / 飞书字段数据表 / 左右滑动访问负责人列、任务数据表视觉令牌 / 令牌变化一处生效）。
- [X] 3.2 任务列表页改用五列表格与状态/范围/事件类型/时间四个下拉，默认「我的任务」+「全部类型」，重置恢复默认；验证：`task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图`、`标签与负责人余量准确显示 +n`、`完成情况显示真实状态，待关闭不被显示为已完成`、`补充信息失败保留名字和标签并明确提示`（同能力 / 飞书字段数据表各场景）。
- [X] 3.3 首页待审核入口以 `scope=visible` 打开并预选审核队列，`FieldApp` 解析初始范围；验证：`home_review_entry_test.dart::授权总数>0：轻量探针启用铃铛，进入总表预选审核队列` 与 `普通打开任务总表仍默认全选，不携带 status 查询`（同能力 / 待审核入口复用任务总表并预选状态）。
- [X] 3.4 状态筛选仍为并集、全灭不请求，未知初始状态回退全选；验证：`task_overview_page_test.dart::状态多选并集，全灭不请求并提示，重新选中从第一页读` 与 `home_review_entry_test.dart::pendingPreset_unknownStatusFallsBackToAll`、`pendingPreset_knownAndUnknown_keepsKnownOnly`（同能力 / 状态标签并集筛选）。

## 4. 截图与回归

- [X] 4.1 页面目录更新任务列表假数据（标签、详情、负责人），输出 390 宽任务列表与待审核截图供用户审核；验证：`flutter test --no-pub test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light" --dart-define=APP_CAPTURE_OUT=.ci-artifacts/task-list-review` 产出 `17-task-overview-light.png` 与 `18-pending-reviews-light.png`。
- [X] 4.2 全量前端回归与静态分析通过；验证：`flutter analyze --no-pub`（无问题）与 `flutter test --no-pub`（2874 项通过）。
- [X] 4.3 决策歧义记录到 `QUESTIONS.md` 并归档到 `openspec/questions/archive/2026-11-03-task-list-fields.md`；验证：编号 `feat-task-list-apperence-1` 至 `-8` 与实现一致。

## Workflow follow-up

- 官方 verify 后归档变更，主规格由 delta 同步。
- 归档后运行 `anvil-test-plan`，更新 `backend--task` 与 `frontend--field-task-overview` 的测试台账 sidecar。
- 更新 `openspec/changes/README.md` 归档表。
- 提交并推送 `feat-task-list-apperence`，同步最新 `origin/dev` 后推送 `dev`。
