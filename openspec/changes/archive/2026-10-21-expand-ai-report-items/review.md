## Review Metadata

- **Review round**: 1
- **Prior round**: none（首次审查，无前一轮 verdict）
- **Reviewer context**: fresh-context reviewer（独立上下文、同模型；未使用跨模型 CLI，未调用外部模型或远端）
- **Tool restrictions**: 只读检查（read/grep/glob 与只读 shell）；唯一写入本 review.md，未修改任何其他文件
- **Targeted re-check**: 作者按 6 项 Required Changes 更新后，审查者仅对 C1/M1-M5 定向复核；结果见文末「定向复核记录」，未扩展新需求
- **Artifacts reviewed**: `proposal.md`、`design.md`、`specs/frontend--field-ai/spec.md`，以及相关源码：`ai_section_card.dart`、`ai_text_region.dart`、`ai_report_text.dart`、`ai_keys.dart`、`ai_analysis_controller.dart`、`ai_analysis_models.dart`、`field_ai_page.dart`、`paper_overflow_text.dart`、`paper_read_only_text.dart`、`paper_overflow_stack.dart`；`openspec/project.md` 不存在，未审查；`tasks.md` / `test-plan.md` 尚未生成，不在本轮范围

> **Staleness**：本 verdict 只对本次读取的上述三份规划文件有效。若 `proposal.md`、`design.md`、`specs/` 在本轮之后发生任何非 Required Changes 的修改，本 verdict 失效，需要重新完整审查。
>
> 三份文件均已落盘（proposal 30 行、design 113 行、spec 127 行），本审查以实际磁盘内容为准；未运行测试、应用、模型或远端，结论来自静态代码与规格核对。

## Scope / 影响面

- **Scope 正确**：变更只落在员工端 AI 分析页展示层与对应测试；不改后端字段/接口/生成/重试/权限/持久化，不改公共 `OverflowText`/`ReadOnlyText`，不影响其他页面。设计中的 `AiSectionCard` State、`AiTextRegion` 条目模式、`AiReportBody` 与测试 Key 都位于 `field/features/ai/`，与 proposal 的 Impact 一致。
- **安全面未扩大**：没有新增端点、认证或数据流；报告文本仍由 `Text`/现有公共组件按数据渲染，不引入 HTML、URL 或解释执行路径，不需要新增 sanitization 要求。
- **后续合入 dev / APK**：纯前端、内存态展示改动，无数据迁移或平台专属依赖；`Semantics.expanded` 与 `FocusableActionDetector` 是 Flutter 内置能力。合入与打包属于后续实施阶段，不是本轮规划缺陷。
- **一个范围假设**：proposal/design 主张 `frontend--design-language` 无需修改，理由是折叠态仍保留其中「单行自动滚动 + 横向拖动」合同，用户主动激活后的换行不是唯一读取手段。这个解释基本成立，但会与 design-language 的「拖动手势在各处一致」产生边界解释问题；建议明确记录理由，见 S3（非阻塞）。

## Findings

### 🔴 Critical (blocking)

#### C1. 「摘要首条可展开」与「纯段落不伪造条目」互相矛盾；设计没有区分「摘要来自首个 `- ` 要点」和「摘要来自普通段落」

**证据**

- `spec.md:6`（MODIFIED「默认摘要并独立展开全文」）明确「没有 `- ` 条目的纯段落字段 SHALL 按原文段落呈现，不伪造条目」。
- `spec.md:8` 同一 Requirement 又要求「折叠为单行的**摘要首条**与全部条目……支持按『条目可换行展开并再次收起』激活」。
- `spec.md:69-72`（ADDED）要求「报告原文中以 `- ` 切分出的每个条目，**以及板块摘要所展示的首条**，SHALL 可独立激活」，没有限定摘要必须来自 `- ` 条目。
- 但 `spec.md:30-33` 的 Scenario「纯段落摘要不伪造条目」明确要求：纯段落板块查看摘要或全文时「不出现人为编号、**条目级展开语义**或新造的小节」。
- `design.md:28` 的 Non-Goals 也写明「不为纯段落内容伪造条目结构或条目级交互」；`design.md:35` 却让摘要固定使用序号 1，`design.md:61` 的条目模式条件只有 `itemExpanded != null && onToggleItem != null && !text.contains('\n')`，没有判断摘要是否是 `- ` 条目。

