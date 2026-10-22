# frontend--field-journal 测试覆盖

规格：[spec.md](spec.md)

本台账合并 `feat-tag-n-comment` 的日志评论区与共享标签场景，以及 dev 的近三天已有日志修改场景；未改动的当天编辑、引用选择、分页加载等既有行保留原有测试，不在此重复声明。覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 已保存日志提供独立评论区 | 窗口外历史正文只读但可以评论 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::他人评论没有删除入口<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::超过旧2000上限的评论仍可正常发表 | 组件级覆盖评论列表、发表与本人删除入口；**未**建立窗口外 `JournalReadPage` 注入评论仓库的页面集成断言，也未验证评论不重触发报告。 |
| 已保存日志提供独立评论区 | 当天日志尚未保存 | 未覆盖 | — | 代码仅在 `existingEntry.id` 存在时挂载评论区，没有“本地草稿无 id 时评论区不请求/不提交”的定向测试。 |
| 日志支持共享多标签且不写入原文 | 日志标记与引用不同 | 部分覆盖 | [annotation_api_test.dart](../../../pandora_actions/test/api_field/annotation_api_test.dart)::标签资格与顺序来自服务端，标记不调用日志或任务保存<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | API 测试覆盖 TASK 标记路径与“不调用日志/任务保存”；组件测试覆盖 JOURNAL 只读顺序。**未**在真实 `FieldJournalPage` 中验证日志标签写入不增加引用、不改正文、不触发报告。 |
| 近三天已有日志修改 | 历史正文修改 | 已覆盖 | [journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存<br>::昨日可修改，失败保留输入，报告失败仍保存并保留引用<br>[journal_api_test.dart](../../../pandora_actions/test/api_field/journal_api_test.dart)::近三天改写按原 id 提交并保留报告失败的已保存结果 | 页面测试今天/昨天可编辑、预填正文、保存后退出编辑、失败保留输入、报告失败仍保存；API 测试 PUT 原 id、只提交 content、保留结构化引用并解析 `saved=true`/报告失败。服务端窗口边界见 [backend--journal test-plan](../backend--journal/test-plan.md)。 |
| 近三天已有日志修改 | 窗口外只读 | 已覆盖 | [journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外全文只读 窗口外展示单一正文与引用任务，不提供修改入口<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::窗口外、未来或他人日志不提供修改 2026-08-29 00:00:00.000 true<br>::前天编辑跨零点超出窗口时不提交且保留输入 | 窗口外/未来/非本人不显示修改入口；编辑中跨零点越界时客户端不提交且保留输入。 |
| 日志的新增与历史查询 | 阅读历史全文 | 已覆盖 | [journal_history_page_test.dart](../../../pandora_actions/test/field/journal/journal_history_page_test.dart)::独立历史列表子视图 点条目进入只读全文（复用同一只读视图）<br>[journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外全文只读 窗口外展示单一正文与引用任务，不提供修改入口 | 历史列表点条目进入全文；窗口外只读。近三天已有日志可修改由本表首行与 journal_recent_edit_test 覆盖。 |
| 当天编辑与历史阅读分区 | 从首页阅读日志并返回 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击日志摘要进入只读全文（复用日志子路由动作）<br>::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存 | 首页摘要复用全文路由并返回；全文页今天可修改。返回首页四宫格与位置由首页既有测试保护。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 版本：合并 `feat-tag-n-comment@74b967f` 与 `origin/dev@88f1b5e` 的工作树；合并提交见 git 历史。
- 主 spec SHA256：`bad1c5f82b227ae3d7bb479128cde33433e315b301016cbb20e1ee4461b8a7d0`。
- 命令与环境：Windows 10，Flutter 3.47.5，在 `pandora_actions` 下执行 `flutter test --no-pub -r expanded test/field/home test/field/journal/journal_read_page_test.dart test/field/journal/journal_recent_edit_test.dart test/field/journal/journal_history_page_test.dart test/field/annotations test/api_field/annotation_api_test.dart test/api_field/journal_api_test.dart test/api_field/task_overview_api_test.dart test/field/task_overview`。
- 结果：本次定向 Flutter 套件 202 项通过、0 失败、0 跳过；日志见 `E:/AI/pandora-actions/.cache/integrate-pr32-pr35-20261023/tag-targeted-flutter.log`。
- 限制或尚未运行项：本台账不重复验证服务端 MySQL 事务窗口；最新 CI 未执行 MySQL 用例（`JournalMysqlTest` 报 `Tests run: 9, Skipped: 9`），不能由 backend 绿推导数据库验证。`JournalReadPage` 同时挂载修改入口与评论/标签区由代码路径保证，现有页面测试未注入评论/标签仓库做同屏断言，评论/标签行为由组件级测试覆盖。未运行全量 Flutter 套件。
