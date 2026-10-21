## Context

当前员工端 AI 分析页的实现分工是：

- `AiAnalysisController` 只持有三个板块的 `_expanded`（板块级），刷新失败时保留；报告重载时也不清空。
- `AiSectionCard` 是无状态组件：收起时把摘要交给 `AiTextRegion`，展开时把全部块交给 `AiReportBody`。
- `AiTextRegion` 遇到不含换行的文本就使用全局 `OverflowText`（单行自动滚动 + 手指横向拖动）；多行文本使用 `ReadOnlyText`。
- `AiReportBody` 用 `OverflowStack` 纵向容纳已展开的条目；条目 key 为 `ai-item-<序号>`。
- `frontend--design-language` 要求放不下的单行文本自动滚动并可横向拖动，但没有禁止在用户主动展开后改为换行全文。折叠态仍完整满足该合同；展开态是用户主动激活后的第二呈现，不是用折行替代既有的横向拖动，因此本次不修改该公共规格。

本变更只增加条目级阅读状态，不改变报告解析、板块级展开、数据读取或公共组件。报告要点由既有 `parseAiReportText` 以每个 `- ` 行切分，因此一个条目天然是单行文本；纯段落仍走原有 `ReadOnlyText` 呈现，不伪造条目。摘要只在它取自首个 `- ` 要点时才具有条目身份，纯段落摘要无论单行或多行都不提供条目级交互。

## Goals / Non-Goals

**Goals:**

- 作为首个 `- ` 要点呈现的摘要首条与全文列表中每个 `- ` 条目都能点击/键盘激活，在「折叠单行 + 横向拖动」与「自动换行全文」之间切换。
- 多条可同时展开；该摘要首条与全文列表中序号 1 的首个 `- ` 条目（忽略其前面的普通段落）共享同一展开状态。
- 折叠时完整保留既有单行自动滚动与横向拖动；展开时不再依赖横向拖动，窄宽/大字号下不水平溢出。
- 报告日期或该板块原文变化、报告从有到无或从无到有重现时清空条目状态；内容未变的刷新保留。板块级展开状态不受影响。
- 屏幕阅读器获得唯一的按钮与 `expanded` 语义，标签含完整原文；条目可键盘激活且激活后焦点保持。只改 AI 页展示层。

**Non-Goals:**

- 不修改全局 `OverflowText`、`ReadOnlyText` 或 `frontend--design-language`。
- 不修改报告字段、解析规则、摘要生成、读取/重试/权限、后端、存储。
- 不新增可见的“展开/收起”按钮、图标或说明文案；条目自身就是操作区。
- 不为纯段落内容伪造条目结构或条目级交互。
- 不提交、不推送、不部署。

## Decisions

### D1：条目状态放在 `AiSectionCard` 的 State 中，按板块与要点序号标识

`AiSectionCard` 从 `StatelessWidget` 改为 `StatefulWidget`，持有 `Set<int> _expandedItems`（要点序号，从 1 起）。只有 `blocks.hasItems`（至少含一个 `- ` 条目）时才允许摘要首条进入条目交互；此时摘要使用序号 1，全文列表中序号 1 的首个 `- ` 条目（忽略其前面的普通段落）也使用序号 1，因此两者是同一要点的两种呈现，共享状态；其他条目按各自序号独立。纯段落摘要不传条目状态，不拥有序号 1 身份。这样不需要改动控制器，也不会让条目状态影响板块级 `isExpanded`。

被否决的方案：

- 把条目状态放进 `AiReportBody`：摘要位于 `AiReportBody` 外部，无法共享首条状态，且板块收起/展开会销毁状态。
- 把条目状态加入 `AiAnalysisController`：条目只是页面展示细节，放进控制器会扩大刷新/重载时需要维护的状态面，也让控制器承担 UI 状态。
- 每个 `AiTextRegion` 各自维护本地状态：跨摘要/全文切换与板块级切换会丢失首条状态，且报告重载重置难以统一。

### D2：报告重载按「报告日期 + 该板块原文」判断是否清空

在 `AiSectionCard.didUpdateWidget` 中比较旧/新 `report?.reportDate` 与 `report?.rawText(widget.section)`：