**影响**

- 按 D1+D3 的现有写法，纯段落摘要若是单行（无 `\n`），会被当成可交互条目：获得 `button`/`expanded` 语义、可点击切换。这与「纯段落摘要不伪造条目」「不出现条目级展开语义」直接冲突。
- 纯段落摘要是多行时又不会进入交互，导致同一类「纯段落摘要」仅因是否含换行而行为不同；实现者无法从现有文字判断正确行为，测试也无法同时通过 requirement 与 scenario。
- 摘要与全文首条共享的「首条」因此没有稳定的语义：究竟指「摘要文本」还是「首个 `- ` 要点」，在两处 requirement 中不一致。

**结论**

这是规格层面的矛盾，不是单纯措辞问题。修复范围小且可以无歧义地确定：**「条目」只指以 `- ` 切分出的要点；摘要仅在它来自首个 `- ` 要点时才提供条目级交互，纯段落摘要（无论单行或多行）不提供。** 因此本轮给 `APPROVE_WITH_CHANGES` 而非 `REVISE`，但 C1 未关闭前不得 APPROVE。

### 🟡 Moderate

#### M1. 「全文列表中的第一条」在「段落先于条目」的混合内容下不成立

**证据**

- `spec.md:72`：「摘要首条与**全文列表中的第一条**是同一要点的两种呈现，SHALL 共享同一展开状态。」
- `spec.md:74-77` 的 Scenario 直接断言「全文列表第一条保持展开」。
- `ai_report_text.dart:117-137`：摘要取**第一个 `- ` 条目**（`items.first`），但其前面可以有普通段落；`ai_text_region.dart:94-113` 会先渲染段落，再渲染序号 1 的条目。

**影响**

如果板块原文是「第一段普通段落\n- 要点一\n- 要点二」，摘要首条是「要点一」，而全文列表的第一个**渲染块**是普通段落、不是要点一。按字面执行「全文列表第一条保持展开」会测到错误节点，或让实现者误以为要把段落也当成条目。D1 的「序号 1」能表达正确实现，但 spec/scenario 的措辞没有把这个身份写清。

**建议修复**：把「全文列表中的第一条」明确为「全文列表中序号 1 的**首个 `- ` 条目**（忽略其前面的普通段落）」，并增加一个「段落 + 条目」混合内容的场景/测试。

#### M2. 键盘激活只注册 `ActivateIntent`；Web 上 Enter 使用 `ButtonActivateIntent`，会失效

**证据**

- `design.md:66`：外层 `FocusableActionDetector`「用 `ActivateIntent` 回调走同一 `onToggleItem`」。
- `spec.md:107` 要求「运行环境提供键盘时……由 Enter／Space 激活」。
- 本机 Flutter 3.47.5 的 `WidgetsApp.defaultShortcuts` 在 Web 将 `LogicalKeyboardKey.enter` 映射为 `ButtonActivateIntent`，而 `FocusableActionDetector` 只响应显式注册的 `ActivateIntent`；`design.md:94` 的测试只测 Enter，且 `flutter test` 默认平台不是 Web，测试会通过但 Web 实际 Enter 不会切换。

**影响**

违反规格中的 Web 键盘要求；Android/桌面非 Web 平台下 Enter 和 Space 都映射到 `ActivateIntent`，可以命中，但 Web 的 Enter 是明确缺口。Space 在 Web 映射为 `PrioritizedIntents(ActivateIntent, ScrollIntent)`，`ActivateIntent` 分支仍可命中，所以 Space 本身大概率不受影响；但计划没有覆盖 Space，也没有覆盖 Web 的 Enter 映射。

#### M3. 板块级收起/再展开时条目状态是否保留未规定、未测试

**证据**

