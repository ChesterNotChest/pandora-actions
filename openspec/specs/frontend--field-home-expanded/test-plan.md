# frontend--field-home-expanded 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录从首页四宫格进入的全屏板块、三级返回、留白与附属操作复用；覆盖状态表示断言覆盖，运行结果单列。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景状态为“待运行”，未运行前不得视为已覆盖或通过。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 四类板块提供全屏展开页 | 十条仍是十条 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::十条上限与顺序：超出的条目在格内可达 | 从四格展开个人任务后滚动可到第 10 条，第 11 条不出现；数据边界未被扩展为全量。 |
| 四类板块提供全屏展开页 | 目标与日志阅读 | 部分覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 日志全文路由和窄屏任务卡有断言；路由测试不重复断言近三天编辑窗口，该窗口由 [frontend--field-journal test-plan](../frontend--field-journal/test-plan.md) 覆盖；**没有**直接打开 `HomeExpandedPage` 目标列表并读到长目标末尾的集成测试。 |
| 展开页允许滚动并遵循三级返回 | 逐级返回 | 待运行 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 用生产同构的嵌套 `MaterialApp(home: Router)` 跑真实外壳路由；断言详情 `ModalRoute.isCurrent`、返回展开页保留滚动偏移、再返回四格。旧的简单 `MaterialApp.router` 用例只验证回调/页面存在，不能发现根 GoRoute 被插到原生展开路由下方。 |
| 展开层只复用已实现的附属操作 | 附属能力独立 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::他人评论没有删除入口<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | 组件级验证评论按 `canDelete`、标签按服务端顺序/编辑资格；**没有** JournalReadPage 组装后的端到端断言。 |
| 展开列表保留页面与条目留白 | 任务展开后更宽松 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.myRelatedTasks 展开卡片留白、间距、真实信息和点击 | 列表四周 16、卡片内 16、卡片间距 ≥12，点击任务回调一次。 |
| 展开列表保留页面与条目留白 | 四格密度保持 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四区共享一个内容面，细十字分隔，仍两行两列等高<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 四格预览与展开卡分别断言；未对“展开后返回四格内容内边距与离开前完全一致”做逐像素比较。 |
| 展开列表保留页面与条目留白 | 展开任务信息分层 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 首行图标/名称/箭头，下方真实状态文字与截止日期；预览不显示展开状态标签，窄屏无溢出。 |

## 本轮变更（待运行）

主 spec 已要求展开页/详情共用根 Navigator 栈并在 push 前捕获/重供 `FieldPageDependencies`；现有用例仅断言 `isCurrent`/滚动，未断言真实详情数据，依赖跨根路由场景待实现后补测。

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