- 任一变化：`_expandedItems.clear()`，新内容一律折叠。
- 两者都未变：保留原有条目状态（普通刷新不打断阅读）。
- 报告变为 `null` 或从 `null` 重新出现：一律清空；即使重现的原文与旧报告相同，也全部折叠，不继承缺席前的条目状态。
- 板块级收起／再展开：不触发上述比较，保留 `_expandedItems`；摘要首条与全文序号 1 条目始终共享同一项状态。
- 板块级状态仍在控制器中，不因此变化。

只比较当前板块原文，不因其他板块变化清空本板块，因为本板块条目文字没有被替换；报告日期变化则属于新报告，所有板块都清空。

### D3：`AiTextRegion` 增加可选条目交互模式，不碰公共 `OverflowText`

`AiTextRegion` 增加：

- `bool? itemExpanded`：`null` 表示非条目（纯段落摘要/正文），非空表示当前条目状态。
- `VoidCallback? onToggleItem`：条目激活回调。
- `FocusNode? itemFocusNode`：由 `AiSectionCard` 按「板块 + 序号」持有并注入，供键盘激活和焦点保持使用。

进入条目交互模式的条件是**调用方已确认该文本是 `- ` 条目**（摘要仅当 `blocks.hasItems` 时传入，正文只对 `AiBulletItem` 传入），并额外要求 `itemExpanded != null && onToggleItem != null && !text.contains('\n')`（报告要点均为单行）。不得只凭 `!text.contains('\n')` 把纯段落摘要误判为条目；纯段落摘要两个条目参数均为 `null`。

- 折叠：继续使用现有 `OverflowText`，保留自动滚动、横向拖动、边缘提示和点击/拖动阈值；给 `OverflowText.onTap` 传切换回调。
- 展开：使用正常的 `Text`（`softWrap: true`、不限行、无省略号），在现有 `Expanded` 宽度内换行；不再创建横向滚动视图。
- 外层再包一个 `Semantics(container: true, button: true, expanded: …, label: '<条目名>：<完整原文>', onTap: …)`，使用 `excludeSemantics` 合并内部语义，确保读屏只得到一个带状态的按钮节点，且标签含完整原文。
- 外层包 `FocusableActionDetector`，同时注册 `ActivateIntent` 与 `ButtonActivateIntent`，两者都回调同一个 `onToggleItem`：非 Web 平台由 Enter／Space 映射到 `ActivateIntent`，Web 的 Enter 映射到 `ButtonActivateIntent`，都必须有效。`onShowFocusHighlight` 时只在文字外画前景焦点环，不改变布局。
- 触摸点击仍由内部 `OverflowText.onTap`（折叠）或外层 `GestureDetector`（展开）触发，且都调用同一个切换函数；横向拖动由 `OverflowText` 现有的滚动视图接管，不会误触发展开。
- `FocusableActionDetector` 使用注入的 `itemFocusNode`；条目切换只改状态，不替换或丢弃该节点，因此键盘激活后主焦点仍停留在同一条目。

不修改全局 `OverflowText`，因此其他页面的单行合同完全不变。

被否决的方案：

- 修改 `OverflowText` 增加 wrap 状态：会把 AI 页的需求扩散到所有页面，违反范围边界。
- 用 `SelectableText` 承载展开内容：选择手势会与外层点击竞争，且条目只读，不需要选择能力；用普通 `Text` 更可预测。
- 增加可见的“展开/收起”按钮：需求明确点击条目本身，且会引入无关文案与重复按钮。

### D4：摘要与全文使用同一序号键；全文条目增加稳定测试 Key 与 FocusNode

- 摘要：`AiTextRegion` 仍保留 `AiKeys.sectionSummary(section)` key，测试继续可以读取 `text`。仅当 `blocks.hasItems` 时传入序号 1 的条目状态与 FocusNode；测试可读 `AiTextRegion.itemExpanded` 和 `itemFocusNode`。
- 全文：`AiReportBody` 增加 `AiSection section` 参数，条目 `AiTextRegion` 使用新增的 `AiKeys.reportItem(section, ordinal)` 作为稳定 key；既有 `AiKeys.sectionFull` 保持不变。
- `AiSectionCard` State 持有 `Map<int, FocusNode> _itemFocusNodes`，按序号复用并 `dispose`；摘要首条与全文序号 1 共用同一个 FocusNode。测试无需循环 Tab 猜测焦点，可直接读取 `itemFocusNode` 并 `requestFocus()`，并在切换后断言 `hasFocus`。
- 纯段落全文仍整体使用 `ReadOnlyText`，不逐段提供条目交互；纯段落摘要不传 `itemExpanded`、`onToggleItem`、`itemFocusNode`，也不暴露按钮/`expanded` 语义，单行继续走既有 `OverflowText`、多行继续走既有 `ReadOnlyText`。

