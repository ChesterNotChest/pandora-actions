# frontend--field-home 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录独立铃铛入口与日志全文（近三天可修改）相关的 Requirement/Scenario；未涉及的既有四格布局与读取状态映射保留原状。覆盖状态是断言覆盖，不等同于运行通过。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 首页独立待审核入口 | 注入回调后进入 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::独立待审核入口 注入 openTaskReviews 后点击铃铛调用回调 | 断言铃铛存在、InkWell 可点击，点击恰好调用一次注入回调；未导航到不存在的专用审核页。 |
| 首页独立待审核入口 | 未注入回调时禁用 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::独立待审核入口 未注入回调时铃铛保持可见但禁用 | 断言铃铛仍可见、onTap 为空，点击不抛异常、不显示假页面；未展示通知数字。 |
| 今天的日志摘要 | 今天有日志 | 部分覆盖 | [home_controller_test.dart](../../../pandora_actions/test/field/home/home_controller_test.dart)::右下只展示今天的一条日志，历史与未来都不补位<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 右下只展示今天的一条日志，历史不入格 | 首页只展示今天一条日志并进入全文；本页不承担编辑，近三天可修改由全文页测试覆盖，见 [frontend--field-journal test-plan](../frontend--field-journal/test-plan.md)。 |
| 今天的日志摘要 | 跨天与刷新 | 已覆盖 | [home_controller_test.dart](../../../pandora_actions/test/field/home/home_controller_test.dart)::跨天后切回只强制重读右上/右下，左上/左下保持<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::刷新与重试 空态也能下拉刷新，四格分别重新读取且仍是四宫格 | 跨业务日切回按新「今天」重读右上/右下；手动刷新四格分别重读且保持四宫格。 |
| 主页摘要允许详情阅读 | 日志摘要阅读 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击日志摘要进入只读全文（复用日志子路由动作）<br>::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存 | 首页摘要走既有 `openJournalDetail` 路由并返回；全文页对本人今天日志提供修改/保存。窗口外只读由 journal ledger 的窗口用例覆盖。 |

## 最近验证

- 时间：2026-10-23 +08:00。
- 版本：`e43a8da` 加本轮工作区修复与测试；本台账与修复同批提交。
- 主 spec SHA256：`6c0cc5dac4d76718728e69ed9e3eb1653a1df3d99607d2cb8de071c86f627367`。
- 命令与环境：Windows 10，Flutter 3.47.5，在 `pandora_actions` 下执行定向 Flutter 套件（包含 `test/field/home`、`test/field/journal/journal_recent_edit_test.dart`、`test/field/journal/journal_read_page_test.dart` 等），`--no-pub --reporter expanded`；完整命令见本目录上级报告目录的 `flutter-targeted-final.log`。
- 结果：本轮定向 Flutter 套件 164 项通过、0 失败、0 跳过（含本 capability 与同批受影响页面）；全量 Flutter 套件未在本轮本地运行。
- 限制或尚未运行项：首页只验证导航与摘要，不重复验证全文编辑窗口的服务端边界；未运行全量套件。
