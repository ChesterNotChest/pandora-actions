# 授权任务总表验收

## 范围与实现证据
- 分支 `feat-now-i-can-see-tasks`；开工先 `git fetch --all --prune`，合入远端并保留本地已经接线的审核队列。
- `field_calendar_page.dart` 共用页眉在月、周、日提供总表按钮；`field_app.dart` 以根路由 `/calendar/tasks` 打开会话数据源的真实仓库，不增加底部导航位。
- `TaskOverviewApiRepository` 仅向任务列表传 page/size，不限制日期、状态、创建者。服务端 `TaskController.list` 与 `TaskService.list` 的现有过滤后取页合同作为授权边界。
- 每页 20 条、任务补充最多四条并发，本页重复人员请求合并；详情被撤权或删除不保留卡片，人员姓名失败保留授权摘要与标明不可用的人员 ID。
- 纵向不等高卡片完整换行，展示六类参考字段和额外创建人。紧急程度、备注和负责人字段映射见 QUESTIONS.md 的 feat-now-i-can-see-tasks-6 至 -8。

## 自动验证
- `flutter analyze --no-pub`：通过，无问题。一次与发布编译并行的分析进程发生 Dart VM 原生崩溃，随后重跑成功，未隐藏该次失败。
- `flutter test test/field/navigation test/field/home/home_page_test.dart test/field/calendar/field_calendar_page_test.dart test/field/task_review test/field/task_overview test/api_field/task_review_api_test.dart test/api_field/task_overview_api_test.dart --reporter expanded`：167 项通过。
- 测试覆盖真实生成客户端请求及凭据、无日期限制分页、服务端 total/last、详情撤权排除、人员不可用、401、格式失败、分页重试原页和去重、空态、详情返回刷新、刷新丢弃旧响应、销毁后迟到响应，以及生产路由注入并保留日历 State。
- 320px 窄屏、1.6 倍字号无布局异常；390px 手机尺寸渲染使用随产物分发的 NotoSansSC 字体，人工检查名称、标签、日期、多人、中文长备注及详情按钮均完整可读。
- 可复现本地证据：`.ci-artifacts/task-overview-mobile.png` 和 `.ci-artifacts/task-overview-tests.log`，由测试生成，不将截图数据注入生产。
- `openspec validate add-field-task-overview --strict` 与 `git diff --check`：通过。

## 发布构建
- 最终提交代码执行 `flutter build web --release --optimization-level=2 --no-wasm-dry-run -t lib/main_field.dart` 成功，35.0 秒，输出 `pandora_actions/build/web`。完整日志为 `.ci-artifacts/task-overview-build-retry.log`。
- 首次默认构建发生可选 wasm dry run 原生崩溃；其 JS 编译使用较早代码快照，后续因最终代码变化而主动停止。第一次 O2 构建也发生 Windows Dart 3.13.3 原生崩溃，重试相同 O2 命令后成功。这是构建工具进程异常记录，不宣称默认 O4 或 wasm 构建通过。

## 边界
本次未提供完整 PDF，采用所附 p1/p2 截图及现有后端合同；不增加已被当前任务规格废除的优先级字段，不推算完成百分比。所有决策性歧义已按分支名编号登记。
