# frontend--field-journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录近三天已有日志修改及其关联的全文/历史阅读 Scenario；未改动的当天编辑、引用选择、分页加载等既有行保留原有测试，不在此重复声明。覆盖状态是断言覆盖，不等同于运行通过。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 近三天已有日志修改 | 历史正文修改 | 已覆盖 | [journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存<br>::昨日可修改，失败保留输入，报告失败仍保存并保留引用<br>[journal_api_test.dart](../../../pandora_actions/test/api_field/journal_api_test.dart)::近三天改写按原 id 提交并保留报告失败的已保存结果 | 页面测试今天/昨天可编辑、预填正文、保存后退出编辑、失败保留输入、报告失败仍保存；API 测试 PUT 原 id、只提交 content、保留结构化引用并解析 `saved=true`/报告失败。服务端窗口边界见 [backend--journal test-plan](../backend--journal/test-plan.md)。 |
| 近三天已有日志修改 | 窗口外只读 | 已覆盖 | [journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外展示单一正文与引用任务，不提供修改入口<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::窗口外、未来或他人日志不提供修改 2026-08-29 00:00:00.000 true<br>::前天编辑跨零点超出窗口时不提交且保留输入 | 窗口外/未来/非本人不显示修改入口；编辑中跨零点越界时客户端不提交且保留输入。 |
| 日志的新增与历史查询 | 阅读历史全文 | 已覆盖 | [journal_history_page_test.dart](../../../pandora_actions/test/field/journal/journal_history_page_test.dart)::点条目进入只读全文（复用同一只读视图）<br>[journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外展示单一正文与引用任务，不提供修改入口 | 历史列表点条目进入全文；窗口外只读。近三天已有日志可修改由本表首行与 journal_recent_edit_test 覆盖。 |
| 当天编辑与历史阅读分区 | 从首页阅读日志并返回 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击日志摘要进入只读全文（复用日志子路由动作）<br>::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存 | 首页摘要复用全文路由并返回；全文页今天可修改。返回首页四宫格与位置由首页既有测试保护。 |

## 最近验证

- 时间：2026-10-23 +08:00。
- 版本：`e43a8da` 加本轮工作区修复与测试；本台账与修复同批提交。
- 主 spec SHA256：`f33d9508263568853b2a6c3f167e6b40d694a768d792b38c5f1c213f4dcb7c54`。
- 命令与环境：Windows 10，Flutter 3.47.5，在 `pandora_actions` 下执行定向 Flutter 套件（包含 `test/field/journal/journal_recent_edit_test.dart`、`test/field/journal/journal_read_page_test.dart`、`test/api_field/journal_api_test.dart`、`test/field/home`），`--no-pub --reporter expanded`；完整命令见执行日志。
- 结果：本轮定向 Flutter 套件 164 项通过、0 失败、0 跳过（含本 capability 与同批受影响页面）；全量 Flutter 套件未在本轮本地运行。
- 限制或尚未运行项：本台账不重复验证服务端 MySQL 事务窗口；最新 CI 未执行 MySQL 用例（`JournalMysqlTest` 报 `Tests run: 9, Skipped: 9`），不能由 backend 绿推导数据库验证。未运行全量套件。
