# Coverage — frontend--field-ai

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

> Integration acceptance (2026-10-17): the full Flutter suite passed 1699 tests after the shared gesture fixes (verification.md). Earlier shared-component failures below are historical and superseded. Concrete API binding and live API integration remain explicitly deferred by Q-96; no production mock is connected.

Owner：`frontend--field-ai` DSH（官方 provider=deepseek-official / model=deepseek-flash）。
规格：`openspec/specs/frontend--field-ai/spec.md`（6 Requirement / 16 Scenario，sha256 `4c61de1a…`）。
变更：`openspec/changes/implement-frontend-specs/`（proposal / design / tasks 第 11 组）。
合同：`.cache/frontend-implementation/contracts/frontend--field-ai.md`（本 owner 公布）。

## 1. 已改文件（只在本 owner 所有权内）

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/field/pages/field_ai_page.dart` | `FieldAiPage`（`const` 可构造、`repository` / `clock` 可选注入）：页眉 + 统一下拉刷新 + `AsyncRegion` + 客观数据 + 报告区 |
| `pandora_actions/lib/field/features/ai/ai_month.dart` | 东八区自然日 / 自然月归属（`AiDay` / `AiMonth` / `kEast8Offset`） |
| `pandora_actions/lib/field/features/ai/ai_analysis_models.dart` | `AiSection`（三个固定字段）、`AiReport`、`AiGenerationFailure`、`AiTaskRecord`、`AiJournalRecord`、`AiAnalysisSnapshot` |
| `pandora_actions/lib/field/features/ai/ai_report_text.dart` | `parseAiReportText`：条目 / 段落切分 + 摘要（完整首个要点） |
| `pandora_actions/lib/field/features/ai/ai_objective_stats.dart` | `computeAiObjectiveData`：完成率口径、状态计数、最近截止、日志记录情况 |
| `pandora_actions/lib/field/features/ai/ai_analysis_repository.dart` | `AiAnalysisRepository` 端口、`mapAiReadFailure`（→ 共用 `AppFailure`）、`UnavailableAiAnalysisRepository`（默认如实失败） |
| `pandora_actions/lib/field/features/ai/ai_analysis_controller.dart` | `AiAnalysisController`：复用 `LoadCoordinator` 的读取协调 + 客观数据计算 + 三个板块展开状态（公开构造为 factory，字段用定位 initializing formals） |
| `pandora_actions/lib/field/features/ai/ai_copy.dart` | 页面全部文案（无分析内容、无编造结论） |
| `pandora_actions/lib/field/features/ai/ai_format.dart` | 日 / 月粒度格式入口（复用 `AppDate`） |
| `pandora_actions/lib/field/features/ai/ai_keys.dart` | 稳定 Key（测试与集成断言锚点） |
| `pandora_actions/lib/field/features/ai/ai_notice.dart` | 如实提示条（生成失败不带走重试；读取失败带数据区重试） |
| `pandora_actions/lib/field/features/ai/ai_objective_panel.dart` | 客观数据两卡（任务 / 日志） |
| `pandora_actions/lib/field/features/ai/ai_section_card.dart` | 单个分析板块（摘要 / 展开 / 收起 / 缺失 / 没有报告） |
| `pandora_actions/lib/field/features/ai/ai_text_region.dart` | `AiTextRegion`（单行→`OverflowText`，多行→`ReadOnlyText`）、`AiReportBody`（`OverflowStack` 逐条呈现） |
| `pandora_actions/test/field/ai/ai_test_support.dart` | 测试替身与固定「现在」/日期 |
| `pandora_actions/test/field/ai/ai_report_text_test.dart` | 切分与摘要规则（10 例） |
| `pandora_actions/test/field/ai/ai_objective_stats_test.dart` | 东八区口径、完成率、日志统计（16 例） |
| `pandora_actions/test/field/ai/ai_analysis_controller_test.dart` | 读取 / 并发 / 超时 / 过期 / 权限 / 展开（19 例） |
| `pandora_actions/test/field/ai/ai_analysis_repository_test.dart` | 默认未连接实现如实失败、失败归一化（6 例） |
| `pandora_actions/test/field/ai/field_ai_page_test.dart` | 页面级实际交互（24 例） |

未改动（明确不属于本 owner）：`lib/core/**`、`lib/admin/**`、其它 `lib/field/pages/**`、`lib/field/navigation/**`、两端 `*_app.dart`、`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`、Git。

用例数 75 = 10 + 16 + 19 + 6 + 24，与实跑输出 `+75: All tests passed!` 一致（见 §5）。

## 1b. 父首轮静态验收（`diagnostics/frontend--field-ai.log`）的处理

| 诊断 | 位置 | 处理 |
|---|---|---|
| `undefined_class` Undefined class 'AiObjectiveData' | `field_ai_page.dart:115` | **本轮修复**：补 `import '../features/ai/ai_objective_stats.dart';`（`AiObjectiveData` 定义在该文件，不随 `ai_analysis_models.dart` 传递） |
| `prefer_initializing_formals` info | `ai_analysis_controller.dart:25` | **本轮修复**：公开构造改为 `factory AiAnalysisController({repository, clock, timeout})`，委托私有**定位**构造 `AiAnalysisController._(this._repository, this._clock, this._timeout, this._coordinator)` —— 私有字段不能作命名参数，故不再用「命名参数 + 字段赋值」；公开签名（含 `timeout` 默认值）不变 |
| `undefined_class` / `undefined_function` `UnavailableAiAnalysisRepository`、`mapAiReadFailure`（`ai_analysis_repository_test.dart` 共 14 条） | 同上 | **同一轮已修复**：该测试补 `import '.../ai_analysis_repository.dart';`（Dart 的 import 不传递，不能靠 `ai_test_support.dart` 间接带入）。日志为修复前的快照，当前文件已具备该 import |
| 公共 UI 签名复核 | `paper_ui.dart` barrel、`paper_card/paper_button/paper_feedback/page_header/paper_overflow_*/paper_read_only_text/field_page_frame/load_coordinator`、`theme/app_theme.dart`、`errors/app_failure.dart`、`field/navigation/field_page_visibility.dart` | **逐个复核**：本页使用的构造参数与成员全部仍然存在且同名同型；`AsyncRegion.isRefreshing` 的 Column 无界高度缺陷仍在（继续规避，见 §4 第 6 条） |
| `unnecessary_import` info（首轮实跑 analyze 发现） | `field_ai_page.dart:7` | **实跑修复**：该 owner 已把 `FieldPageFrameState` 加入 `paper_ui.dart` 的 barrel `show` 清单，本页删除直接 import `core/ui/field_page_frame.dart`，恢复「页面只从 `paper_ui.dart` 取公共控件」。修后 `flutter analyze` → `No issues found!` |

## 1c. 集成审查整改（产品可见文案 / 阻塞表述 / 跨 owner 复核）

| 审查意见 | 处理 | 证据 |
|---|---|---|
| `UnavailableAiAnalysisRepository.load` 抛给页面的文案含「接口尚未接入…这里不是暂无数据，也没有可代替的本地结果」等实现说明 | 用户可见文案改为 `AiCopy.serviceUnavailableMessage` =「服务暂时不可用，请稍后重试。」；技术补充说明改走 `AppFailure.developerDetail`（核心已声明「不得展示给用户」），诊断串里仍可查 | `ai_analysis_repository_test.dart` ›「失败说明是普通可理解的服务不可用文案…」「诊断补充说明只进 developerDetail，不展示给用户」 |
| 同类实现文案排查（`AiCopy` / `mapAiReadFailure`） | ① `mapAiReadFailure`：超时 →「读取超时，请稍后重试。」（不再写「已按失败处理」），取消 →「读取已取消。」（不再透传协调器 reason「本轮读取已作废」），未归类异常 → 复用 `loadFailedFallbackMessage`（不再说「未预期的错误」）；② `AiCopy.sectionMissing(fieldName)` → `sectionMissingMessage` =「该板块内容缺失。」（不再打印后端字段名）；③ `deniedMessage` 去掉「本页不提供查询他人报告的入口／可见范围由服务端权限判定」meta 说明；④ `generationRetryNotOffered` →「报告由系统自动生成，无需手动触发。」 | `ai_analysis_repository_test.dart` 的 `_expectPlainUserCopy` 对**所有**用户文案断言不含「接口 / 适配器 / 契约 / OpenAPI / Mock / DTO / 派生 / 尚未接入」；`field_ai_page_test.dart` 在失败页与字段缺失场景断言页面文本不含字段名与上述词 |
| coverage 把 API 联调标为「阻塞级」 | 按最新 Q-96 改为「用户明确后置、不是本页完成前提」，仍诚实记录后续联调工作与「不宣称接口已完成」 | §4 第 1 条 |
| 复核 `AsyncRegion` 跨 owner 缺陷是否仍真实 | **已修复**（`LayoutBuilder` + `Flexible(loose)`，并点名 ListView 场景），本页恢复 `isRefreshing`，回归用例实跑通过 | §4 第 6 条；`field_ai_page_test.dart` ›「已有内容时刷新进行中…」 |
| 不得越权改 core | 未改 `lib/core/**`（本页只在自身范围调整调用与文案） | `result.json` 的 `source_hashes_*` 只覆盖本 owner 文件 |



### Requirement 1「呈现客观数据」

| Scenario | 实现位置 | 验证证据 | 未完成 / 外部依赖 |
|---|---|---|---|
| 客观数据呈现 | `ai_objective_panel.dart`（任务卡：完成率、本月截止任务按四状态计数、最近截止；日志卡：本月已记录天数、最近记录日期、今天是否已记录）；`field_ai_page.dart` 组装 | `field_ai_page_test.dart` ›「呈现任务的时间与状态、以及日志的记录情况」（断言 `50%`、四状态计数 `1/1/1/0`、`2026.09.20 周日`、`2 天`、`2026.09.09 周三`） | 真实数据需后端适配（见 §3） |
| 客观数据来自既有记录 | `computeAiObjectiveData`（唯一计算入口，输入只有任务与日志记录）；页面无任何输入控件 | `ai_objective_stats_test.dart` 全组；`field_ai_page_test.dart` ›「页面只读：没有输入控件，也没有查询他人报告的入口」（`TextField` / `TextFormField` 均 `findsNothing`） | 无 |
| 按自然月呈现完成率 | `ai_month.dart`（东八区归属）+ `AiTaskMonthStats`（分子 `closed`、分母 `ongoing + closed`、`pendingReview`/`rejected` 双排除、`completionPercent == null` 时不显示 0%） | `ai_objective_stats_test.dart` ›「分子只计已关闭…」「只有待审核或已驳回时分母为零…」「按截止日期归属月份…」「东八区边界…属于 9 月」「跨月后切换到新月份」「百分比四舍五入」；`field_ai_page_test.dart` ›「分母为零显示『暂无可统计任务』，不显示 0%」（`find.text('0%')` → `findsNothing`） | 无 |

### Requirement 2「分析结果分为三个独立板块」

| Scenario | 实现位置 | 验证证据 | 未完成 / 外部依赖 |
|---|---|---|---|
| 三个板块 | `AiSection`（`portrait` / `recentAdvice` / `careerAdvice`，标题与字段名逐字对应）；`ai_section_card.dart` 每板块一卡；`field_ai_page.dart` 按 `AiSection.values` 渲染，不增不减 | `field_ai_page_test.dart` ›「三个板块各有标题，内容分别来自三个固定字段」（三标题各一，摘要分别等于三个字段的首个要点） | 无 |

### Requirement 3「默认摘要并独立展开全文」

| Scenario | 实现位置 | 验证证据 | 未完成 / 外部依赖 |
|---|---|---|---|
| 初始摘要 | `ai_section_card.dart`（默认渲染 `AiKeys.sectionSummary` 摘要区 + 「展开全文」按钮）；`AiAnalysisController._expanded` 初始为空 | `field_ai_page_test.dart` ›「初始为摘要：只读到首个要点，其余要点尚未展开」；`ai_analysis_controller_test.dart` ›「初始全部为摘要」 | 无 |
| 摘要取完整首个要点 | `parseAiReportText` 的 `summary`（首个 `- ` 行去掉标记后的**完整**文本；无条目时取首段全文）；`AiTextRegion` 不做任何截断 | `ai_report_text_test.dart` ›「摘要为首个要点的完整文本，不截断、不加省略号」（80 字整段相等）；`field_ai_page_test.dart` ›「摘要取完整首个要点：80 字要点不被截断、不加省略号」（`summary.length == 80`，展开后原文逐字相等） | 无 |
| 单条要点与单行内容 | `ai_report_text.dart`（单条时摘要即该条）；`ai_text_region.dart`：不含换行 → `OverflowText`（自动滚动 + 手动拖动；宽度未超出时不滚动、不给提示，均由 design-language 组件保证） | `ai_report_text_test.dart` ›「只有一条要点时摘要即该条完整文本」；`field_ai_page_test.dart` ›「单行内容走单行自动滚动区，多行段落走独立纵向滚动区」（`OverflowText` / `ReadOnlyText` 结构断言） | 自动滚动与拖动手势本身的实现与验证归 `frontend--design-language`（本页只负责把完整原文交给该组件，不复制实现） |
| 同时展开 | `AiAnalysisController.toggleSection` 只增删当前板块，不触碰其他板块 | `field_ai_page_test.dart` ›「两个板块可同时展开，职业规划建议不被自动改变」；`ai_analysis_controller_test.dart` ›「展开个人画像后再展开近期建议」 | 无 |
| 独立收起 | 同上（每板块各自一个「展开全文 / 收起」按钮） | `field_ai_page_test.dart` ›「收起其中一个板块：仅该板块回到摘要，其他板块保持展开」；`ai_analysis_controller_test.dart` ›「收起其中一个」 | 无 |

### Requirement 4「全文采用统一且可完整阅读的层级」

| Scenario | 实现位置 | 验证证据 | 未完成 / 外部依赖 |
|---|---|---|---|
| 已有条目内容 | `parseAiReportText`：`- ` 行→`AiBulletItem`（`ordinal` 按原顺序）；`AiReportBody` 用 `OverflowStack` 逐条呈现（序号 + 完整文本）；三板块共用同一 `AiSectionCard` → 层级与间距一致 | `ai_report_text_test.dart` ›「每个 `- ` 行是一个条目，序号与顺序保持内容原顺序」「条目与段落混合时保持内容原顺序」；`field_ai_page_test.dart` ›「展开全文按原文顺序呈现全部条目」（原文相等、序号 `[1,2,3]`） | 无 |
| 纯文本与长内容 | 无条目时 `AiReportBody` 走 `ReadOnlyText(maxHeight: …)`（独立纵向滚动、隐藏滚动条外观、不截断、不伪造小节）；条目超出高度时由 `OverflowStack` 提供纵向拖动 | `field_ai_page_test.dart` ›「纯段落字段展开后保留原文段落，不伪造条目小节」（`hasItems == false`、段落逐块相等、`raw` 逐字相等）；`ai_report_text_test.dart` ›「非 `- ` 开头的内容按原顺序保留为段落」 | 滚动条外观隐藏与按需提示的实现归 `frontend--design-language` |

### Requirement 5「预览与排版不编造分析内容」

| Scenario | 实现位置 | 验证证据 | 未完成 / 外部依赖 |
|---|---|---|---|
| 摘要来源 | 摘要只由 `parseAiReportText` 从对应字段原文取首个要点；`ai_copy.dart` 只有标签与口径说明，无任何结论 / 建议 / 评分文本；页面不调用模型、端口也没有生成动作 | `field_ai_page_test.dart` ›「生成失败如实呈现…」中的 `find.textContaining('重新生成')` → `findsNothing`、`'手动生成'` → `findsNothing`；`ai_report_text_test.dart` ›「摘要取首个要点的完整文本」 | 无 |
| 字段缺失不补内容 | `AiReport.hasContent`（`null` 或纯空白都算缺失）；`ai_section_card.dart` 渲染「该板块内容缺失：报告未返回 `<field>` 字段。」，不用其他板块顶替、不显示展开入口 | `field_ai_page_test.dart` ›「字段缺失不补内容：缺失板块说明缺失，其他板块照常呈现」（`recentAdvice: null`、`careerAdvice: '   '`，另一板块不受影响且无展开按钮） | 无 |

### Requirement 6「报告日期与生成失败如实呈现」

| Scenario | 实现位置 | 验证证据 | 未完成 / 外部依赖 |
|---|---|---|---|
| 注明报告日期 | `AiReport.reportDate`（东八自然日）+ `ai_format.dart` → `AppDate.day`（`YYYY.MM.DD 周X`）；`field_ai_page.dart` 在报告区顶部呈现 | `field_ai_page_test.dart` ›「报告日期按 `YYYY.MM.DD 周X` 呈现且星期真实」（`2026.09.01` → `报告日期 2026.09.01 周二`，独立核对为真实星期二） | 格式实现归 `frontend--design-language`（`AppDate.day`，实际文件已核对） |
| 生成失败如实呈现 | `AiGenerationFailure` 与 `AiReport` 分开承载；`ai_notice.dart` 生成失败条（**无**任何重试 / 重新生成动作）+ 旧报告按自身 `reportDate` 继续呈现 + 明确「下方报告为 `<date>` 生成，不是本次生成的结果」 | `field_ai_page_test.dart` ›「生成失败如实呈现：旧报告按自身日期可读，且没有重生入口」（横幅存在、日期为 `2026.08.31 周一`、摘要仍可读、横幅内 `PaperButton` → `findsNothing`）；`ai_analysis_controller_test.dart` ›「读取结果区分『有旧报告』与『本次生成失败』」 | 生成由系统在日志保存后自动触发，属 `backend--ai-report`；本页不实现也不提供入口（Q-95 暂缓） |
| 当天没有报告 | `AiAnalysisSnapshot.report == null` 是**成功的缺席状态**（不是失败）；三个板块各自渲染「没有报告」，不显示默认画像 / 建议，也没有展开入口 | `field_ai_page_test.dart` ›「当天没有报告：三个板块如实显示『没有报告』」（三处 `sectionAbsent`、无展开按钮、无报告日期行、无画像文本）；`ai_analysis_controller_test.dart` ›「当天没有报告是成功的缺席状态，不是失败」 | 无 |

## 3. 设计语言与交互合同的落地（非本规格 Requirement，但适用）

| 合同条款 | 实现 | 证据 |
|---|---|---|
| 页眉承载业务上下文、不设刷新入口、不重复栏目名 | `PageHeader(contextLabel: 当前统计月份)`；页面无页眉刷新图标 | `field_ai_page_test.dart` ›「页眉不重复栏目名，也不提供刷新入口」（`PageHeader.exposesRefreshAction == false`、无 `AI 分析` 文本、`2026.09` 为真实上下文） |
| 统一支持下拉刷新，刷新不隐式生成 | `FieldPageFrame(onRefresh: controller.refresh)`；`refresh()` 只调 `repository.load` | `field_ai_page_test.dart` ›「下拉刷新只重新读取现有数据，不发起任何生成」（读取次数 1→2，展开状态保留） |
| 刷新保留上下文与已展示内容、失败可识别且可再试 | 失败不清空快照；已有内容时用 `refreshFailureBanner` 提示 + 数据区重试 | `field_ai_page_test.dart` ›「刷新失败保留旧内容，可识别并可再次尝试」；`ai_analysis_controller_test.dart` ›「刷新保留已展示内容」 |
| 刷新复用加载协调（并发合并 / 超时 / 作废） | 控制器直接复用 `LoadCoordinator`（`read` / `refresh` / `cancel` / `LoadRequest.timeout`）；数据区重试改走 `FieldPageFrameState.retry()`，与下拉复用同一个 `RefreshController` 指示 | `ai_analysis_controller_test.dart` ›「在途读取不叠加并发：下拉刷新与重试合并到同一轮」「读取超时按失败处理，超时之后到达的响应不回写页面」「超时后重新读取可成功，且不被上一轮迟到响应覆盖」；`field_ai_page_test.dart` ›「读取失败显示失败文字与数据区重试，重试后读到数据」（走 `AsyncRegion.onRetry` → `FieldPageFrameState.retry`） |
| 已有内容时刷新进行中不遮旧内容、不出现布局异常 | `AsyncRegion(isRefreshing: controller.isRefreshing)` 提供内容区轻量提示（该 owner 已修好可滚动 child 的无界高度缺陷）；数据区重试走 `FieldPageFrameState.retry()`，与下拉共用同一 `RefreshController` | `field_ai_page_test.dart` ›「已有内容时刷新进行中：旧内容保持可读，且不出现布局异常」（ListView 正文停在进行中刷新态，断言旧内容仍在、`tester.takeException()` 为 `null`） |
| 产品文案不暴露实现状态 | `AiCopy` 全部用户可见文字；技术原因只进 `AppFailure.cause` / `developerDetail` | `ai_analysis_repository_test.dart` ›「失败说明是普通可理解的服务不可用文案…」「诊断补充说明只进 developerDetail，不展示给用户」＋ `_expectPlainUserCopy`；`field_ai_page_test.dart` ›「默认构造（未注入 repository）如实失败…」（页面不得出现「接口/适配器/契约/OpenAPI/Mock/尚未接入」）、›「字段缺失不补内容…」（不得出现后端字段名） |
| 页面不留下常驻动画 / 挂起定时器（外壳与集成用 `pumpAndSettle` 推进时不挂住） | 失败态与就绪态都只有一次性动画；读取超时定时器由 `LoadCoordinator` 在回包时取消 | `field_ai_page_test.dart` ›「失败与正常两种状态都能被 pumpAndSettle 收敛（无常驻动画 / 无挂起定时器）」；实跑 75 例全部在 `--timeout=30s` 内结束（无 180s 套件超时） |
| 页面不可见时不请求、不呈现加载态 | `didChangeDependencies` 读 `FieldPageVisibilityScope.isPageVisible` / `maybeOf`；不可见 → `controller.invalidate()`；`FieldPageFrame(isVisible:)` | 控制器可见性组测试 4 例；外壳侧的可见性切换验证属 `frontend--field-navigation` |
| 失败用统一类型、不各自定义异常 | 端口抛 `AppFailure`；页面用 `failure.userMessage` 呈现；无报告 / 生成失败 / 读取失败 / 权限拦截四态互相区分 | `ai_analysis_repository_test.dart`（归一化 3 例）；`ai_analysis_controller_test.dart` ›「权限被拦截：denied 且不提供报告内容」「当天没有报告是成功的缺席状态」 |
| 任务状态着色与完整状态名 | 复用 `TaskStatusChip` 与 `TaskStatus`，不复制配色 | `field_ai_page_test.dart` ›客观数据测试（四状态计数行） |

## 4. 真实剩余（未完成 / 外部依赖，不隐藏）

1. **真实接口联调尚未进行（按 Q-96 属用户明确后置，不是本页完成前提）**：业务 OpenAPI 当前为空
   （`lib/core/api/generated/**` 无业务 paths / schemas），因此**本轮不绑定具体 API**。
   生产默认实现是 `UnavailableAiAnalysisRepository`：进入页面会**如实报读取失败**并给出普通用户
   可理解的说明（不返回空结果、不返回演示数据、不接 Mock）。页面已按消费需求定义好应用层端口与
   全部状态 / 交互，后续契约确认后生成共享客户端→实现独立适配器→联调，届时另行验收接口集成，
   本页**不宣称接口已完成**。该后续工作按 Q-96「具体 HTTP 绑定及真实业务联调不属于用户调整后的
   本轮交付前提」记录，**不构成当前前端完成的阻塞**。
2. **导航接线已由导航 owner 完成（本 owner 未改其文件）**：`lib/field/navigation/field_page_slots.dart`
   的 `ai` 槽位默认 `const FieldAiPage()`，其 `field_page_router_test.dart` 已断言点开「AI 分析」后
   `find.byType(FieldAiPage)`（该测试用的默认构造 → 生产默认 `UnavailableAiAnalysisRepository` → 如实失败态，
   页面在该态不含持续动画，可被 `pumpAndSettle` 收敛）。本 owner 只核对签名一致（`repository` / `clock` 均可选），
   不改导航。
3. **本范围 analyze / test 已实跑通过**（见 §5），不再是「待父跑」；两端 release 构建与
   浏览器/设备运行证据仍归父的集成阶段（本 owner 不跑全库与构建）。
4. **跨 owner 组件行为**：`OverflowText` / `ReadOnlyText` / `OverflowStack` / `PullToRefresh` /
   `AsyncRegion` 的滚动、手势与提示细节由 `frontend--design-language` 自身的测试负责；
   本页只保证把**完整原文**交给它们并按合同选择组件。
5. **未做的写操作**：本页没有任何写操作 —— 报告生成由系统在日志保存后自动触发，
   手动生成与失败重生按 Q-95 暂缓，页面不提供入口（测试断言横幅内无按钮、无「重新生成」文案）。
6. **跨 owner 缺陷（`AsyncRegion.isRefreshing`）：该 owner 已修复，本页已恢复使用** ——
   原先 `phase == ready && isRefreshing == true` 会把 `child` 放进没有 `Expanded` 的 `Column`，
   纵向可滚动内容拿到无界高度并抛 `Vertical viewport was given unbounded height`。
   现实现改为 `LayoutBuilder` + `Flexible(fit: loose)`（外层无高度上限时退回按内容撑开的 Column），
   并在注释里点名 ListView / SingleChildScrollView 场景。本页因此**恢复**
   `AsyncRegion(isRefreshing: _controller.isRefreshing)`，并仍把数据区重试接到
   `FieldPageFrameState.retry()`（与下拉共用同一 `RefreshController`）。修复由实跑确认：
   `field_ai_page_test.dart` ›「已有内容时刷新进行中：旧内容保持可读，且不出现布局异常」
   让 ListView 正文停在进行中刷新态并通过（`takeException()` 为 `null`）。本 owner 未改 core。
7. **（已解决）barrel 导出缺口**：`FieldPageFrameState` 先前未在 `paper_ui.dart` 的 `show` 清单中，
   本页曾直接 import 其文件；该 owner 现已把它加入 barrel，本页已删除多余 import
   （`flutter analyze` 报 `unnecessary_import` 并已修），页面恢复「只从 `paper_ui.dart` 取公共控件」。
8. **跨 owner 观察（供父统一处理，本 owner 未越权改）**：同类「把接口 / 契约状态写进用户可见文案」
   的问题还出现在其它 owner 的默认实现里（例如
   `lib/field/features/calendar/calendar_repository.dart`、`lib/field/features/home/home_repository.dart`、
   `lib/field/features/profile/profile_repository.dart`、
   `lib/field/features/personal_top_tasks/personal_top_tasks_repository.dart`、
   `lib/admin/features/home/admin_home_repository.dart`、
   `lib/admin/features/organization/organization_repository.dart`、
   `lib/admin/features/task/task_failures.dart` 的 `defaultMessage` / `detail`，及其断言这些字样的测试）。
   本页只收敛自己的范围；本页现有用户可见字符串已无这些字样（grep 复核）。

## 5. 真实执行记录（本 owner 自跑，非「父待跑」）

命令（工作目录 `E:\AI\pandora-actions`）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--field-ai
```

helper 实际执行的两项（单飞 worker，`--concurrency=1`，每套件 180 秒硬超时）：

| 检查 | 命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| analyze | `flutter analyze --no-pub lib/field/features/ai lib/field/pages/field_ai_page.dart test/field/ai` | **0** | `No issues found! (ran in 2.3s)` | `.cache/frontend-implementation/self-check/frontend--field-ai/analyze.log` |
| test | `flutter test --no-pub --concurrency=1 --timeout=30s test/field/ai` | **0** | `+75: All tests passed!`（75 通过 / 0 失败，测试耗时约 5 秒） | `.cache/frontend-implementation/self-check/frontend--field-ai/test.log` |

- 机器可读结果：`.cache/frontend-implementation/self-check/frontend--field-ai/result.json`
  （`checks[].exit_code` 均为 0；`source_hashes_before == source_hashes_after`，期间无他人改动本范围文件；
  已用 `Get-FileHash` 复核 20 个被分析文件与该次绿色运行一致）。
- 最终一次运行（含 §1c 文案整改、恢复 `isRefreshing`、字段映射断言）：
  `2026-10-16T18:49:44Z` 起，`2026-10-16T18:50:00Z` 止。
- 全过程自修复后重跑：① `field_ai_page.dart` 的 `unnecessary_import`（barrel 已导出
  `FieldPageFrameState`）；② 新增收敛用例自身的设计问题（同类型同 key 的 `pumpWidget` 会复用旧 State，
  已用不同 `key` 强制新建）；③ 文案整改时 `AppFailure.cancelled` 工厂不接受 `developerDetail`
  （改用基础构造携带该诊断字段）。每次都按根因修，未放宽断言、未提高超时、未屏蔽异常。
- 本范围**没有**出现挂起：75 例全部在 30 秒单例超时内结束，`--timeout=30s` 与 180 秒套件超时均未触发。
  其中「失败与正常两种状态都能被 pumpAndSettle 收敛（无常驻动画 / 无挂起定时器）」直接钉住
  「外壳/集成用 `pumpAndSettle` 推进本页不会挂住」这一属性（失败态与就绪态各一次）。
- 用户可见字符串复核：`Select-String` 对本范围 lib 文件扫描「接口 / 适配器 / 契约 / OpenAPI / Mock / DTO」
  结果为 **0 命中**（这些词只出现在代码注释里）。
- 旧失败摘要 `.cache/frontend-implementation/runtime-failures/frontend--field-ai.log` **不存在**，
  即本范围此前没有被观察到的运行期失败。

## 6. 父仍需执行的命令（集成阶段，非本 owner）

```powershell
cd E:\AI\pandora-actions\pandora_actions
flutter analyze                 # 全库
flutter test                    # 全库
flutter build web -t lib/main_field.dart --release
flutter build web -t lib/main_admin.dart --release
```

## 7. Pending decisions（报父，不擅自改需求）

- **D1 · 已完成率百分比取整方式**：规格只规定分子 / 分母与「分母为零显示暂无可统计任务」，
  未规定小数处理。本页采用四舍五入（`(closed * 100 / denominator).round()`，如 1/3 → `33%`）。
  若需求方要求向下取整，只需改 `AiTaskMonthStats.completionPercent` 一处，已有测试覆盖。
- **D2 · 摘要去掉 `- ` 标记本身**：规格措辞为「首个要点（`- ` 开头的首行及其全部文本）」，
  本页把标记视为条目符号，摘要承载标记之后的**完整**文本（不截断、不改写）；展开全文仍以 `raw`
  原文逐字呈现。若需求方要求摘要连标记一起显示，改 `parseAiReportText` 的 `summary` 取值即可。
- **D3 · 客观数据里「日志的记录情况」的字段范围**：规格未固定指标集合。本页取
  「本月已记录天数 / 最近记录日期 / 今天是否已记录 / 合计记录天数」，全部由日志记录直接算出，
  未引入新业务口径（不读日志原文内容，不改写原文）。
- **D4 · 无条目（纯段落）字段的摘要**：`backend--ai-report` 规定字段取值按要点组织，纯段落属边界情形。
  按「不编造、不截断」取首个段落全文作摘要（而不是留空或另行生成）。
- **D5 · 生成失败时页面不提供任何重试动作**：按 Q-95（手动生成 / 失败重生暂缓）执行；
  读取类失败仍提供数据区重试（只重新读取，不触发模型）。两者在 UI 上可区分且已由测试固定。
- **D6 · 权限被拦截时是否仍显示已加载的旧报告**：本页选择不显示（`isDenied` 优先于 `hasData`），
  避免在权限可能已变化时继续展示报告内容；读取类失败则按合同保留旧内容。
  若需求方要求「已展示内容一律保留」，改 `field_ai_page.dart` 的 `_asyncPhase` 一处。
- **D7 · `AsyncRegion.isRefreshing` 的规避（已解除）**：该 owner 已修好「可滚动 child 拿到无界高度」
  的缺陷（`LayoutBuilder` + `Flexible(loose)`），本页**已恢复** `isRefreshing: _controller.isRefreshing`
  （详见 §4 第 6 条）。数据区重试仍走 `FieldPageFrameState.retry()`，与下拉共用同一 `RefreshController`。
- **D8 · 产品可见文案的边界（本轮新增规则）**：`AiCopy` 中的每一句用户可见文字都不得出现
  接口 / 适配器 / 契约 / OpenAPI / Mock / DTO 或后端字段名；技术原因只进
  `AppFailure.cause` / `developerDetail`、代码注释与 coverage。已由
  `ai_analysis_repository_test.dart` 的 `_expectPlainUserCopy` 与 `field_ai_page_test.dart`
  的渲染断言双向固定。若后续认为某些技术信息应当对用户可见（例如运维场景），需先确认再改。
