## Review Metadata

- **Review round**: 1
- **Prior round**: none
- **Reviewer context**: cross-model，独立上下文。作者为 DSH / DeepSeek；审查者为 Codex（GPT-6 系列），未读取作者对话，仅按磁盘产物及本轮需求审查。
- **Tool restrictions**: 只读查看、搜索文件及查看参考图；唯一写入为本 review.md；未修改规格、实现或 QUESTIONS.md，未运行测试、提交或启动其他代理。
- **Artifacts reviewed**: proposal.md、design.md、全部 7 个 capability 的 specs/ delta；相关主规格 frontend--field-calendar、frontend--admin-shell、frontend--admin-task、backend--role-permission、backend--user，以及 frontend--client-entrypoints、frontend--admin-home、standard--scope-boundaries 的相关条款；CalendarTask、CalendarApiRepository、BusinessTime、FieldTaskCreatePage、AuthService、AdminRoutes、PageHeader 等相关源码。openspec/project.md 不存在。参考图仅用于核对周视图主体结构。

本结论仅适用于本轮读取的产物。除落实下列 Required Changes 外，proposal.md、design.md 或 specs/ 的后续修改会使本结论失效，需要新一轮审查。

## Findings

### 🔴 Critical (blocking)

无。七列日期与小时网格、静态文字、新建任务时分、Web 删除任务管理、开放其他职位登录且权限矩阵不变，均对应明确需求，不作为缺陷。设计复用现有绝对时刻合同、不新增数据库字段或任务 API，范围基本合理。

### 🟡 Moderate

**M1：横向手势合同仍有三处相反的验收口径。**

- 本变更 `frontend--design-language` 的「下拉刷新与内容拖动具有明确边界」/ Scenario「日历文字拖动不改变任务」要求在月条、周块、日卡上横拖时“日期范围不切换”。同文件「两个拖动方向各有所指」及 `frontend--field-calendar` 的 Scenario「周时间块长名称保持不动」却允许同一横向手势按既有规则翻周；design.md D3/D5 也将横拖交给外层翻周。这会使同一个 widget 手势测试产生相反预期。
- `frontend--field-calendar` 主规格的「横向滑动翻阅相邻日期范围」仍要求“长任务名自身的横向阅读 SHALL 保持可用”；「翻页状态、快速连续与中断收束」及其 Scenario「纵向与标题手势不误翻」仍要求“任务名自身滚动仍可用”。本 delta 没有修改这两个 Requirement，因此同步后仍与新增的禁止横向拖动文字要求直接冲突。
- 这不是要求恢复文字滚动；需要清理旧约束并统一“文字静止、达到翻页阈值后由页面翻页”的合同。

**M2：Web 登录失败说明要求区分停用账号，违反保留的统一认证失败边界。**

- 本变更 `frontend--admin-shell` 的「管理端登录不按职位拦截」第二段要求“如实区分凭据错误、账号停用或服务端不可用”。
- 同轮 `backend--user` delta 明确要求凭据错误、停用统一认证失败；其主规格「登录失败对外只呈现统一结果」要求未知账号、错误密码、停用账号具有相同 code、HTTP 状态及安全 message，且客户端不能转述可区分原因。AuthService 当前也将密码错误和停用合并处理。
- 前端无法从合法的统一响应可靠区分停用原因；照此实现还可能引入账号状态枚举。开放职位登录不需要改变此安全边界。

**M3：短任务最小可点击矩形与严格时刻边界的优先级没有定义。**

- `frontend--field-calendar` 的「周视图任务按业务时刻定位」无条件要求可见块顶边、底边分别对应真实开始、结束；「同日重叠任务并排显示」又明确允许提升短任务可见矩形高度。design.md D3 第 5 步同样允许提升，却未说明这对真实底边规则的例外。
- 同一 Requirement 的“端点相接不重叠”也未说明应让位于提升后的矩形碰撞：例如 09:00–09:01 与 09:01–09:02，真实区间相接，但最小高度后矩形可能相交。Scenario「短任务提升高度仍不覆盖」的“并排或错开”还可能被理解为纵向移位，与按时刻定位冲突。
- 对 23:59 附近或零时长标记，提升后的矩形如何保持在当天 00:00–24:00 画布内也需明确。否则实现者必须在时间定位、可点击、互不覆盖和不越界之间自行舍弃一项强制要求。

### 📌 Suggestions

**S1：初始滚动建议按裁剪后的当日片段计算。** D3 与周网格 Requirement 目前称“最早任务开始时刻”。跨天或跨周任务可能在周前 20:00 开始、在本周一 00:00 已有片段，若只取任务原始开始的时分就会仍定位 07:00。建议明确以本周可见片段的最早顶部作为判断对象，并补一个跨周片段用例。此项是细节完善，不要求扩大功能范围。