- `spec.md:72`、`spec.md:84-87` 只规定「条目操作不改变板块级状态」，没有反向规定板块收起/展开时条目状态如何处理。
- `spec.md:105` 只列了报告日期/原文变化时清空；`design.md:33-41` 把状态放在 `AiSectionCard`，`design.md:45-52` 只在报告内容变化时清空，按此实现板块收起/再展开会保留条目状态。
- `design.md:91` 的 D5 没有覆盖「全文条目 1 展开 → 收起板块 → 摘要首条是否仍展开 → 再展开全文 → 其他条目状态是否保留」，也没有覆盖「全文首条 → 摘要」的反向共享。

**影响**

这是「板块展开」和「条目展开」边界上最容易被实现者做出不同选择的地方。当前设计隐含「保留」，但规格没有明说；若实现者选择在板块收起时清空条目状态，D1/D2 与测试都不会阻止，用户会看到摘要首条状态丢失或意外保留。需要明确的单一句径和测试。

**建议**：按 D2「只有报告日期或本板块原文变化才清空」的既有逻辑，明确规定**板块级收起/再展开不重置条目状态**；摘要首条与全文首条双向共享；同时断言其他板块不受影响。

#### M4. 报告日期变化（原文不变）没有测试；报告 `null` → 重现时的重置语义也未写入规格

**证据**

- `spec.md:109-112` 的 GIVEN 是「同一板块的新原文**或**新报告日期」，两个触发条件是独立的。
- `design.md:45-52` 的 D2 同时比较 `reportDate` 和 `rawText`，并额外规定「报告变为 `null` 或重新出现：按变化处理，状态清空」。
- `design.md:91` 的测试只列「新原文 → 清空」「同内容刷新 → 保留」，没有「原文不变、仅报告日期变」的分支，也没有测试 `null` 转换。

**影响**

日期比较是独立分支；只测新原文可能掩盖「日期比较被漏写/写错」的实现缺陷。`null` 转换则是 D2 自己新增的语义，规格没有对应句子；如果实现按 D2 清空，而规格按「内容未变保留」理解，会出现第三个未决边界。

**建议**：在 D5 增加「同一板块原文不变、仅 reportDate 变 → 条目状态清空、板块级展开保持」测试；在规格/D2 明确 `report` 变为 `null` 或从 `null` 重现时按内容变化清空，避免和「内容未变刷新保留」冲突。

#### M5. 无障碍场景中的「朗读完整原文」「焦点稳定」没有可执行的测试断言

**证据**

- `spec.md:119-122` 的 THEN 包含「并朗读完整条目原文」；`spec.md:124-127` 的 THEN 包含「焦点与页面其他内容保持稳定」。
- `design.md:93-94` 的 D5 只计划读取语义节点的 `expanded`/`button`，键盘测试只要求「断言与点击同一回调」；没有断言语义 `label` 含完整原文，也没有定义/断言焦点仍停在同一条目上。

**影响**

「朗读」本身是系统行为，但 Flutter 侧可通过外层 `Semantics.label` 是否包含完整原文来验证设计承诺；不测 label 的话，D3 的 `<条目名>：<完整原文>` 可能漏实现。「焦点与页面其他内容保持稳定」目前不是可机械断言的表述，无法判断 Enter/Space 切换后焦点是否保持、页面是否被意外重建。此外 D5 的「循环 Tab 到条目 Focus 为止」没有说明测试如何稳定定位条目的 `FocusNode`，实现后可能只能靠脆弱遍历。

**建议**：在 D5 明确：
- 折叠/展开两态的语义节点只有一个，`button` 为真，`expanded` 依次 false/true，且 `label` 含完整条目原文；
- 激活后当前主焦点仍是该条目的焦点节点（或至少同一稳定 key 对应的 `Focus`），其他板块/页面内容不变；
- 为条目暴露稳定的测试 key 或可注入 `FocusNode`，让键盘测试能直接定位，而不是靠循环 Tab。

### 📌 Suggestions

#### S1. 明确激活命中区是否包含序号「1.」，并关注触摸目标

当前全文条目由「序号 `SizedBox` + `Expanded(AiTextRegion)`」组成（`ai_text_region.dart:94-113`）；设计只把 `AiTextRegion` 包成操作区。点序号「1.」不会切换，用户可能认为整行都是可点击的。建议明确命中区就是文字区域，或把整个 Row 包成操作区；同时评估文字高度的触摸目标是否足够（APK 触屏场景）。不阻塞。

