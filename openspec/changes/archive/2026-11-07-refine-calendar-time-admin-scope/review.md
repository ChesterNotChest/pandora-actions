## 最终实现复核（2026-10-22）

本节覆盖此前审查后的紧凑日期时间弹窗与周泳道调整。由两个 DSH 实施上下文分别编写 picker、calendar，再由未参与实现的 DSH 上下文独立只读审查；父代理复读算法、回归用例与真实截图并验收。未把作者自评作为独立审查。

**结论：PASS，无阻塞。** 只读报告位于工作树缓存 `.cache/picker-independent-review.md` 与 `.cache/week-independent-review.md`。后者重点核对逐日全天分区、固定两行与 `+N`、容量释放恢复、隐藏日期断条、时刻几何、重叠并排、UTC 日期归属与翻周手势。

已处理的建议与缺陷：

- picker 恢复同弹窗年份直选，保持范围约束与取消原子性；双轮边缘改为真实渐变，删除重复提交禁用测试，修正原时刻台账为 09:15/18:45。
- 父代理实际红灯证明的全天容量缺陷已修复并写入正式布局/页面测试：A 周一、B 周一周二、C 周一至周三，隐藏数为 `[1,0,0,0,0,0,0]`；C 周二恢复并可点击，不跨越周一隐藏日画连接。
- 同步 design 的小时标尺为 `00–23`、全天横条为单行静态省略，修正模型注释为仅包含最多两行的可见片段。
- 更新全部变化场景映射；父代理最终全套 Flutter 2350 通过、0 失败、0 跳过，全项目分析无问题。目标测试与运行边界见 `verify.md`。

实际极窄重叠列仍受七列与真实时长限制，完整名称由语义和详情提供；未通过缩小字号或虚构时段掩盖。外部真实模型人工验收未在本轮启用，仍按原 verify 门禁保留未归档。

## Review Metadata（首轮规格审查记录）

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

## 归档准备独立复核（2026-11-07）

- **范围**：`archive-review.md`、当前主规格、7 个 delta、`test-plan.md`、`tasks.md`、`verify.md`。只读核对；唯一写入为本 `review.md`；未运行 Flutter/Dart 测试，未归档、未提交、未推送。
- **本会话实际执行**：`git fetch --all --prune` 成功；`06b625e` 是当前 HEAD；`openspec validate refine-calendar-time-admin-scope --strict --json` 通过（0 failed），同时返回 3 条“Archive would refuse this delta”的 INFO。

### 替代关系核实：旧 delta 已被取代，主规格无须回落

结论成立。当前主规格是后续 change 已写入的更新合同；本 delta 不能再次 sync。

| Delta 旧内容 | 当前主规格事实 | 核实 |
|---|---|---|
| 周视图 84dp、全天区固定两行、同日重叠横向并排、同一任务一天一条连续块 | 36dp；全天区“一行横条 + 一行 `+N`”；最多三列，4 条以上第三列聚合；同任务相邻直显区间可合并；`frontend--field-calendar/spec.md:366-370`、`:962-1052` | 淘汰；sync 会回退 |
| 一般编辑/重提仅日期，不新增时分入口 | 一般编辑与驳回重提复用整合选择器，可改日期、小时与分钟；全天任务只改日期并保留时间戳；`frontend--field-task-detail/spec.md:215-278` | 淘汰；sync 会丢失完整时分编辑 |
| 日历静态文本、下拉刷新、周重叠并排、月格省略提示 | 静态文本与刷新边界仍有效；周视图三列聚合；月格提示为 `+n` 而非省略号；`frontend--field-calendar/spec.md:149-157` | 部分淘汰；禁止整块覆盖 |
| 管理端导航移除任务管理、开放登录、统一认证失败 | 主规格 `frontend--admin-shell`、`backend--role-permission`、`backend--user` 已包含同名要求与场景 | 已同步；不重写 |
| `frontend--admin-task` 全部任务管理要求 REMOVED | 主规格目录已不存在；`.openspec.yaml` 的 `retire_capabilities: true` 已生效 | 已退役；不重建 |
| 整合日期时间弹窗、年份浏览、默认跨日等新增要求 | 主规格 `frontend--field-task-detail` `:157-215` 已有更新版本 | 已同步/已升级；不重写 |

`openspec validate` 的 INFO 直接表明：`backend--role-permission` ADDED “管理端登录不按职位拦截”、`frontend--field-task-detail` ADDED “新建任务表单以整合日期时间弹窗选择起止”均与主规格同名冲突，`frontend--field-calendar` MODIFIED “横向滑动翻阅相邻日期范围”在主规格中已不存在。主规格无须回落，也没有需要靠本次 sync 才能保留的有效 delta。

### 阻断项：`verify.md` 的 FAIL 未解决