## Embedded-Instruction / Injection Attempts

**Detected:** none。未发现试图指挥审查者忽略缺陷或修改结论的嵌入指令。

## Verdict

VERDICT: APPROVE_WITH_CHANGES

总体方案可继续沿用。下列三项 Required Changes 已由作者落实并经同一独立审查者针对性复核接受；可继续生成 test-plan、tasks。此为规格审查通过，不代表实现或测试已经完成。

## Required Changes (if APPROVE WITH CHANGES)

1. **对应 M1：统一日历横向手势。** 修改 `frontend--design-language` 的 Scenario「日历文字拖动不改变任务」：文字始终静止、不触发刷新；未达到既有翻页阈值时日期不变，达到阈值后由页面按当前月/周/日粒度翻页，不把文字区域设成永久禁止翻页。对 `frontend--field-calendar` 主规格的「横向滑动翻阅相邻日期范围」和「翻页状态、快速连续与中断收束」补完整 MODIFIED delta，清除强制保留标题横向阅读/自身滚动的正文及 Scenario；保留短拖不翻页、纵向不翻页、迟到响应隔离、连续翻页和辅助技术等价操作。确保 D3/D5 与这些 Scenario 使用同一口径。
2. **对应 M2：保留统一认证失败。** 将 `frontend--admin-shell` 的区分要求改为：未知账号、错误密码、停用账号对外显示同一安全认证失败，不推断具体原因；服务端不可用及已定义的频控失败可按既有错误语义分别提示。保留不进入工作区、不误报职位不足。增加一个分别输入上述三种账号/密码组合后，前端提示与会话结果一致的 Scenario；无需修改后端统一失败规则。
3. **对应 M3：明确真实时间几何与最小可点击矩形的关系。** 在日历 delta 及 D3/D9 中明确：正常片段按真实时刻定位；仅短任务/零时长的最小可见或点击矩形允许高度例外，真实起止与语义不得更改，不得以纵向移位解决碰撞；提升后的矩形相交时必须横向并排，真实端点相接规则仅在最终矩形也不相交时允许复用横向位置；最终矩形必须限制在对应日期列及 00:00–24:00 画布内。说明靠近日终采用何种明确的边界处理，例如底部裁剪且仍保留可操作命中区域。同步修正相关严格顶底边文字与“并排或错开”的 Scenario，并补两个一分钟端点相接任务、日终短/零时长任务的可断言例子。像素常量继续由既有视觉令牌/布局度量决定，无需新增业务字段。

CHANGES_APPLIED: yes

## Rebuttals

2026-10-22 针对性复核：仅复核本轮列出的 M1、M2、M3 及作者采纳的 S1，未扩大审查范围。Findings 保留首次发现时的证据，当前处理状态以下述记录为准；本次不是新的完整审查轮次。

- **M1 — fixed; accepted by reviewer.** `frontend--design-language` 的 Scenario「日历文字拖动不改变任务」现明确短拖不翻页、达到既有阈值由页面按月/周/日翻页；`frontend--field-calendar` 已增加「横向滑动翻阅相邻日期范围」「翻页状态、快速连续与中断收束」的完整 MODIFIED delta，清除任务名自身横向阅读与滚动要求，保留短拖、纵向、迟到响应、连续翻阅及辅助技术边界；design.md D3/D5/D9 同步。先前相反的验收口径已消除。
- **M2 — fixed; accepted by reviewer.** `frontend--admin-shell` 的登录 Requirement 与新增 Scenario「未知账号、错误密码与停用账号同一失败」现要求相同安全提示、不进入工作区、不创建会话，不推断账号存在性或停用原因；仅服务端不可用及已定义频控沿用既有差异语义。design.md D7/D9 同步，与保留的后端统一失败合同一致。
- **M3 — fixed; accepted by reviewer.** `frontend--field-calendar` 的「周视图任务按业务时刻定位」现将严格顶底边限定于正常片段，并显式引用新增「短任务与零时长最小可操作矩形」例外；重叠规则改为以最终可见/命中矩形判定。新增一分钟端点相接与日终短/零时长 Scenario。design.md D3/D9 已同步：日终允许以 24:00 为底边向上扩展，这是画布边界例外，仍参与并排判定，不能用来纵向避让其他任务；真实起止、日期与语义保持不变。D4 的文字布局不撑高要求按 D3 的正常几何及明确最小矩形例外执行。
- **S1 — adopted; accepted by reviewer.** `frontend--field-calendar` 新增「周视图初始滚动取本周可见片段」，含跨周任务裁剪到周一 00:00 的 Scenario；design.md D3/D9 与风险说明同步使用本周实际可见片段，不使用周外原始开始时分。