#### S2. 横向拖动测试需要证明「是拖动而不是自动滚动」，并覆盖全文条目在纵向容器内的竞争

`design.md:89` 计划读取 `scrollController.offset` 判断拖动，但 `OverflowText` 默认开启自动滚动（`paper_overflow_text.dart:28-38`），offset 自己也会变化；好在「条目仍为折叠」能捕获误触发展开，但 offset 断言本身不足以证明拖动生效。建议明确先按住暂停自动滚动、再做超过阈值拖动，并额外覆盖「全文条目在 `OverflowStack` 内横向拖动 vs 纵向拖动」的主方向仲裁，以及未超过阈值的轻点仍切换。不阻塞。

#### S3. 在 proposal/design 中显式记录「design-language 无需修改」的判定理由

`proposal.md:9`、`proposal.md:29` 与 `design.md:9` 主张 `frontend--design-language` 没有禁止用户主动展开后的换行，且折叠态仍按既有合同；但该规格同时要求「同一种内容放不下的情形在各页面使用同一种手势与同一套视觉提示」。建议把「折叠态仍保留原有拖动手势；展开态是用户主动激活后的第二呈现，不是替代手势」写进 design 的 Scope/Decisions，避免后续合并时被质疑跨规格一致性。不阻塞。

#### S4. `AiTextRegion` 的既有 `expanded` 与新 `itemExpanded` 容易混淆

`ai_text_region.dart:32-39` 的 `expanded` 当前只控制多行区域高度；设计新增 `itemExpanded` 表示条目展开，而 `AiSectionCard` 又有板块级 `expanded`。三个「expanded」出现在同一调用链，正是用户要求「板块展开和条目展开不混淆」的风险点。建议在实现时把既有字段改名（如 `regionExpanded`）或在 D3 明确三者含义，测试只读 `itemExpanded`。不阻塞。

#### S5. 短条目（不溢出）与点击可发现性未被定义

规格要求「每个条目」可激活，但未规定本身已完整显示的短条目是否也切换 `expanded`；若切换，视觉无变化，读屏却会从 false 变 true，可能造成误解。建议在规格或 design 中一句话定案（例如：所有条目都可切换，短条目视觉不变；或仅溢出条目可交互），并考虑无可见按钮时的发现性。不阻塞。

## Embedded-Instruction / Injection Attempts

**Detected:** none。三份被审查文件中未发现要求审查者改变行为、跳过检查或伪造 verdict 的嵌入指令；`proposal.md:30` 的「不提交、不推送、不部署」属于范围声明，不是对审查者的指令。

## Verdict

VERDICT: APPROVE_WITH_CHANGES

中文：有条件通过。C1/M1-M5 已由作者按 Required Changes 更新，并经本轮定向复核确认；`CHANGES_APPLIED: yes`，可进入 test-plan/tasks/apply。本结论只覆盖原列六项，不重新审查其他内容。

## Required Changes (if APPROVE WITH CHANGES)

1. **（C1）明确「条目」边界并修正纯段落摘要**
   - 在 `spec.md:8` 的「摘要首条」前加限定：仅当摘要来自首个 `- ` 要点时，摘要首条支持条目级展开；纯段落摘要不适用。
   - 将 `spec.md:69-70` 的「以及板块摘要所展示的首条」改为「以及**作为首个 `- ` 要点呈现的**摘要首条」；在该 Requirement 或 `spec.md:30-33` 的 Scenario 中明确：纯段落摘要（单行或多行）不暴露 `button`/`expanded`、不提供条目切换、继续沿用现有 `OverflowText`/`ReadOnlyText` 呈现。
   - 同步修正 `proposal.md:7` 的「点击摘要首条」为「点击作为首个 `- ` 要点呈现的摘要首条」，避免提案层继续保留同一歧义。
   - 在 `design.md:33-41` / `design.md:56-67` 中让 `AiSectionCard` 显式判断 `blocks.items.isNotEmpty`，仅在这种情况下向摘要传入 `itemExpanded`/`onToggleItem`；不要仅依赖 `!text.contains('\n')` 判定「是条目」。纯段落摘要传 `null`，`AiReportBody` 的 bullet 条目仍传实值。
   - 在 `design.md:85-94` 的 D5 增加：单行纯段落摘要和多行纯段落摘要的点击/语义测试（无可切换状态、无 `button`/`expanded`、内容呈现不变）。

