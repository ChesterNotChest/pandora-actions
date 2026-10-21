## Test Plan

| Requirement | Scenario | Test File | Test Name | Initial State |
|-------------|----------|-----------|-----------|---------------|
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 初始摘要 | pandora_actions/test/field/ai/field_ai_page_test.dart | 初始为摘要：只读到首个要点，其余要点尚未展开 | 🟢 green (existing regression) |
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 摘要取完整首个要点 | pandora_actions/test/field/ai/field_ai_page_test.dart | 摘要取完整首个要点：80 字要点不被截断、不加省略号 | 🟢 green (existing regression) |
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 摘要首条可换行展开 | pandora_actions/test/field/ai/field_ai_page_test.dart | 摘要首条点击换行展开，再次点击恢复单行 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 单条要点与单行内容 | pandora_actions/test/field/ai/field_ai_page_test.dart | 折叠单行保留横向拖动，轻点仍切换展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 纯段落摘要不伪造条目 | pandora_actions/test/field/ai/field_ai_page_test.dart | 纯段落摘要不提供条目交互，单行和多行保持原呈现 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 同时展开 | pandora_actions/test/field/ai/field_ai_page_test.dart | 两个板块可同时展开，职业规划建议不被自动改变 | 🟢 green (existing regression) |
| specs/frontend--field-ai/spec.md → 默认摘要并独立展开全文 | 独立收起 | pandora_actions/test/field/ai/field_ai_page_test.dart | 收起其中一个板块：仅该板块回到摘要，其他板块保持展开 | 🟢 green (existing regression) |
| specs/frontend--field-ai/spec.md → 全文采用统一且可完整阅读的层级 | 已有条目内容 | pandora_actions/test/field/ai/field_ai_page_test.dart | 展开全文按原文顺序呈现全部条目，摘要替换为全文 | 🟢 green (existing regression) |
| specs/frontend--field-ai/spec.md → 全文采用统一且可完整阅读的层级 | 纯文本与长内容 | pandora_actions/test/field/ai/field_ai_page_test.dart | 长段落展开后保留完整原文并位于独立纵向滚动区 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 全文采用统一且可完整阅读的层级 | 条目换行后完整可读 | pandora_actions/test/field/ai/field_ai_page_test.dart | 条目展开后换行完整可读且无水平溢出 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 摘要与全文首条共享展开状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 摘要与全文序号 1 条目共享展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 段落先于条目时仍共享正确条目 | pandora_actions/test/field/ai/field_ai_page_test.dart | 段落先于条目时仍共享序号 1 条目的展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 全文多个条目同时独立展开 | pandora_actions/test/field/ai/field_ai_page_test.dart | 全文多个条目可同时独立展开 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 条目操作不改变板块级状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 条目操作不改变板块级展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 板块收起再展开保留条目状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 板块收起再展开保留条目展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 折叠条目仍可横向拖动 | pandora_actions/test/field/ai/field_ai_page_test.dart | 折叠单行保留横向拖动，轻点仍切换展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 大字号与窄宽下换行不水平溢出 | pandora_actions/test/field/ai/field_ai_page_test.dart | 窄宽大字号下展开条目不水平溢出 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目可换行展开并再次收起 | 激活条目不触发请求 | pandora_actions/test/field/ai/field_ai_page_test.dart | 条目点击和键盘激活不触发读取或生成请求 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目展开状态重置与无障碍 | 报告内容变更不继承条目状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 报告原文变化时清空该板块条目展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目展开状态重置与无障碍 | 仅报告日期变化也清空条目状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 仅报告日期变化时清空条目展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目展开状态重置与无障碍 | 报告缺席后重现不继承旧条目状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 报告缺席后重现不继承旧条目展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目展开状态重置与无障碍 | 内容未变刷新保留条目状态 | pandora_actions/test/field/ai/field_ai_page_test.dart | 内容未变刷新保留条目展开状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目展开状态重置与无障碍 | 屏幕阅读器获得 expanded 语义 | pandora_actions/test/field/ai/field_ai_page_test.dart | 条目语义提供唯一按钮节点、完整标签与 expanded 状态 | 🟢 green (verified) |
| specs/frontend--field-ai/spec.md → 条目展开状态重置与无障碍 | 键盘激活条目 | pandora_actions/test/field/ai/field_ai_page_test.dart | 条目可由 Enter、Space 与 ButtonActivateIntent 激活且焦点保持 | 🟢 green (verified) |

## Coverage Notes

- 既有回归测试已经覆盖未改动的摘要/板块行为，按其真实初始状态记录为 🟢；本次新增行为的测试在实现前必须先失败，不允许为了制造红灯破坏既有实现。
- 新增页面测试统一放在 `field_ai_page_test.dart`，复用 `_pumpPage`、`_toggle`、`_summaryText`、`_fullBody` 与 `StubAiAnalysisRepository`/`Scriptable` 夹具；长文本使用真实中文字符串，窄宽用 `360x800`、`textScale 1.3`。
- 键盘测试通过设计中承诺的 `AiTextRegion.itemFocusNode` 直接聚焦；`ButtonActivateIntent` 从条目内容子节点 context 触发，不依赖测试平台默认快捷键表。
- 折叠横向拖动测试先按住暂停 `OverflowText` 自动滚动，再做超过 `kSwipeSlop` 的横向拖动，断言 offset 真实变化且条目保持折叠；轻点仍应切换。
- 额外渲染验收测试单独放在 `test/field/ai/ai_report_item_render_test.dart`，不属于本表场景；它把折叠/展开两态 PNG 写到工作树父级 ignored `.cache`，仅用于人工验收，不替代上述断言。
- 全套验证使用 `E:/flutter/bin/flutter.bat test`（后台输出到文件）；定向测试先跑本文件，再跑全套。`flutter analyze`、`dart format --output=none --set-exit-if-changed` 与 `openspec validate expand-ai-report-items --strict` 均记录真实结果。