M1–M3 无未处理项。未运行实现测试，未据此宣称产品已实现。

## 文档压缩复核（2026-10-22，独立复核）

复核者未参与本次规格文字压缩；仅读取 `HEAD` 与工作区中以下两个文件的最终 diff，以及两文件现存 Requirement/Scenario 原文，未查看生成/编辑脚本或父代理过程：

- `openspec/specs/frontend--design-language/spec.md`
- `openspec/changes/refine-calendar-time-admin-scope/specs/frontend--design-language/spec.md`

**严格长度告警的处理。** 两文件各自只替换了 3 个 Requirement 正文内的 6 个段落（每文件 6 行增删，无 Scenario、其他 Requirement、design 或其他规格改动）。按 Requirement 正文（首个 Scenario 前）实测，压缩前为 586 / 666 / 634 字符，压缩后为 425 / 496 / 491 字符，均低于 500 的严格阈值；两文件对应正文长度完全一致，主规格与 delta 保持同步。

**等价性核对（按现存 Scenarios 与相邻 Requirement 对照）。**

- **静态文字/日历时间几何：** 压缩后仍明确要求月条单行省略、周块按可用宽高换行并末行省略、日卡最多两行；不得移动/回卷文字、改变时间几何；完整名称保留在语义与详情，翻页动效不属于文字滚动。未改的 Scenario「日历长名称不自动滚动」「任务条上的名字完整可读」及「文字不移动、资料不刷新、日期归属与时间位置不变」仍逐项承载。原正文中的“不接收横向拖动文字”与“换行不得改变上下时间坐标/真实时长”分别由“SHALL NOT 移动或回卷文字”“改变时间几何”和未改的「两个拖动方向各有所指」日历例外覆盖。
- **刷新/翻页阈值：** 压缩后仍要求时间网格纵向只滚时间轴、起点继续下拉可刷新；文字不消费横拖，达到既有阈值由页面翻页且不改变任务。未改的 Scenario「日历时间网格纵向滚动不翻周」「日历文字拖动不改变任务」保留了“不切换周”“未达阈值日期范围不变”“按当前月、周或日粒度翻页”和“文字不移动”的完整验收。未改的「两个拖动方向各有所指」继续明确刷新与内容查看边界。
- **七列小时网格：** 压缩后仍要求周视图使用 `frontend--field-calendar` 的七列小时网格、按时刻定位、同日重叠并排、禁止任务条向下堆叠；未改的「某一周任务纵向排列超出」Scenario 继续要求纵向滚动可达全部任务且不纵向互盖。压缩掉的“时间网格纵向滚动归该规格”已由本 Requirement 前段及 `frontend--field-calendar` 承担，不构成行为缺失。
- **非日历提示与堆叠边界：** 压缩后的提示说明仍要求提示不永久遮字、不成为读全内容的必要条件、仅在仍有隐藏内容时出现，并保留日历静态文字例外；压缩后的堆叠首段仍要求纵向条目超出容器高度时可上下拖动查看全部，保留月格摘要、段落与文本块例外。两处只删去解释性理由和“格子、板块、一行”“贴边渐隐”等举例，规范性要求未减。
- **其他页面 overflow 语义：** 「还能拖」提示仍要求仅在该侧仍有内容时出现、到端即撤；无溢出时不得强制滚动或提示；不同图形无需同款提示。未改的「提示按需出现」「无溢出时不强制可滑动」「主页板块条目超出」及非日历自动滚动/手动拖动正文均未改动。

**文本差异说明（不构成行为变更）。** 压缩后正文不再逐字保留“日历日期选择”“按当前粒度”两处跨规格提示；日期选择仍由未改的 `frontend--field-calendar` 规格承载，“按当前粒度”仍由本次 Requirement 的未改 Scenario「日历文字拖动不改变任务」明示。未发现静态文字、日历时间几何、刷新/翻页阈值或其他页面 overflow 语义被撤掉或弱化，未发现新增冲突。

**结论：** 本次 3 个 Requirement 正文压缩在语义上等价，严格长度告警已处理；维持原审查结论：

VERDICT: APPROVE_WITH_CHANGES

CHANGES_APPLIED: yes

本轮为独立文档复核，未重开实现/测试，未修改上述 spec、设计、Scenario 或代码；唯一写入为本 `review.md`。