### D5：测试使用页面级断言，不依赖私有实现细节

计划新增/扩展 `pandora_actions/test/field/ai/field_ai_page_test.dart`：

- 摘要首条：长首条 → 点击 → `AiTextRegion.itemExpanded == true` 且摘要文本仍在、板块仍收起；再点恢复。
- 纯段落摘要：分别覆盖单行摘要与多行摘要；点击后内容不变、`itemExpanded` 为 `null`、语义节点无按钮/`expanded`、无可切换状态，仍按既有单行/多行呈现。
- 段落先于条目：原文先用普通段落、后接 `- ` 要点；展开摘要首条后打开全文，断言序号 1 的要点展开、普通段落无按钮/编号/`expanded`。
- 全文多条：展开板块 → 点击条目 1、2 → 两者为 true；再点 1 → 只有 1 变 false；板块仍展开；另一板块状态不变。
- 板块收起/再展开：条目 1、2 展开 → 收起板块 → 摘要首条仍展开 → 再展开全文 → 两条仍展开；其他板块不受影响。
- 折叠横向拖动：按住暂停自动滚动后横向拖动超过阈值，断言 `OverflowTextState.scrollController.offset` 改变、拖动期间 `phase == pausedByUser`、条目仍折叠；轻点切换仍生效。再覆盖全文 `OverflowStack` 内横拖（不展开）与纵拖（不展开、转到纵向滚动）的边界。
- 窄宽/大字号：`360x800`、`textScale 1.3`，长条目展开后无异常、换行内容完整、无水平溢出。
- 重载：可变仓库依次返回新原文、仅 `reportDate` 变化、`report=null` 后再重现三种情况，断言条目状态清空且板块展开保持；同内容刷新断言条目不重置。
- 请求隔离：点击/键盘切换前后 `loadCount`、`retryCount` 不变。
- 无障碍：`ensureSemantics()` 后读取条目语义节点：只有一个按钮节点，`label` 含完整原文，`expanded` 在折叠/展开时依次为 false/true。
- 键盘：通过 `AiTextRegion.itemFocusNode` 直接聚焦，分别发送 Enter、Space 并断言状态翻转、焦点仍在该节点；另断言激活映射同时含 `ActivateIntent` 与 `ButtonActivateIntent`，并从条目内容子节点的 context 通过 `Actions.invoke` 触发 `ButtonActivateIntent`，覆盖 Web 的 Enter 映射，不依赖默认测试平台的快捷键表。
- 所有新增断言同时检查无额外可见文案、无请求副作用，并保留既有板块级测试。

## Risks / Trade-offs

- **横向拖动 vs 点击的竞争** → 复用 `OverflowText` 已按 `kSwipeSlop` 区分的现有手势；拖动时其内部滚动视图接管，点击只在未构成拖动时触发。新增页面测试覆盖拖动不展开。
- **展开条目撑高全文** → 条目换行后位于既有 `OverflowStack` 的纵向滚动内容中，全文仍可上下阅读；不在条目内再套一个纵向滚动，避免嵌套手势。
- **摘要/全文共享首条状态可能让用户意外** → 这是同一要点的一致状态，避免同一文本在两个位置一个展开、一个折叠；设计明确写入规格。
- **读屏语义重复** → 外层 `Semantics` 使用 `excludeSemantics`，只保留一个带 `expanded` 的按钮节点；展开后语义标签仍包含完整原文。
- **报告刷新打断阅读** → 仅当报告日期或本板块原文真的变化时清空；相同内容刷新保留。
- **改动范围扩散** → 只改 `field/features/ai/` 与对应测试，不触碰公共文本组件、控制器、后端。

## Migration Plan

- 先补失败测试（红），再实现 `AiSectionCard` 状态、`AiTextRegion` 条目交互模式与测试 Key（绿）。
- 运行 AI 页定向测试，再运行全套 Flutter 测试；记录真实命令与结果。
- 回退：恢复 `AiSectionCard` 为无状态、移除 `AiTextRegion` 条目参数和对应测试即可；不涉及数据迁移、后端或部署。

## Open Questions

无。共享首条状态、纯段落不提供条目交互、板块收起/再展开保留条目状态、报告重载按日期/本板块原文变化及 `null` 转换清空，均已在规格与以上决策中定案。