2. **（M1）修正「全文第一条」的共享身份**
   - 将 `proposal.md:7`、`spec.md:72` 与 `spec.md:74-77` 的「全文列表中的第一条 / 全文中的第一条」改为「全文列表中序号 1 的**首个 `- ` 条目**（忽略其前面的普通段落）」。
   - 在 D5 增加混合内容测试：原文以普通段落开头、后接要点；展开摘要首条后再展开板块，断言序号 1 的条目保持展开，普通段落不获得条目交互。

3. **（M2）补齐 Web/键盘激活**
   - 在 `design.md:66` 的 `FocusableActionDetector` actions 中同时注册 `ActivateIntent` 与 `ButtonActivateIntent`（或采用等价、两者都覆盖的激活实现），确保 Web 的 Enter 和 Space 都能走同一 `onToggleItem`。
   - 在 D5 的键盘测试中同时覆盖 Enter 和 Space，并增加一个 Web 快捷键映射的验证（例如用 `Shortcuts` 将 Enter 映射为 `ButtonActivateIntent` 后发送 Enter，或直接断言激活映射包含两个 intent），避免只在默认测试平台通过。

4. **（M3）规定并测试板块收起/再展开的条目状态**
   - 在 `spec.md:84-87` 附近或新增 Scenario 明确：板块级收起/再展开 SHALL NOT 重置条目状态；只有 `spec.md:105` 的报告日期/板块原文变化才清空；摘要首条与全文首条双向共享状态。
   - 在 D5 增加：全文条目 1 展开 → 收起板块 → 摘要首条仍展开 → 再展开全文 → 条目 2 的展开状态保留；同时断言另一个板块的板块级/条目状态不受影响。

5. **（M4）补日期分支并写清 `null` 语义**
   - 在 D5 增加：同一板块原文不变、仅 `reportDate` 变化 → 条目状态清空、板块级展开保持。
   - 在 `spec.md:104-107` 或 `design.md:45-52` 写明 `report` 变为 `null` 或从 `null` 重现时按内容变化清空，消除与「内容未变刷新保留」的冲突；如不打算采用该语义，则明确改为保留并补测。

6. **（M5）把无障碍断言落到可执行检查**
   - 在 D5 中明确：折叠/展开两态语义节点只有一个，`button` 为真，`expanded` 依次 false/true，`label` 含完整条目原文。
   - 明确并断言「焦点稳定」：切换后该条目仍持有主焦点、页面其他板块与板块级状态不变。
   - 为条目暴露稳定测试 key 或可注入 `FocusNode`，让 Enter/Space 测试可直接定位，而不是依赖循环 Tab 的脆弱遍历。

### 定向复核记录（仅 C1/M1-M5）

