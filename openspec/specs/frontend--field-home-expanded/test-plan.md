# frontend--field-home-expanded 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录从首页四宫格进入的全屏板块、三级返回、留白与附属操作复用；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 四类板块提供全屏展开页 | 十条仍是十条 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::十条上限与顺序：超出的条目在格内可达 | 从四格展开个人任务后滚动可到第 10 条，第 11 条不出现；数据边界未被扩展为全量。 |
| 四类板块提供全屏展开页 | 目标与日志阅读 | 部分覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 日志全文路由和窄屏任务卡有断言；路由测试不重复断言近三天编辑窗口，该窗口由 [frontend--field-journal test-plan](../frontend--field-journal/test-plan.md) 覆盖；**没有**直接打开 `HomeExpandedPage` 目标列表并读到长目标末尾的集成测试。 |
| 展开页允许滚动并遵循三级返回 | 逐级返回 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::点击任务经路由进入详情页，返回后仍是四宫格、位置与滚动保留且不重复读取<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::主页点击先进入展开列表，详情返回展开层再回四格 | 滚动后进入详情，返回展开页保持偏移，再返回四格；未覆盖日历/个人名单来源。 |
| 展开层只复用已实现的附属操作 | 附属能力独立 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::他人评论没有删除入口<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | 组件级验证评论按 `canDelete`、标签按服务端顺序/编辑资格；**没有** JournalReadPage 组装后的端到端断言。 |
| 展开列表保留页面与条目留白 | 任务展开后更宽松 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.myRelatedTasks 展开卡片留白、间距、真实信息和点击 | 列表四周 16、卡片内 16、卡片间距 ≥12，点击任务回调一次。 |
| 展开列表保留页面与条目留白 | 四格密度保持 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四区共享一个内容面，细十字分隔，仍两行两列等高<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 四格预览与展开卡分别断言；未对“展开后返回四格内容内边距与离开前完全一致”做逐像素比较。 |
| 展开列表保留页面与条目留白 | 展开任务信息分层 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 首行图标/名称/箭头，下方真实状态文字与截止日期；预览不显示展开状态标签，窄屏无溢出。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`9ce28e4568095c2deaada6431cc6137d22f1cf5160151d0940981528355074d6`。
- 本地定向：`flutter test --no-pub -r expanded test/field/home test/field/task_detail/task_detail_page_test.dart` 包含本文件场景，合计 296 项定向通过、0 失败（含注释/标签/主题/设计语言套件；日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；最终 head CI 以 PR 页面为准。
- 限制：未在真机验证滚动位置、触摸与系统返回；未运行全量 Flutter。
