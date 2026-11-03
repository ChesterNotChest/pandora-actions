# Verification

## Baseline

- 分支：`feat-task-list-apperence`，本轮开始前 HEAD `2a97fb15`；已 `git fetch --all --prune` 并合并 `origin/dev@1a0a7915`（PR #56），合并提交 `fa6e4411`。
- 变更：`fix-task-list-scope-and-status-recheck`（spec-driven）。
- 环境：Windows、Flutter 3.47.4 / Dart 3.13.3；未修改服务端、契约或生成客户端。

## Implemented in this round

- `TaskOverviewPage` 增加 `allowScopeChange`（默认 `false`）；普通入口不渲染范围菜单，范围固定「我的任务」；审核入口（`scope=visible`）保留范围切换。重置恢复入口初始范围。
- `TaskOverviewApiRepository` 以详情最终状态复核 `statuses`，不匹配时不返回该条；页面追加结果前按当前 `_selected` 再复核一次。
- `FieldApp` 仅对审核路由启用范围切换；页面目录的待审核截图传入同一上下文。
- 根 `QUESTIONS.md` 修正 `feat-task-list-apperence-4`，新增 `-9`（普通列表不得扩大范围）与 `-10`（详情状态复核）。

## Commands and results

### Passed

- `cd pandora_actions && dart format --output=none --set-exit-if-changed lib/field/features/task_overview lib/field/field_app.dart test/field/task_overview test/field/home test/api_field/task_overview_api_test.dart test/field/page_catalog/all_app_pages_capture.dart` — `Formatted 20 files (0 changed)`。
- `cd pandora_actions && flutter analyze --no-pub` — `No issues found!`（110.8s）。
- `cd pandora_actions && flutter test --no-pub --concurrency=1 test/field/task_overview test/field/home/home_review_entry_test.dart test/api_field/task_overview_api_test.dart` — **36 项通过，0 失败**；含新增 `task_overview_page_test.dart::详情状态与摘要不一致时按已选状态复核，不显示在错误筛选结果中` 与 `task_overview_api_test.dart::详情状态与摘要不一致时按所选状态复核，不放回错误筛选结果`。
- `cd pandora_actions && flutter test --no-pub --concurrency=1 test/field/navigation/field_page_slots_api_injection_test.dart test/field/page_catalog/all_app_pages_capture.dart` — **4 项通过，0 失败**（页面目录浅色与深色均通过）。
- `cd pandora_actions && flutter test --no-pub` — **2879 项通过，0 失败**（全量前端回归）。
- `cd pandora_actions && flutter test --no-pub test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light" --dart-define=APP_CAPTURE_OUT=.ci-artifacts/task-list-review-v5` — 1 项通过；输出 `17-task-overview-light.png`、`18-pending-reviews-light.png`。
- `openspec validate fix-task-list-scope-and-status-recheck --strict` — `Change 'fix-task-list-scope-and-status-recheck' is valid`。

### Screenshots

- `assets/task-overview-390x844-light.png`（原始输出 `.ci-artifacts/task-list-review-v5/17-task-overview-light.png`）：普通任务列表，筛选行只有状态与事件类型，没有范围菜单。
- `assets/pending-reviews-390x844-light.png`（原始输出 `.ci-artifacts/task-list-review-v5/18-pending-reviews-light.png`）：待审核入口，保留「范围 · 全部可见」下拉，状态预选两项。
- `assets/task-overview-wide.png`（原始输出 `.ci-artifacts/task-overview-feishu-table-wide-v4.png`）：五列表格宽屏结果。
- 另有 `.ci-artifacts/task-overview-feishu-table-v4.png` 与 `task-overview-feishu-table-scrolled-v4.png` 重新生成并人工查看。

### Not counted as passed

- 2026-11-03 用户要求归档本变更；据此完成归档，不再保留截图待确认项。
- 未运行后端套件或真机/模拟器验收；后端本轮无改动，前端结果为全量 Widget 测试与 Widget 渲染截图，不宣称手机实测通过。
- 深色主题只有页面目录截图（同次运行通过），未单独核对任务列表深色细节。

## Remaining gaps

- 无已知功能缺口；`frontend--field-task-overview` 测试台账已按 `anvil-test-plan` 更新。
- 上一轮已归档变更的验证记录中「截图待确认」表述不追改；本轮以用户归档指令收口。

## 归档结果

- 2026-11-03 使用官方 `openspec archive fix-task-list-scope-and-status-recheck --yes` 归档为 `2026-11-03-fix-task-list-scope-and-status-recheck`，同步 `frontend--field-task-overview` 主规格 4 个 MODIFIED 需求（新增 2 个场景）。
- 主规格测试台账已更新：新增“详情状态在读取后变化”“普通入口不能扩大范围”映射，改写范围/重置/审核入口相关断言范围，并更新重命名后的页面用例定位。
- `openspec validate --all --strict`：69 项通过，0 失败；归档截图随变更保存在 `assets/`。