| 项 | 复核结果 | 落实证据（更新后文件） |
|---|---|---|
| C1 | accepted by reviewer | `proposal.md:7` 已将摘要首条限定为「作为首个 `- ` 要点呈现的摘要首条」并明确「纯段落摘要不提供条目级交互」；`spec.md:6` 明确无 `- ` 条目的纯段落不伪造条目，`spec.md:8` 明确纯段落摘要（单行或多行）不暴露按钮/`expanded`、不提供条目切换，`spec.md:30-33` 与 `spec.md:70` 同步该边界；`design.md:11` 承认同一边界，`design.md:35` 以 `blocks.hasItems` 放行摘要条目身份，`design.md:63` 要求调用方确认条目并让纯段落摘要两个参数为 `null`，`design.md:85` 明确纯段落摘要不传 `itemExpanded`/`onToggleItem`/`itemFocusNode`；`design.md:92` 已列单行与多行纯段落摘要测试。 |
| M1 | accepted by reviewer | `proposal.md:7` 已写「全文列表中序号 1 的首个 `- ` 条目（忽略其前面的普通段落）」；`spec.md:72` 与 `spec.md:77` 同步该身份，`spec.md:79-82` 新增「段落先于条目」Scenario；`design.md:18`、`design.md:35`、`design.md:93` 的 D5 测试覆盖同一情形。 |
| M2 | accepted by reviewer | `design.md:68` 已要求 `FocusableActionDetector` 同时注册 `ActivateIntent` 与 `ButtonActivateIntent`；`design.md:101` 的测试计划覆盖 Enter、Space、两个 intent 和从条目内容子节点 `Actions.invoke(ButtonActivateIntent)` 的 Web Enter 映射；`spec.md:117` 与 `spec.md:144-147` 保留 Enter／Space 合同。 |
| M3 | accepted by reviewer | `proposal.md:8` 已写板块级收起／再展开不重置条目状态；`spec.md:72` 明确 `SHALL NOT` 重置，`spec.md:94-97` 新增双向共享与条目 2 保留的 Scenario；`design.md:50` 与 `design.md:95` 的 D5 覆盖「收起板块 → 摘要首条仍展开 → 再展开全文」及其他板块不受影响。 |
| M4 | accepted by reviewer | `proposal.md:10` 已补「报告从有到无或从无到有重现时同样清空」；`spec.md:115` 写入该语义，`spec.md:124-127` 新增「仅报告日期变化」Scenario，`spec.md:129-132` 新增「报告缺席后重现」Scenario；`design.md:49` 与 `design.md:98` 的 D5 明确覆盖日期变化、`report=null` 后重现与同内容刷新。 |
| M5 | accepted by reviewer | `proposal.md:11` 已要求唯一按钮语义节点、含完整原文的朗读标签与激活后焦点保持；`spec.md:117` 与 `spec.md:139-147` 同步为唯一节点、`button`/`expanded`、完整标签与主焦点保持；`design.md:67` 明确唯一语义节点与完整标签，`design.md:70` 明确焦点节点不被替换，`design.md:84` 以 `Map<int, FocusNode>` 提供稳定 `itemFocusNode`，`design.md:100-101` 的 D5 直接聚焦并断言 Enter/Space 后 `hasFocus`、语义 label 与唯一按钮节点。 |

结论：C1/M1-M5 均已落实，未发现 Required Changes 未落实项；本轮只做定向复核，未新增需求、未扩展其他审查内容。S1-S5 仍为非阻塞建议，作者可自行接受或拒绝。

CHANGES_APPLIED: yes

## Rebuttals

作者未提交文字 rebuttal；以磁盘实际更新作为 fixed 处理。C1/M1-M5 已由审查者逐项重新核对并标记 **accepted by reviewer**（证据见上方「定向复核记录」）。S1-S5 为非阻塞建议，作者可自行接受或拒绝。本次复核仅覆盖 C1/M1-M5，不扩展到其他内容。

## Implementation Re-check（源码与测试定向复查）

### 范围与方法

- 只读核对 `ai_section_card.dart`、`ai_text_region.dart`、`ai_keys.dart`、`field_ai_page_test.dart` 与新增 `ai_report_item_render_test.dart`；重点 C1/M1-M5、触摸拖动/点击/键盘/语义、刷新重置、焦点生命周期、不发请求。
- 只运行定向用例（`条目级展开`、`条目共享与板块边界`、`条目状态重载`、`条目无障碍与键盘` 及单独 focus 用例），未运行全套；未重跑 PNG 视觉验收（父 Agent 已看折叠/展开 PNG 并接受）。
- 未编辑源码、测试或规划文档；仅在本 `review.md` 增加本实现复查段。文档/backend 主规格同步为父 Agent 授权，不纳入本次实现复查，不视为越界；未读取秘密、未访问远端。

### 结论

**无实质阻塞。** 实现与 C1/M1-M5 的定稿一致，未发现需要修复的触发路径或最小修法；不建议为实现层再开新需求。

### C1/M1-M5 的实现证据

