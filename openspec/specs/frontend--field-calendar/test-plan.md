# frontend--field-calendar 测试覆盖

规格：[spec.md](spec.md)

## 月视图静默更新任务

### Requirement: 月视图静默更新任务

#### Scenario: 月视图停留时更新

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::轮询和重新进入月视图都展示更新后的任务`
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::轮询和返回月视图读取期间保留已有任务`
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::月视图静默轮询保留滚动位置`
- Assertion scope: 15 秒后任务更新；请求在途时原任务保留；滚动位置不变。

#### Scenario: 进入月视图时更新

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::轮询和重新进入月视图都展示更新后的任务`
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::轮询和返回月视图读取期间保留已有任务`
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::被详情遮挡时切后台再恢复，不重启月视图轮询`
- Assertion scope: 从周视图及详情返回后无需等待轮询即可展示新任务；返回周视图后读取期间原任务保留。
<!-- Coverage note: 进入月视图后的滚动位置保持尚无独立断言。 -->

#### Scenario: 离开后立即返回

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_inflight_cancel_test.dart::取消后重新进入月视图，旧读取不继续分页`
  - [X] `pandora_actions/test/core/ui/load_coordinator_test.dart::读取重建后旧读取仍被视为取消`
- Assertion scope: 旧分页读取在重新进入及条目重建后保持取消；重新进入会启动新的读取。

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与测试 nodeid；本轮映射修正未重跑测试，执行结果见下文历史记录。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

## 本轮实现证据（2026-10-23）

- 主 spec SHA256：`5c1b64d1e5eef3f450c0d02a57bf5cc9d64a84415369b2d7eaa0fa37e50c9114`
- 版本/证据：calendar worktree commit `491e2be`（14 Dart/test 文件）；`flutter test --no-pub test/field/calendar` **251 通过 / 0 失败（当时聚焦版本；最终整合全量结果见末节）**，overlap 定向 **33 通过**，calendar API **17 通过**；报告 `.cache/fix-week-overlap-markers-report.md`。
- 历史版本曾按 72dp/12sp/全宽模型修正并通过；当前为 36dp，结果见 PR #37 审阅收尾；不再沿用旧 84/并排断言。
- 旧历史 SHA256 只适用于当时版本，不能作为本轮通过证据。

| Requirement | Scenario | 状态 | 测试位置与 nodeid | 证据/限制 |
|---|---|---|---|---|
| 同日重叠任务按真实边界分段 | 部分重叠只聚合交集 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::部分重叠只拆出冲突段，被完全覆盖的任务没有普通条 | 09–10/11–12 A 普通段，10–11 只 +2，B 无普通条。 |
| 同日重叠任务按真实边界分段 | 真实端点相接不计重叠 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::端点相接不算重叠，两个任务都保留普通条 | 09–10 与 10–11 各自普通条，无 +2。 |
| 重叠聚合计数与不吞并 | 完全重叠只显示 +2 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::完全相同的时段只保留聚合区段，不保留任一任务普通条 | 完全重叠只一个 +2，不保留普通条。 |
| 重叠聚合计数与不吞并 | 一长任务多处独立 +2 且中间仍显示 A | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::多个分离冲突各自分段，不合并成一条长冲突 | 10–11/12–13 两个独立 +2，11–12 仍 A。 |
| 重叠聚合计数与不吞并 | 起止变化时 +n 随区间准确改变 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::传递重叠按三个真实边界分段，不完全覆盖的尾段保留 | +2/+3/+2 随真实边界变化，不外包整段。 |
| 重叠分段排除端点与全天对象 | 正常相交任务仍计入该段 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::weekOverlap_normalIntersection_counts | 实际 pass。 |
| 重叠分段排除端点与全天对象 | 最小矩形与零时长不参与统计 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::零时长标记不参与重叠拆分，也不虚构时长 | 零时长不进正时长 active 集合、不增加 +n。 |
| 重叠分段排除端点与全天对象 | 全天任务不参与泳道聚合 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::完整全天任务不参与下方冲突，也不因冲突被拆成普通条 | 完整整日只进全天区，不使 +n 加一。 |
| 聚合块与相邻任务条的连续适配 | 聚合块与相邻块连续贴合 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::部分重叠：10:00 显示 +2，B 无普通条，标记占满泳道宽 | +2 与上下 A 普通条同宽、边界贴合。 |
| 聚合块与相邻任务条的连续适配 | 窄屏色标仍可辨认 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapBlock_narrowScale_showsColorTabs | 实际 pass。 |
| 短任务与零时长最小矩形不参与重叠统计 | 短任务提升高度仍不覆盖 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_minimumHitRect_noOverlapCount | 真实起止不变、视觉扩高、不生成 +n、不横向并排。 |
| 短任务与零时长最小矩形不参与重叠统计 | 一分钟端点相接不并排且语义可定位 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::weekGrid_oneMinuteEndpoints_notPlus2_semanticsLocatable | widget 实际在 markers 文件；纯布局另有布局断言。 |
| 短任务与零时长最小矩形不参与重叠统计 | 日终短任务留在画布内 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_dayEndMinimumRect_clipsToCanvas | 23:59 以 24:00 为底向上扩到最小高度。 |
| 短任务与零时长最小矩形不参与重叠统计 | 零时长任务可见且语义完整 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::weekGrid_zeroDurationMarkerStaysAtStart_semanticsClickable | 纯布局 weekGrid_zeroDurationMarkerStaysAtStart + widget 语义/点击。 |
| 重叠段浮窗锚定与尺寸 | 浮窗锚定且不遮挡所点聚合块 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 浮窗锚定 + 安全区 + 不遮所点块；关闭后可再点。 |
| 重叠段浮窗锚定与尺寸 | 窄屏与大字号边界不溢出 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapPopover_narrowScale_staysInSafeArea | 360/390 + 1.3 靠近日终/屏幕边缘的浮窗完整可读、内部滚动。 |
| 重叠段浮窗任务清单 | 打开浮窗列出此段确切任务 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 只列本段 A/B，完整标题/真实起止/标签色，不混段外。 |
| 重叠段浮窗任务清单 | 跨多个聚合段的任务保持真实起止与顺序 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle | A 在 10–11/12–13 两个浮窗都显示 09–14；B/C 真实起止；顺序去重、长标题换行。 |
| 重叠段浮窗任务清单 | 段外任务不进入浮窗 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapPopover_excludesOutsideTasks | D 附近但不相交不出现，浮窗仍 3 条。 |
| 重叠段浮窗交互与无障碍 | 点项进详情并返回保留滚动 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapPopover_detailUsesFieldPageActionsAndRealDeps<br>[calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::浮窗任务行打开详情，返回后仍是周视图 | 真实 deps/详情 + 路由返回两项。 |
| 重叠段浮窗交互与无障碍 | 浮窗详情复用依赖快照并显示真实内容 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapPopover_detailUsesFieldPageActionsAndRealDeps | 实际 pass。 |
| 重叠段浮窗交互与无障碍 | 关闭浮窗回到原泳道 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::点击浮窗外关闭并回到周视图，不误进日视图 | 遮罩/返回/关闭后日期、层级、滚动不变。 |
| 重叠段浮窗交互与无障碍 | 读屏与键盘可操作 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::overlapPopover_a11y_focusSemantics48dp | +n 语义含时间段/任务数，浮窗焦点、项与关闭 48dp、关闭后焦点回 +n。 |
| 周/月日期标记不以黑色轮廓表示选中 | 今天保留黄色提示 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图 | 今天 butter + 读屏“今天”；选中无 ink 边框。 |
| 周/月日期标记不以黑色轮廓表示选中 | 选中日期没有黑色圈或框 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::月视图去掉所选日黑色圆圈，今天仍为黄色，点击日期仍进周 | 月格选中日无 ink 圆圈，selected 语义保留。 |
| 周/月日期标记不以黑色轮廓表示选中 | 今天与选中同日不叠加轮廓 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::calendarDateMarker_todaySelected_noDoubleOutline | 今天=选中只有 butter + selected，无黑框/双圈。 |
| 周/月日期标记不以黑色轮廓表示选中 | 日期点击与日视图不变 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图 | 点周日期仍进日视图；月/省略号路径由既有测试保留。 |
| 周/月日期标记不以黑色轮廓表示选中 | 窄屏与大字号不因去轮廓而溢出 | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::calendarDateMarker_narrowScale_noOverflow | 360/390 + 1.3 日号/星期分行、无裁切/重叠/横向溢出。 |
| 周视图跨天任务按日切分 | 同日多段普通块 | 已覆盖 | [calendar_week_overlap_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart)::weekGrid_sameDayMultiplePieces_withPlus2 | A 多个普通段与两个 +2 交替；491e2be pass。 |

- 交叉证据：`同日多段普通块` 实际在 `calendar_week_overlap_layout_test.dart::weekGrid_sameDayMultiplePieces_withPlus2`；`一分钟端点` widget 实际在 `calendar_week_overlap_markers_test.dart`；浮窗详情复用 `FieldPageActions.openTaskDetail` + 真实 deps 由 `overlapPopover_detailUsesFieldPageActionsAndRealDeps` 覆盖。
- 组合覆盖补充：普通块详情另由 `field_calendar_page_test.dart::点任务项进入完整详情（周视图与日视图一致）`；全天不参与另由 `calendar_week_overlap_markers_test.dart::全天任务不参与 +n 计数：A/B 冲突仍为 +2`；短任务/最小矩形另由 `calendar_week_time_layout_test.dart::weekGrid_minimumHitRect_noOverlapCount`。
- 限制：calendar agent 尚有一轮微小样式返修（删重复副标题、细边/轻阴影），不改语义；全项目 Flutter/全 analyze 待父整合后执行；截图基线未入库。



## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:30 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`AD488B7E70403A1FD2ED415787DB91041C37FC7413BFC2128076CD682266ED0B`。
- 命令与环境：`flutter test --no-pub test/field/navigation test/field/personal_top_tasks test/field/journal test/field/home test/field/calendar test/api_field/profile_api_test.dart`；Windows 10，Flutter 3.47.5。
- 结果：744 通过、0 失败、0 跳过；本能力文件包含在该批次内。
- 限制：不是 calendar 单独全套；未运行视觉基线重截或真实后端端到端。

### 2026-10-23 合并后定向验证（PR #35 × dev）

- 时间：2026-10-23 02:22 +08:00（本地定向，非全量）。
- 版本：合并 `origin/dev@c849f803` 后的工作树；提交后见本分支 merge commit。
- 主 spec SHA256：`3F744FC90ED0601F884A932F578745529C1CE5E1A0626069B331446D10FA0037`（历史版本，仅适用于当时验证）。
- 运行：合并后执行 `flutter test --no-pub test/field/calendar test/api_field/calendar_api_test.dart test/field/journal test/field/navigation/field_journal_face_header_test.dart test/field/annotations test/api_field/journal_api_test.dart test/api_field/annotation_api_test.dart`；结果 454 通过、0 失败、0 跳过。日志：`.cache/integrate-pr32-pr35-20261023/view-frontend-targeted.log`。
- 覆盖：本次运行覆盖本文件既有月视图边界与 `calendar_api_test` 每次任务列表请求的 `status=IN_PROGRESS,CLOSED` + `associatedOnly=true` 断言；dev #31 的授权任务总表入口断言保留在本台账下方既有记录，本批未重跑。
- 限制：真实后端 + 页面端到端、审批通过后刷新出现、月/周空态仍未覆盖；后端 MySQL 未在本轮本地运行。

### 2026-10-23 第五轮：PR #35 视图过滤与月视图边界复核

- 时间：2026-10-23 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`8BA1084939F73240BE8F522D09561601E4225DE31127D27B38D6FB6EDD26E042`（历史版本，仅适用于当时验证）。
- 运行：`flutter test --no-pub test/field/calendar/calendar_layout_test.dart test/field/calendar/field_calendar_page_test.dart test/api_field/calendar_api_test.dart ...`（与日志定向同一命令）→ 7 个文件 114 通过、0 失败、0 跳过；后端 SQLite `TaskSearchSqliteTest` → 3 通过；`openspec validate --all --strict` → 49/49。
- 覆盖：新增月视图跨月、跨年、2028 闰年、2021 恰好四周、同日四条覆盖与相邻月份日期格点击；`expectViewFilters` 在每次任务列表请求上断言 `status=IN_PROGRESS,CLOSED` 与 `associatedOnly=true`。
- 限制：`视图呈现的内容为任务` 的页面级组合断言、审批通过后刷新出现、月/周空态未见独立用例；MySQL 未在本轮本地运行。

### 2026-10-22 第四轮：月视图跨月、跨年与特殊月份（任务 7）

- 变更：只补测试，不改渲染；新增 4 条月视图边界用例与 1 条页面级「相邻月份日期格」用例，另补 1 条同日四条覆盖的省略号用例。
- 运行：`flutter test --no-pub test/field/calendar -r expanded` → 226 通过、0 失败、0 跳过；`flutter analyze --no-pub` → No issues found。
- 覆盖：2026-10-26→11-08 跨月续接（10 月 week 4 与 11 月 week 0/1）、2026-12-28→2027-01-06 跨年续接、2028-02 闰年 29 日与 3 月 2 日、2021-02 恰好四周网格，以及同日四条覆盖时 `MonthCellSummary.maxRows` 与省略号提示。
- 边界：仍以纯布局函数与既有页面夹具断言，不含 golden；未覆盖 6 周网格（2026-08 类月份）与其他时区的业务日切分。

### 2026-10-23 授权任务总表入口与周页眉动作行

- 时间：2026-10-23 +08:00。
- 版本：`e43a8da` 加本轮工作区修复与测试；本台账与修复同批提交。
- 主 spec SHA256：`779214c3fe10b65bd70e868c40c00cc96a5f8b4b527fcaeb951b6b4792b47b30`（历史版本，仅适用于当时验证）。
- 命令与环境：Windows 10，Flutter 3.47.5，在 `pandora_actions` 下执行 `flutter test test/field/task_overview test/api_field/task_overview_api_test.dart test/field/home test/field/journal/journal_recent_edit_test.dart test/field/journal/journal_read_page_test.dart test/api_field/journal_api_test.dart test/field/followup/field_header_followup_v2_visual_test.dart test/field/navigation/field_page_slots_api_injection_test.dart --no-pub --reporter expanded`。
- 结果：定向套件 164 项通过、0 失败、0 跳过；覆盖 360/390/420 宽、1.3 字号、亮暗主题下周页眉完整周范围不截断、总表入口存在，以及月视图真实路由进入/返回保留日历 State。
- 限制或尚未运行项：日视图入口与周/日点击进入总表未端到端覆盖；未运行全量 Flutter 套件。

### 2026-10-22 第三轮：泳道、固定全天区与两行 +N

- 目标测试（未跑全量 Flutter）：`flutter test --no-pub test/field/calendar test/api_field/calendar_api_test.dart --reporter expanded` → 230 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 父代理缓存红灯用例已移入正式纯布局测试：`calendar_week_time_layout_test.dart::weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd`，A/B/C 周一周二周三案例的隐藏计数为 `[1,0,0]`；周二空位恢复 C，不出现空行 +N。
- 页面级恢复与点击：`calendar_week_grid_test.dart::weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable`、`weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll`，覆盖隐藏→恢复横条点击、+N 固定、跨天隐藏日断条。
- 全天区固定两行：`weekGrid_allDayBand_twoRowsShowPerDayHiddenCount` 验证同日三条只画两条并由当天 `+1` 承接；无整日片段时 `weekGrid_withoutFullDay_hasNoAllDayBand` 验证不占高。
- 真实 Flutter 截图（生产 `FieldCalendarPage` + 测试 fake 数据；非模拟产品连接）位于 `.cache/week-reference-followup/`，覆盖 360×800 / 390×844、文字缩放 1.0/1.3、light/dark 与 06:00–13:00 分布；`week-reference-390x844-light-1.0-all-day-recovery.png` 单独记录 A/B/C 两行恢复案例。截图含固定两行全天区、+1 隐藏计数、无边框无圆角矩形任务块。修前对照保存在 `.cache/week-reference-followup/before/`。
- 静态分析（目标目录）、OpenSpec 校验与差异检查结果以本轮交付说明和 `.cache/week-reference-followup/evidence.md` 为准；未运行全量 Flutter，由父代理统一跑。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整历史及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。

### 此前验证（历史记录）

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`a68443cb0307e851e26a8e1e3e9c7ba0fb1eeeead8a00b025000fada131d7a4a`（历史版本，仅适用于当时验证）。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。

## 父代理最终回归（2026-10-22）

本轮最终工作树统一执行 `flutter test --no-pub -r expanded`：2350 通过、0 失败、0 跳过；`flutter analyze --no-pub`：No issues found。此结果包含上述场景及既有保护；前文的局部运行范围保留作为实施记录。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。

## PR #37 审阅收尾（2026-10-23）

| 场景 | 具名测试 | 断言 |
|---|---|---|
| 相邻半小时短任务 | calendar_week_overlap_layout_test.dart::adjacentHalfHourBlocks_doNotOverlapVisualOrHitRegions | 真实时间不变；绘制及命中边界不相交，无虚假 +n |
| 相邻半小时任务渲染与点击 | calendar_week_grid_test.dart::weekGrid_adjacentHalfHours_areVisibleAndIndependentlyClickable | 390×844 下矩形不覆盖，分别点击打开对应 id |
| 滚动范围足够时精确 07:00 | calendar_week_grid_test.dart::weekGrid_initialScroll_defaultsTo0700_whenRangeIsSufficient | 先断言范围足够，再断言偏移精确等于 7×小时高度 |
| 滚动范围不足时夹取 | calendar_week_grid_test.dart::weekGrid_initialScroll_clampsWhenRangeIsInsufficient | 先断言范围不足，再断言最大合法偏移 |

- 当前主 spec SHA256：`16b22cb811eac73b9f08ce335fb710f76c3022296f014297a387583632f40af4`。
- 本轮执行结果见 `openspec/verification/2026-10-23-pr37-review-followup.md`；先前运行记录仅代表对应历史版本。

## 2026-10-23 本人创建且关联的任务

- `associatedOnly=true` 只要求本人有效关联，不再排除本人创建；状态、权限范围、关键词与日期交集保持原筛选。
- `TaskServiceTest::associatedOnlyKeepsMyApprovedAssociations` 与 `TaskSearchSqliteTest::associatedOnlyFiltersCreatorStatusAndDisabledRelations` 验证本人创建且关联的任务被包含，取页与总数一致；仅创建未关联、失效关联与未通过状态仍被排除。
- `calendar_api_test.dart` 新增本人创建且关联任务的客户端保留断言，继续检查请求中的状态与关联过滤参数。

## 主月视图连续滚动

- `calendar_continuous_scroll_acceptance_test.dart`：小屏、大字号双向跨月，短拖停留、跨一年返回、两端扩展、部分可见周预取及迟到响应隔离。
- `calendar_continuous_month_test.dart`：跨月、跨年和闰日任务条连续展示、相邻月份预取及滚动和刷新交互。
- `calendar_period_animation_test.dart`、`calendar_period_release_continuity_test.dart`：月视图跟手连续滚动；周、日视图保留横向翻页和减少动画行为。
- `calendar_period_animation_visual_test.dart`：记录滚动起点、中间位置与松手后的截图，供人工检查。

## Current Mapping

### Requirement: 视图页眉提供人员查找入口

#### Scenario: 从视图查找人员后返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::人员视图拒绝访问不显示目标数据且返回仍保留查找层级
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 月、周、日页眉均打开共享 `PeopleLookupPage` 并注入同一只读 repository/当前会话；点击人员行进入对应 `FieldPersonCalendarPage`，personId、会话与依赖正确；从目标页返回保留部门层级与搜索词，退出查找保留原日期和视图；logout 关闭查找页、清空旧行并 invalidate repository。拒绝概览时显示“没有访问权限”，资料卡、目标日历与日志标记均不出现，返回仍保留人员查找层级。“唯一入口”由日志页用例的否定断言保证：日志页眉没有人员查找按钮。
- Coverage note: 未直接断言查找列表滚动位置，也未单独覆盖 A→B 换账号；测试没有可触发“人员维护/选择提交”的写入口，因此该否定行为只有路径层面保障。拒绝路径在当前 main spec 中无独立 scenario，归入本 requirement 的服务端权限约束。