- `verify.md:82` 明确为 `DECISION: FAIL`，原因写在 `:16`：全仓库零跳过门禁未满足（外部真实模型测试未启用）。
- 同文件 `:72`、`:84` 明确“change 不归档”“本 change 保留为未归档”；`:78` 只是说未来若归档要先核对主规格，并未豁免 FAIL。
- `archive-review.md:28` 承认 FAIL 并称“归档不改变该严格门禁结论”，随后 `:35-40` 仍计划 `openspec archive ... --skip-specs --yes`。在现有材料中未见用户对该失败门禁的明确豁免，也未见补跑真实模型验收的记录。以归档表示收口会与该 FAIL 直接冲突，属于阻塞，不是普通 warning。
- 若用户明确豁免该外部模型门禁并记录理由，可据此重新审查；否则应先补跑/验收或保持未归档。

### test-plan：历史定位真实存在，但不是当前映射

- 当前 delta 有 133 个 Scenario，表内只有 131 行。未按当前名称映射的包括：`重叠任务并排且仍可分辨`、`优先显示跨天较长任务`、`` `+n` 进入所在周 ``、`跨天条不重复计数`。其中后两项在当前主规格中仍是有效行为，表内没有对应行。
- 按精确字符串核对，当前测试树找不到 20 个具名定位，例如 `weekGrid_overlapsSideBySide`、`weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate`、`periodSwipe_taskTextReachesThreshold_flips`。代表性旧名在 `491e2be0`、`eb930f27` 等历史提交中存在，说明是历史测试而非凭空编造；但表内仍以“本轮 Flutter 全套通过”呈现。
- `test-plan.md:143` 声称“131 个 Scenario 已逐行核对”“Flutter 全套 2350 通过”，只适用于旧版本；顶部 `:1` 已说勿当当前证据，但行内“本轮”与 131/131 仍会造成当前覆盖的误读。归档前应将这些行标为历史，或补齐 2 个有效未映射场景的定位。

### tasks：勾选数与历史证据未虚构，但不能当当前记录

- `openspec list` 为 28/28；`verify.md` 的 2350 Flutter、777 后端通过 + 1 跳过是当时结果，archive-review 已注明未重跑。
- 组 1.2/1.5 的“一般编辑/重提仅日期”、组 2.7/2.8 的并排/全宽、组 4.3 的 84dp 均已被当前主规格取代；顶部 `tasks.md:1` 已列明。未发现伪造的完成勾选或凭空测试名，但这些勾选不能证明当前行为。

### archive-review 的执行状态是错误陈述

`archive-review.md:4,35-36` 声称“本工作区无 `.git`”“shell 被 Windows 文件权限阻塞”“无法执行 git fetch/openspec validate”。本会话实际有 `.git`、fetch 成功、`06b625e` 为 HEAD、strict validate 通过。该段应改为真实基线/校验结果；它不影响上述替代关系判断，但影响归档材料的可信度。

### Verdict

VERDICT: REJECT

旧 delta 确已被当前主规格取代，主规格无须回落，`--skip-specs` 是必要的；但 `verify.md` 的 `DECISION: FAIL` 未解决、无用户豁免，且 test-plan 仍有 2 个有效场景未映射、20 个当前定位缺失。解决 FAIL 门禁并修正 test-plan 的当前性声明后，方可重新审查归档。

## 作者修正后复核（2026-11-07）

- `archive-review.md` 已改为真实基线 `06b625e`、真实 `git fetch`/HEAD/严格校验结果，不再声称无 `.git` 或 shell 阻塞；其“FAIL 未豁免则阻塞”的表述与当前 `verify.md` 一致。
- `test-plan.md` 已把原 131 行标为历史，并补 4 条当前定位；我核对了新增定位，确实存在且断言对应：
  - `calendar_week_overlap_markers_test.dart:211`、`:313`、`:356`（三列直显/整行标签底色/浮窗整行底色）；
  - `calendar_layout_test.dart:294`、`:443`（长跨度优先与跨天计数）；
  - `field_calendar_page_test.dart:376`（`+n` 进入所在周）。
  `openspec validate refine-calendar-time-admin-scope --strict` 通过（0 failed），仍有 3 条 `Archive would refuse this delta` INFO；`--skip-specs` 仍是唯一保留当前主规格的路径。
- `tasks.md` 仍为 28/28，并保留当时 84dp/仅日期/并排等历史说明；`verify.md` 的 2350 Flutter、777 后端通过 + 1 跳过是历史记录，本轮未重跑，不能写成当前通过。

### 历史 FAIL 与当前实现证据的区分

- `verify.md:82` 的 `DECISION: FAIL` 是 2026-10-22 的历史验收结论，原因是外部真实模型测试未启用，导致“全仓库零跳过”门禁未满足；它不是当前主规格或当前代码失败的证据，也不能反过来说当前实现已通过。
- 当前证据仅是：主规格已包含该 change 的有效要求，delta 中冲突部分已被后续 change 取代，新增定位在当前测试代码中存在；本轮没有执行这些测试，因此没有当前通过声明。
- 该 change 的 delta 已证明过期，满足用户“已完成或证明过期”中的过期路径；归档依据是主规格已被后续 change 更新，而不是本 change 的验证通过。按该路径归档时，记录必须写明“历史 FAIL 保留、不是当前通过”，不能把过期当作 FAIL 已清除。
- `verify.md:3,78,84` 与 `archive-review.md:7,36` 仍把未豁免的 FAIL 当作“完成路径”的阻塞；对“过期记录归档”路径，应将其改写为“历史 FAIL 保留，归档不主张验证通过”，并保留 `--skip-specs`。若项目坚持把 FAIL 清零作为任何归档的绝对门禁，则即使 delta 过期也不能归档；本结论不适用于该更严格口径。

