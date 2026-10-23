# frontend--field-home-expanded 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录从首页四宫格进入的全屏板块、三级返回、留白与附属操作复用；覆盖状态表示断言覆盖，运行结果单列。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 四类板块提供全屏展开页 | 十条仍是十条 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::十条上限与顺序：超出的条目在格内可达 | 从四格展开个人任务后滚动可到第 10 条，第 11 条不出现；数据边界未被扩展为全量。 |
| 四类板块提供全屏展开页 | 目标与日志阅读 | 部分覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 日志全文路由和窄屏任务卡有断言；路由测试不重复断言近三天编辑窗口，该窗口由 [frontend--field-journal test-plan](../frontend--field-journal/test-plan.md) 覆盖；**没有**直接打开 `HomeExpandedPage` 目标列表并读到长目标末尾的集成测试。 |
| 展开页允许滚动并遵循三级返回 | 逐级返回 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>::homeExpanded_detailReturn_removedTaskNotShown<br>::homeExpanded_detailReturn_deniedClearsOldItems<br>::homeExpanded_sessionInvalidated_detailHidden | nav 5 通过 + controller 26（F1/F2）；same repo/真实标题正文/isCurrent + removed/denied/sessionInvalidated。 |
| 展开层只复用已实现的附属操作 | 附属能力独立 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::他人评论没有删除入口<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | 组件级验证评论按 `canDelete`、标签按服务端顺序/编辑资格；**没有** JournalReadPage 组装后的端到端断言。 |
| 展开列表保留页面与条目留白 | 任务展开后更宽松 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.myRelatedTasks 展开卡片留白、间距、真实信息和点击 | 列表四周 16、卡片内 16、卡片间距 ≥12，点击任务回调一次。 |
| 展开列表保留页面与条目留白 | 四格密度保持 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四区共享一个内容面，细十字分隔，仍两行两列等高<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 四格预览与展开卡分别断言；未对“展开后返回四格内容内边距与离开前完全一致”做逐像素比较。 |
| 展开列表保留页面与条目留白 | 展开任务信息分层 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 首行图标/名称/箭头，下方真实状态文字与截止日期；预览不显示展开状态标签，窄屏无溢出。 |

## 本轮实现证据（2026-10-23）

- 主 spec SHA256：`f6a93af1b7ea228df8634d8920b34b9c80636d7adeb4ff07e2264c4fb44a928a`
- 版本/证据：`home_expanded_navigation_test.dart` **5 通过 / 0 失败**，`home_controller_test.dart` **26 通过**（F1/F2）；`dart analyze` 目标文件 No issues；报告 `.cache/fix-home-route-auth-boundary-report.md`。
- 依赖作用域：push 前捕获并重供 `FieldPageDependencies`；详情使用真实 `FakeTaskDetailRepository`，断言 `same(fakeDetail)`、真实标题正文、`isCurrent`；日志 `.cache/fix-home-tile-task-navigation-dependencies-test.log`。
- 旧历史 SHA256 只适用于当时版本。

| Requirement | Scenario | 状态 | 测试位置与 nodeid | 证据/限制 |
|---|---|---|---|---|
| 展开页允许滚动并遵循三级返回 | 逐级返回 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>::homeExpanded_detailReturn_removedTaskNotShown<br>::homeExpanded_detailReturn_deniedClearsOldItems<br>::homeExpanded_sessionInvalidated_detailHidden | nav 5 通过 + controller 26（F1/F2）；same repo/真实标题正文/isCurrent + removed/denied/sessionInvalidated。 |
| 展开页允许滚动并遵循三级返回 | 详情始终顶层可见 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | dependencies-test；same repo/真实正文/isCurrent。 |
| 展开页允许滚动并遵循三级返回 | 依赖跨根路由仍可用 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | dependencies-test；same repo/真实正文/isCurrent。 |
| 展开页允许滚动并遵循三级返回 | 权限变化或刷新失败后的返回 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::homeExpanded_detailReturn_removedTaskNotShown<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::homeExpanded_detailReturn_deniedClearsOldItems<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::homeExpanded_sessionInvalidated_detailHidden | nav 5 pass + controller 26（F1/F2）；removed/denied/session invalidated 均覆盖；无旧内容复活。 |

- 限制：未运行全项目 Flutter；真机触摸/系统返回未验证。



## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`9ce28e4568095c2deaada6431cc6137d22f1cf5160151d0940981528355074d6`（历史版本，仅适用于当时验证）。
- 本地定向：`flutter test --no-pub -r expanded test/field/home test/field/task_detail/task_detail_page_test.dart` 包含本文件场景，合计 296 项定向通过、0 失败（含注释/标签/主题/设计语言套件；日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；最终 head CI 以 PR 页面为准。
- 限制：未在真机验证滚动位置、触摸与系统返回；未运行全量 Flutter。

## 本修复增量（2026-10-23）

- 主 spec SHA256：`9525089214bf92875033e8327f567161e40b7fdfeeef8247e120b2f7f7b7a131`（历史版本，仅适用于当时验证）。
- 根因：展开页压在外壳之上的是原生根 Navigator 路由，详情是 `FieldApp` 的根 GoRoute；从展开页调用 `FieldPageActions.openTaskDetail` 的 `GoRouter.context.push` 与原生 `Navigator.root.push` 混用，详情位于展开页下方。修复后展开页统一走已有根 Navigator 详情 push 回退链，保留生产 `FieldPageDependencies`。
- 基线：`flutter test --no-pub -r expanded test/field/home/home_expanded_navigation_test.dart` 在未修复工作树中两任务格均失败（详情被截断为 offstage）。
- 修复后：同一命令 **2 通过、0 失败**；`test/field/home` 现有四文件回归 **63 通过、0 失败**。测试覆盖公司十大任务与个人十大任务两格，并断言返回详情→展开列表→四格顺序及滚动位置。
- 限制：仍是 widget 路由树测试，不替代真机触摸/系统返回；日志见 `.cache/fix-home-tile-task-navigation-test-after.log` 与 `.cache/fix-home-tile-task-navigation-home-tests.log`。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。
