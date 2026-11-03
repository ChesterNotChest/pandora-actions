# Verification

## Baseline

- 分支：`feat-task-list-apperence`，起点 `ed10fee5`（`origin/dev`）。
- 变更：`align-task-list-fields-with-feishu`（anvil schema）。
- 环境：Windows、Flutter 3.47.4 / Dart 3.13.3、JDK 21、Maven wrapper、OpenSpec CLI 1.14.2、独立 MySQL 8.4 容器（`127.0.0.1:13306`，库 `pandora_ci` / `pandora_test`）。

## Implemented in this round

- 服务端：`GET /api/tasks` 新增 `mineOnly` 与 `eventType`，四个摘要查询（含 countQuery）追加 `MINE_ONLY_FILTER`、`EVENT_TYPE_FILTER`；服务层与控制器透传，旧重载保持默认值。
- 契约：`pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 同步刷新（SHA256 一致），Flutter 生成客户端重新生成。
- 客户端：`OverviewScope` / `OverviewEventType` 替换 `associatedOnly`；任务列表改为飞书五列数据表（名称含标签、截止日期、完成情况、进度备注、负责人），默认「我的任务」，新增事件类型下拉，列宽固定并整表横向滚动。
- 设计系统：新增 `task_overview/task_table/` 令牌与单元格组件，表头/行共用列宽令牌，状态复用 `TaskStatusChip`。
- 入口：首页待审核铃铛路由追加 `scope=visible`，`FieldApp` 解析初始范围。
- 文档：`QUESTIONS.md` 记录 `feat-task-list-apperence-1..8`，并归档到 `openspec/questions/archive/2026-11-03-task-list-fields.md`；主规格 Purpose/CodeArts 段已更新。

## Commands and results

### Passed

- `cd pandora_server && .\mvnw.cmd -B -ntp "-Dtest=TaskApiTest,TaskServiceTest,TaskRepositoryQueryContractTest,TaskSearchSqliteTest,TaskTargetPersonApiTest" test` — 100 tests, 0 failures（含新增 7 个用例）。
- `cd pandora_server && DB_HOST=127.0.0.1 DB_PORT=13306 DB_NAME=pandora_test DB_USER=root .\mvnw.cmd -B -ntp clean verify` — BUILD SUCCESS，1036 tests / 0 failures / 188 skipped（skip 为既有 `PANDORA_MYSQL_TEST` 门控与条件跳过），JaCoCo 报告生成。
- `python scripts/ci/check_contract.py --refresh`（MySQL 容器）— 重新导出契约、重生成客户端；随后 `flutter analyze` 报错 4 处为当时未完成的客户端适配，已修复后复跑分析通过。
- `cd pandora_actions && flutter analyze --no-pub` — No issues found。
- `cd pandora_actions && flutter test --no-pub` — 2874 tests passed。
- `cd pandora_actions && flutter test --no-pub test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light" --dart-define=APP_CAPTURE_OUT=.ci-artifacts/task-list-review` — 输出 `17-task-overview-light.png`、`18-pending-reviews-light.png`；另有 900×700 宽屏截图 `task-overview-feishu-table-wide-v4.png` 供评审。
- `dart format --output=none --set-exit-if-changed lib/field/features/task_overview test/field/task_overview test/api_field/task_overview_api_test.dart` — 0 changed。
- `openspec validate align-task-list-fields-with-feishu --strict` — valid；delta 与 test-plan 的 30 个场景逐一同名对应。

### Not counted as passed

- `dart format --output=none --set-exit-if-changed lib` 与全仓 `lib test tool` — Dart 进程在本机以 `-1073741819`（访问冲突）退出，未产出格式化结果；只对本次改动涉及目录完成格式化检查，不能宣称全仓格式门禁通过。
- `python scripts/ci/check_contract.py`（不带 `--refresh`）— 在未提交工作树上运行时以 `git diff` 判定“漂移”，属于提交前预期行为；契约一致性需在提交后由 CI 或再次运行确认。
- 真机/模拟器验收 — 本机没有连接设备，截图来自 widget 渲染（`RepaintBoundary`，pixelRatio 2），不宣称手机实测通过；深色主题未重新截图。

## Visual and execution limitations

- 截图只覆盖 390×844 浅色与 900×700 宽屏；未覆盖深色主题、系统字体缩放与横屏。
- MySQL 门控用例（`*MysqlTest`）保持跳过，本轮未启用 `PANDORA_MYSQL_TEST=true`；相关行为由 SQLite 集成用例与内存用例覆盖。
- 契约刷新依赖本机 MySQL 容器；容器与库不属于仓库内容。

## Remaining `[ ]` test-plan gaps

- `python scripts/ci/check_contract.py`（“不提供参数时行为不变”行）：提交后在干净工作树运行或由 CI `contract` 门禁执行；本轮未在提交前取得通过结果。

## Archive prerequisites

- `openspec validate align-task-list-fields-with-feishu --strict` 通过。
- `tasks.md` 全部勾选。
- `review.md` 为 `VERDICT: APPROVE`（第三轮独立复核）。
- 用户截图审核：截图已产出（`17-task-overview-light.png`、`18-pending-reviews-light.png`、宽屏图），待用户在聊天中确认。

## Post-archive

- 主规格由 delta 同步；归档后按 `anvil-test-plan` 更新 `backend--task` 与 `frontend--field-task-overview` 的测试台账 sidecar。
- 更新 `openspec/changes/README.md` 归档表。
- 提交并推送 `feat-task-list-apperence`，同步 `origin/dev` 后推送 `dev`。