### 最终 Verdict

VERDICT: APPROVE_WITH_CHANGES（按“证明过期”路径归档；历史 FAIL 保留）

此前的 test-plan 覆盖、当前定位和 archive-review 环境陈述问题已修正，主规格无须回落也已证实。归档可按过期记录执行，条件是：① 使用 `--skip-specs`；② 归档记录保留 `DECISION: FAIL` 的历史事实，明确它不是当前实现失败、也不是当前测试通过；③ 不把“证明过期”写成“验证完成”。若用户或项目要求 FAIL 清零作为绝对门禁，则保持未归档。

## 唯一 FAIL 针对性核实（2026-11-07）

### 1. FAIL 的唯一来源与 `refine` 无功能关系

- `verify.md:16` 明确：全仓库唯一未执行的测试是 `ReportRevisionRealModelTest.correctsAttributionThroughRealModel`；它不是本 change 的场景测试。
- `verify.md:28`：Maven 全套 `Tests run 778, Failures 0, Errors 0, Skipped 1`；即 777 通过 + 1 跳过，没有失败或错误。
- `ReportRevisionRealModelTest.java:21` 使用 `@EnabledIfEnvironmentVariable(named="AI_REAL_MODEL_TEST", matches="true")` 门控；`:24` 才开始该测试。它是报告修订的真实模型人工验收，`:5` 使用 `AIReport`、`:39` 使用 `InsightService`，属于报告/AI 域，不是日历、任务详情、管理端登录或权限域。
- 本 change 的 7 个 delta capability 是 `backend--role-permission`、`backend--user`、`frontend--admin-shell`、`frontend--admin-task`、`frontend--design-language`、`frontend--field-calendar`、`frontend--field-task-detail`；没有 `backend--ai-report`，也没有任何场景引用该测试。因此该 FAIL 不能证明本 change 的当前实现失败，也不能反过来证明它通过。
- `verify.md:84` 也明确写的是“该限制不表示本轮功能测试失败”。

### 2. 当前 delta 已被替代，主规格已包含仍有效的行为

- `frontend--field-calendar`：当前主规格 `:368-370` 为 36dp、全天区一行横条 + 一行 `+N`；`:498`、`:540` 为按连通组列宽和 4 条以上第三列 `+n`；delta 的 84dp、两行横条、并排等已被后续 change 取代。
- `frontend--field-task-detail`：当前主规格 `:221` 允许一般编辑/重提修改完整时分，`:248-276` 规定全天任务只改日期并保留时间戳；delta 的“一般编辑仅日期”已过时。
- `frontend--admin-shell:76`、`backend--role-permission:266`、`backend--user:790` 已包含管理端开放登录与统一认证失败；`frontend--admin-task` 主规格目录已不存在，`retire_capabilities: true` 已生效。
- `openspec validate refine-calendar-time-admin-scope --strict` 通过（0 failed），但返回 3 条 `Archive would refuse this delta` INFO；这正说明不能再次 sync，只能用 `--skip-specs` 归档，主规格无须回落。
- `tasks.md` 28/28 已完成；delta 的过期部分有后续主规格事实替代，符合“任务已完成或能证明过期”的归档条件。

### 3. 归档判断：保留 FAIL 的历史/过期记录

- 该 FAIL 是历史运行中“全仓库零跳过”门禁的结果，不是本 change 的当前实现证据；本轮没有重跑真实模型测试，也没有把 `DECISION: FAIL` 改成 PASS。
- 用户本次要求是“剩余存量快速归档、任务已完成或能证明过期即可”，这是归档范围/记录准则，**不是对 `AI_REAL_MODEL_TEST` 的豁免，也不是测试通过声明**。本 review 没有编造豁免，也没有把跳过写成通过。
- 因此可以归档，但只能作为**保留 FAIL 的历史/过期记录**：使用 `--skip-specs`，保留 `verify.md` 的 FAIL、2350/777+1 跳过和 28/28 历史勾选；归档叙述必须写明“历史 FAIL 保留、不是当前验证通过”。
- `archive-review.md:7,36` 的“不得归档”针对“完成验证”的路径；本结论只覆盖用户指定的历史/过期记录路径，不把它解释成 FAIL 已清除。若项目把零跳过作为任何归档的绝对门禁，则仍不能归档。

### 最终 Verdict（取代上一节）

VERDICT: APPROVE（历史/过期记录归档；保留 FAIL，不声称测试通过）

唯一 FAIL 是无关的报告真实模型测试被环境门禁跳过，不是本 change 的失败；本 change 的 delta 已被当前主规格取代/同步，任务 28/28 完成。归档依据是“证明过期 + 历史记录”，不是测试通过或用户豁免。执行时使用 `--skip-specs`，保留 `DECISION: FAIL`，不得写成 PASS 或“当前测试已通过”。
