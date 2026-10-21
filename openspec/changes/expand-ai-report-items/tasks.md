## 1. 条目交互红测

- [x] 1.1 写失败测试：`摘要首条点击换行展开，再次点击恢复单行`、`折叠单行保留横向拖动，轻点仍切换展开状态`、`纯段落摘要不提供条目交互，单行和多行保持原呈现`、`条目展开后换行完整可读且无水平溢出`、`窄宽大字号下展开条目不水平溢出`（运行定向测试并确认因行为缺失而失败，不是编译错误）
- [x] 1.2 实现：`AiSectionCard` 条目状态、`AiTextRegion` 条目交互模式（折叠 `OverflowText`、展开换行 `Text`）、摘要仅对 `blocks.hasItems` 开放
- [x] 1.3 重构并保持既有板块级测试通过；上述定向测试转绿

## 2. 共享状态、板块边界与段落边界红测

- [x] 2.1 写失败测试：`摘要与全文序号 1 条目共享展开状态`、`段落先于条目时仍共享序号 1 条目的展开状态`、`全文多个条目可同时独立展开`、`条目操作不改变板块级展开状态`、`板块收起再展开保留条目展开状态`、`长段落展开后保留完整原文并位于独立纵向滚动区`
- [x] 2.2 实现：`AiReportBody` 接收板块/条目状态、序号 1 的摘要与全文共用状态、板块收起再展开保留、纯段落与长文本保持既有路径
- [x] 2.3 重构并让第 2 组测试转绿，既有「同时展开」「独立收起」保持绿

## 3. 报告重载重置红测

- [x] 3.1 写失败测试：`报告原文变化时清空该板块条目展开状态`、`仅报告日期变化时清空条目展开状态`、`报告缺席后重现不继承旧条目展开状态`、`内容未变刷新保留条目展开状态`
- [x] 3.2 实现：`AiSectionCard.didUpdateWidget` 比较报告日期与本板块原文，变化/缺席转换清空条目状态，内容未变保留；板块级 controller 状态不动
- [x] 3.3 重构并让第 3 组测试转绿

## 4. 无障碍、键盘与请求隔离红测

- [x] 4.1 写失败测试：`条目语义提供唯一按钮节点、完整标签与 expanded 状态`、`条目可由 Enter、Space 与 ButtonActivateIntent 激活且焦点保持`、`条目点击和键盘激活不触发读取或生成请求`
- [x] 4.2 实现：外层唯一 `Semantics`（button/expanded/完整 label）、`FocusableActionDetector` 同时注册 `ActivateIntent` 与 `ButtonActivateIntent`、稳定 `FocusNode` 与焦点环；激活只 setState
- [x] 4.3 重构并让第 4 组测试转绿

## 5. 全量验证与测试台账

- [x] 5.1 运行 AI 页定向测试，将 test-plan 中新增/行为变化的行翻为 🟢，校正测试定位
- [x] 5.2 运行 `E:/flutter/bin/flutter.bat test` 全套（输出到文件）、`E:/flutter/bin/flutter.bat analyze`、`dart format --output=none --set-exit-if-changed lib test`；修复真实问题
- [x] 5.3 复跑定向与全套，确认全绿且无新增生成文件改动

## 6. verify、主规格同步与验收 PNG

- [x] 6.1 按 `openspec instructions verify` 生成真实 `verify.md`，记录完整命令、计数、局限和 `DECISION`
- [x] 6.2 用 `openspec-sync-specs` 把 delta 合并到主 `frontend--field-ai` 规格，并按 `openspec-test-plan` 更新主规格旁 `test-plan.md` 长期台账
- [x] 6.3 运行 `openspec validate --specs` 与受影响测试复跑，确认同步未破坏规格/测试
- [x] 6.4 增加渲染验收测试，在 ignored `.cache` 输出长条目折叠态与展开态 PNG，并核对文件存在、尺寸有效
- [x] 6.5 最终检查源码范围、未提交/未推送/未部署、无 .env/SSH 读取；报告真实命令、结果、路径与待办