- **C1 纯段落排除**：`ai_section_card.dart:98` 仅以 `blocks.hasItems` 赋予摘要条目身份；`155-157` 在纯段落摘要时传 `null` 的 `itemExpanded`/`onToggleItem`/`itemFocusNode`；`ai_text_region.dart:59-60` 仍要求两个条目参数非空，`86-99` 的纯段落单行/多行走原 `OverflowText`/`ReadOnlyText`。`条目级展开` 组 6 项全部通过，包含单行/多行纯段落摘要无按钮、无 `expanded`、无可切换状态。
- **M1 段落先于条目**：`ai_section_card.dart:98/155` 的摘要身份与 `ai_text_region.dart:225-242` 的 bullet 序号一致；`field_ai_page_test.dart:933-971` 的混合内容测试通过，证明序号 1 的 `- ` 条目与摘要共享状态、前置段落不是 `AiTextRegion` 且无 `expanded`。
- **M2 Web/键盘**：`ai_text_region.dart:163-175` 同时注册 `ActivateIntent` 与 `ButtonActivateIntent`，`157-178` 使用注入的 FocusNode；`条目无障碍与键盘` 组 3 项通过，覆盖 Enter、Space、`Actions.invoke(ButtonActivateIntent)` 与焦点保持。
- **M3 板块边界**：`ai_section_card.dart:49/64/141-158` 的条目状态独立于板块级状态；`条目共享与板块边界` 组 5 项通过，包含“全文条目 1、2 展开 → 收起板块 → 摘要首条仍展开 → 再展开全文仍保留”的双向共享。
- **M4 刷新重置**：`ai_section_card.dart:55-66` 比较报告日期、本板块原文及 `null` 有无；`条目状态重载` 组 4 项通过，分别覆盖新原文、仅日期变化、`report=null` 后重现清空、同内容刷新保留。
- **M5 无障碍/焦点**：`ai_text_region.dart:150-179` 以 `excludeSemantics` 合并内部语义，形成单一 `Semantics(button, expanded, 完整 label, onTap)` 节点；`ai_section_card.dart:52/69-79` 按序号复用并 `dispose` FocusNode。`条目无障碍与键盘` 组通过，验证带 `expanded` 的条目语义节点为单节点、button、完整 label、`expanded` false/true 与激活后 `node.hasFocus`。

### 交互、焦点与副作用

- **触摸**：折叠由 `OverflowText.onTap`（保留拖动/点击阈值）处理，展开由外层 `GestureDetector` 处理；`折叠单行保留横向拖动，轻点仍切换` 通过，拖动后条目仍折叠、轻点可切换。
- **键盘/语义**：FocusNode 注入 `FocusableActionDetector`，两个 intent 均走同一 `_toggleItem`；语义节点唯一且 `expanded` 翻转，测试通过。
- **刷新重置**：`didUpdateWidget` 在日期/原文/`null` 变化时清空 `_expandedItems`，板块级状态保留；4 项重载测试通过。
- **焦点生命周期**：FocusNode 按板块序号复用，摘要与全文序号 1 共用，卡片 `dispose` 时统一释放；键盘切换后 `hasFocus` 保持。
- **不发请求**：`ai_section_card.dart:81-88` 的 `_toggleItem` 只 `setState`，不调用控制器/仓库；`条目点击和键盘激活不触发读取或生成请求` 通过（`loadCount`、`retryCount` 不变）。
- **Key**：`ai_keys.dart:61-65` 新增 `reportItem(section, ordinal)`，摘要 `sectionSummary` 保持不变；测试通过，无键冲突。

### 定向测试结果

- `flutter test test/field/ai/field_ai_page_test.dart --plain-name "条目级展开"`：**6 passed**
- `--plain-name "条目共享与板块边界"`：**5 passed**
- `--plain-name "条目状态重载"`：**4 passed**
- `--plain-name "条目无障碍与键盘"`：**3 passed**
- 单独 focus 用例（也包含于上述组）：**passed**

新增渲染测试 `ai_report_item_render_test.dart` 已只读检查：使用生产 `AiSectionCard`、真实字体与 390 宽长条目，覆盖折叠/展开两个 PNG；视觉结论按父 Agent 的验收，不在本轮重判。

### 非阻塞观察（不作为修复要求）

- 请求隔离用例主要通过点击触发；键盘走同一个 `_toggleItem`，代码无独立请求路径，未发现风险。
- 纵向拖动/方向仲裁沿用既有 `OverflowText`/`OverflowStack`，本次未改动这两处公共行为；新用例重点覆盖横向拖动与点击，不构成实现阻塞。
