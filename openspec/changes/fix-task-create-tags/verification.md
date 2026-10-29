# 验证记录

本文件只记录实际执行过的命令与结果；场景到测试的映射见 `test-plan.md`。运行日期：2026-10-29，基线提交 `6b7562c`（`origin/dev`）。

## 1. 缺陷确认

- 新建任务页源码原先只有名称、详情、全天、起止时间、关联人与提交按钮，没有标签区；`FieldTaskCreatePage` 的提交草稿也没有标签字段。
- `TaskCreateRequest` 原先只有 `name/detail/startTime/endTime/assigneeUserIds/allDay`；`TaskService.create` 只写任务与关联人，不写 `tag_target`。
- 先写的 Widget 红测 `task_create_tags_test.dart::newTask_exposesExistingTagEntry` 在修复前失败：`Found 0 widgets with key [<'task-create-tags'>]`。
- 既有创建页、API 与任务服务测试只在创建后通过普通标记接口补标签，没有初始标签创建路径。

## 2. 后端验证

在隔离副本 `.cache/verify-fix-task-tags` 中运行（只复制本变更相关文件，避开主工作树中与本变更无关的并发未提交修改）：

```powershell
.\mvnw.cmd -q "-Dtest=TaskInitialTagTest,TaskInitialTagSqliteTest,TagServiceTest,AuditDetailPolicyTest,TaskApiTest,TaskServiceTest,TaskClosedLifecycleSqliteTest,TaskCloseContractTest,TaskTextLimitHttpTest" test
```

结果：`EXIT=0`，9 个测试类共 **93 项通过，0 失败，0 错误，0 跳过**：

| 测试类 | 通过 |
|---|---:|
| `TaskInitialTagTest` | 6 |
| `TaskInitialTagSqliteTest` | 1 |
| `TagServiceTest` | 3 |
| `AuditDetailPolicyTest` | 4 |
| `TaskApiTest` | 26 |
| `TaskServiceTest` | 44 |
| `TaskClosedLifecycleSqliteTest` | 4 |
| `TaskCloseContractTest` | 1 |
| `TaskTextLimitHttpTest` | 4 |

MySQL 集成测试已编写并运行，但本机没有可用的隔离 MySQL：

```powershell
.\mvnw.cmd -q -Dtest=TaskInitialTagMysqlTest test
```

结果：`EXIT=0`，`Tests run: 3, Failures: 0, Errors: 0, Skipped: 3`。跳过原因：`PANDORA_MYSQL_TEST` 未设置；127.0.0.1:3306 未监听，本机没有 `mysql` 客户端；Docker Desktop 服务 `com.docker.service` 无法启动（`Cannot open com.docker.service service on computer '.'`）。因此真实 MySQL 行锁/事务未在本机执行，不能宣称通过；SQLite 事务测试已证明任务保存后标签关系写入失败会整体回滚，MySQL 专属行锁仍待有环境时补跑。

## 3. 契约与生成客户端

`TaskCloseContractTest` 通过实际 Springdoc `/v3/api-docs` 导出契约，并断言包含 `initialTagIds`。在隔离副本中规范化比较：

```text
server_match True
client_match True
has_initialTagIds True
```

即导出的契约同时等于 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json`。

客户端生成：

```powershell
flutter pub get --enforce-lockfile
dart run build_runner build
```

结果：`EXIT=0`，生成 8 个输出；重新生成后 `git diff --stat -- lib/core/api/generated` 的内容差异仅在 `openapi.swagger.dart`（15 行）与 `openapi.swagger.g.dart`（6 行），即 `TaskCreateRequest.initialTagIds` 的生成代码。

`scripts/generate-clients.sh` 在本次 Windows 环境直接执行失败：PATH 上的 `bash` 是 WSL，解析到 `/mnt/e/flutter/bin/flutter` 后报 `/mnt/e/flutter/bin/internal/shared.sh: line 5: $'\r': command not found`，脚本以“Flutter 版本检查失败”退出。随后用脚本等价的 `flutter pub get` + `dart run build_runner build` 完成生成并复核，未手改生成代码。

## 4. 前端验证

在隔离副本中运行：

```powershell
flutter analyze
flutter test test/field/task_detail/task_create_tags_test.dart test/field/task_detail/task_create_page_test.dart test/field/task_detail/date_editor_visual_test.dart test/field/journal/journal_initial_tags_test.dart test/api_field/task_detail_api_test.dart test/field/annotations/annotation_sections_test.dart --reporter compact
```

结果：

- `flutter analyze`：`No issues found!`（`EXIT=0`）。
- 6 个测试文件共 **59 项通过，0 失败**：新增标签创建 8 项（含 11 页分页与异常空页）、既有创建页 13 项、日志初始标签 4 项、任务 API 17 项、视觉/截图 4 项、既有任务多标签顺序 13 项。
- `flutter pub get --enforce-lockfile` 首次出现“Building with plugins requires symlink support / Developer Mode”提示并非零退出；重跑同命令 `EXIT=0`，依赖已解析，后续分析与测试均通过。

### Q2 收尾：标签目录分页

- 修复前 `InitialTagSelector._loadTags` 以 `for (page < 10)` 读取，服务端第 11 页仍有数据时会被静默截断；现在持续读取到服务端 `last=true`，不再有固定页数上限。
- 空页但 `last=false` 被视为分页契约异常，抛出 `AppFailure.malformedResponse('标签目录分页异常，请重试。')`，保留既有失败文案、重试按钮与提交中禁用；不会无限请求，也不会把不完整目录显示成完整目录。
- `newTask_tagCatalogReadsThroughEleventhPage`：11 页目录请求 [0..10]，第 11 页标签出现在选择弹窗并可选中；`newTask_emptyPageWithMoreStopsAndShowsRetry`：第 1 页空且 `last=false` 时请求停在 [0,1]，显示错误，重试后恢复选择入口。
- 本轮未运行 `build_runner`、未修改 `generated/` 或任何 OpenAPI 文件。

## 5. 截图

由既有 Flutter Widget 截图机制（`RepaintBoundary.toImage`）生成，已人工查看：

- `openspec/changes/fix-task-create-tags/assets/app-task-create-tags-entry-390x844-light.png`：显示「标签 / 未选择标签 / 选择已有标签」入口。
- `openspec/changes/fix-task-create-tags/assets/app-task-create-tags-picker-390x844-light.png`：显示已有标签多选弹窗与选中状态。
- `openspec/changes/fix-task-create-tags/assets/app-task-create-tags-selected-390x844-light.png`：显示「重要」「设计」两个已选标签及移除按钮。

原始输出目录：`.cache/compact-picker-screenshots/`。

## 6. 未执行与边界

- 未运行前端全量套件、后端全量套件或真实 MySQL 套件；上述结果均为定向测试，不能表述为全量通过。
- 主工作树在验证期间出现与本次无关的并发未提交修改（日历周布局、用户头像、其他 OpenSpec 变更等）。直接在主工作树运行 `flutter analyze` 会因 `calendar_week_time_layout.dart` 的未完成修改失败；后端 `mvnw` 会因 `AvatarStorage.java:114` 编译失败。本次未修改、未回退这些文件，而是在 `.cache/verify-fix-task-tags` 隔离副本中验证本变更。
- 未修改周日历重叠实现/规格、Q1 标签颜色选择器、任务详情既有普通标记接口或其他工作；未 commit/push。
