# Coverage — frontend--field-calendar

## 2026-10-18：确认布局与年月页眉纠正

当前主规格、第 23 组任务和最新 [verification.md](../verification.md) 为准。下方旧 owner 快照中的分层/遮盖描述已被用户取消，不再作为实现要求。

- 月视图：每日前三个可见任务仍按既有查询排序确定；同一周连续可见日期合并成条，跨周分段，不跨过真实隐藏日期。保持三个物理行位和对应日期的省略号。
- 月视图的年月选择与前后月箭头进入正常 `PageHeader`，正文从星期表头开始，不保留空页眉加第二层年月工具栏。可用空间充足时整月均分行高，不足时按可读最小值整体滚动。
- 周视图：日期不重叠者可合行，重叠者向下分行，条互不遮挡；月周条内只显示任务名，日视图保留真实状态与日期、发起/接收信息。
- 真实任务列表读取契约未返回的人员姓名按缺失显示，不为改善截图编造姓名。布局、导航、加载失败与滚动测试见对应 calendar 测试，实际图由主代理目视复核。

## 旧 owner 覆盖快照（历史）

> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

Owner: `frontend--field-calendar` DSH（官方 provider=deepseek-official, model=deepseek-flash）。
规格：`openspec/specs/frontend--field-calendar/spec.md`（10 Requirement / **37 Scenario**）。
相关合同：`standard--frontend-visual-style`、`frontend--design-language`、
`frontend--field-navigation`、`frontend--field-task-detail`、`backend--task`。

## 0. 交付文件（只改这些）

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/field/pages/field_calendar_page.dart` | `FieldCalendarPage`（`const FieldCalendarPage({Key? key, FieldCalendarRepository? repository, CalendarClock? clock})`，clock 仅测试用，默认真实业务时钟）；月/周/日三级子视图装配、逐级返回（`PopScope`）、可见性、任务详情导航 |
| `pandora_actions/lib/field/features/calendar/calendar_models.dart` | 视图数据 `CalendarTask`/`CalendarTaskPage`/`CalendarQuery`/`CalendarRangeData`（非 API DTO，不序列化） |
| `.../calendar_repository.dart` | 应用层端口 `FieldCalendarRepository`、默认 `UnavailableCalendarRepository`（任何读取真实失败）、`CalendarUnavailable`/`CalendarFailure`/`CalendarFailureKind` |
| `.../calendar_clock.dart` | 东八区业务时钟（「今天/当前月」判据） |
| `.../calendar_date_math.dart` | 整月七列网格、周一起始的周、月份加减（纯函数） |
| `.../calendar_layout.dart` | 排序（`backend--task` 四项比较键）、月格摘要（≤3 行 + 省略号判据）、周视图合行与重叠任务向下分行（纯函数；本轮验证见最新验收记录） |
| `.../calendar_controller.dart` | `CalendarController`：层级导航、加载协调（`LoadCoordinator`）、月/周范围读取、日分页、可见性作废、刷新保留上下文 |
| `.../calendar_metrics.dart` | 日历版面几何（按文字缩放计算）+ 稳定测试 Key + 任务行/条着色入口（复用 `AppColors.taskTint`） |
| `.../calendar_status_strip.dart` | 固定高度的数据状态条（加载 / 失败 + 重试 / 未全部载入），不改变网格形状 |
| `.../calendar_month_view.dart` | 月视图（年月标题 + 箭头 + 按需「回到本月」、星期表头、整月网格、月格任务行、省略号提示） |
| `.../calendar_month_picker.dart` | 年月选择面板（年 + 月 + **确认/取消**） |
| `.../calendar_week_view.dart` | 周视图（七个自然日日期轴、跨天任务条合行与向下分行、条内名称） |
| `.../calendar_day_view.dart` | 日视图（按日筛选、视口驱动分页、空态/失败态、点任务进详情） |
| `pandora_actions/test/field/calendar/calendar_test_support.dart` | 测试替身与夹具（**仅测试**：`FakeCalendarRepository`、记录型 `FieldPageActions`、挂载助手），固定业务时钟 2026-09-15 |
| `pandora_actions/test/field/calendar/calendar_date_math_test.dart` | 10 个日期计算测试 |
| `pandora_actions/test/field/calendar/calendar_layout_test.dart` | 16 个排序/月格/周条布局测试 |
| `pandora_actions/test/field/calendar/calendar_controller_test.dart` | 26 个控制器行为测试（层级、加载协调、失败、可见性、分页、业务时钟、面向用户的失败文案） |
| `pandora_actions/test/field/calendar/field_calendar_page_test.dart` | 30 个控件/交互测试（真实点击、对话框、下拉刷新、网格位置对比）；本规格合计 **82** 个测试 |
| `.cache/frontend-implementation/contracts/frontend--field-calendar.md` | 先于实现发布的公共签名、依赖与已定决策 |
| 本文件 | 覆盖记录 |

未改：`lib/core/**`、`lib/field/navigation/**`、`lib/admin/**`、`lib/field/pages/` 下他人页面、
`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`、Git。

## 1. 证据等级（诚实标注）

* **代码**：实现存在并按规格组织（不等于是行为通过）。
* **测试（本 owner 已实际执行，通过）**：运行 `python .cache/frontend-implementation/self_check.py
  frontend--field-calendar`（工作目录 `E:\AI\pandora-actions`），`analyze` 与 `test` 两个检查退出码均为 `0`，
  `test` 输出 `00:11 +82: All tests passed!`（82 个用例全部通过）。命令、退出码、日志路径与哈希见 §1.3。
* **联调（未完成）**：业务 OpenAPI 无 paths/schemas，没有真实适配器；默认端口如实失败（见第 4 节）。

### 1.1 静态验收修正（父快照 full-analyze-03，已逐条处理）

| 快照条目 | 处理 | 位置 |
|---|---|---|
| `prefer_initializing_formals` ×3（`_dayPageSize` / `_rangePageSize` / `_maxRangePages`） | 改为**初始化形参 + public final 配置字段**（`this.dayPageSize` / `this.rangePageSize` / `this.maxRangePages`），默认值 20 / 200 / 10 与用法完全不变；未用 `// ignore`、未改需求、未改分页与日期行为 | `calendar_controller.dart` |
| `unnecessary_brace_in_string_interps`（`${statusLabel}`） | 改为 `$statusLabel`（仅 `toString()` 展示文本，不影响逻辑） | `calendar_models.dart` |

同轮按父要求把**产品提示与诊断信息分开**：面向用户的文案一律走
`CalendarFailure.userMessage`（普通说法：「任务暂时读不到，请稍后重试」等），
不出现接口/契约/适配器/OpenAPI/端点等实现细节；技术原因保留在
`CalendarFailure.message` / `CalendarUnavailable.message`（诊断与测试用，界面不呈现）。
新增 2 个测试固定这条规则（含「用户文案不得出现这些词」的逐类断言）。
月/周/日布局、日期计算、加载与分页行为**未改动**。

### 1.2 测试失败修正（父 log `calendar-test-02.log`：68 通过 / 5 失败）

5 例按真实控件与状态逻辑定位，**2 处是产品缺陷（已修代码）、1 处是测试夹具写错（已修测试）**；
未删任何原 Scenario、未改 `lib/core/**`、未降低断言强度。

| 失败场景 | 根因（日志证据） | 处理 |
|---|---|---|
| 年月面板「选择并确认」/「取消」/「点外部关闭」×3 | **真实布局缺陷**：`_MonthOption` 固定 `width: 64`，内部 Row 又放不下「勾选图标 14 + 间距 4 + 月份文字」（测试等宽字体下自然宽 74 → `RenderFlex overflowed by 14 pixels`，约束 `w<=60,h<=36`、`mainAxisSize: min` 完全对应）。字号/字体一变即裁切 | `calendar_month_picker.dart`：月份项改为**高度固定 40、宽度不固定**（`minWidth 60` + `Flexible` 文案 + `Row(mainAxisSize: min, mainAxisAlignment: center)`），由 `Wrap` 负责换行，结构上不可能溢出；选中标记改由 `2` 像素主文字色轮廓 + 加粗文字 + 无障碍 `selected` 共同表达（不靠颜色单独表意）。面板控件与布局本就不由规格固定。断言的三个 Scenario（确认生效 / 取消不切换 / 未确认关闭不切换）逐条保留 |
| 跨月周：日返回同一周、周返回最初进入的月份 | **测试夹具写错**：该日在夹具里没有任务，而空日按规格呈现**空状态**（不是任务列表），测试却断言 `calendar-day-list`。产品逻辑（空日空态）正确 | `field_calendar_page_test.dart`：夹具改为该跨月日**有任务**，断言调整为「日视图列表 + 该任务项」，其余逐级返回断言不变（日→周→月，月仍是 2026.09） |
| 下拉刷新重新读取当前上下文 | **真实交互缺陷**：触点落在状态条空态区域时，`hit test` 结果里**没有本页任何子树**（`_RefreshGestureHost` 用 `HitTestBehavior.deferToChild`，空白区没有可命中子控件 → 手势宿主收不到指针）。即页面空白处（空状态条、条区下方留白）是下拉刷新的死区，违反 design-language「空结果/短内容同样可触发、触点位于卡片内也有效」 | `field_calendar_page.dart`：正文外包一层**同色** `ColoredBox(AppTheme.colors(context).paper)`，使整个正文面成为可命中区域（视觉与布局零变化，子控件仍优先命中，内层滚动仲裁不受影响）；测试改用 `dragFrom(状态条中心)` 直接覆盖该空白区 |
| （顺手加固，非本次失败） | 月标题行在极窄屏/大字号下同样可能溢出 | `calendar_month_view.dart`：月份标题文字改 `Flexible`（仍是 `YYYY.MM` 同一格式，正常宽度下外观不变） |

日期计算、整月网格几何、周日期轴、日列表分页与加载协调逻辑**未改动**；修后测试数不变（82）。

### 1.3 本 owner 实际执行结果（self_check，2026-10-16）

执行（工作目录 `E:\AI\pandora-actions`，同一运行内观察完成，未重开）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--field-calendar
```

| 检查 | 实际命令（helper 内执行，`cwd=pandora_actions`） | 退出码 | 关键输出 | 日志 |
|---|---|---|---|---|
| analyze | `flutter analyze --no-pub lib/field/features/calendar lib/field/pages/field_calendar_page.dart test/field/calendar` | **0** | `Analyzing 3 items...` / `No issues found! (ran in 2.7s)` | `.cache/frontend-implementation/self-check/frontend--field-calendar/analyze.log` |
| test | `flutter test --no-pub --concurrency=1 --timeout=30s test/field/calendar` | **0** | 逐条 82 例通过，末行 `00:11 +82: All tests passed!` | `.cache/frontend-implementation/self-check/frontend--field-calendar/test.log` |

* helper 汇总记录：`.cache/frontend-implementation/self-check/frontend--field-calendar/result.json`
  （`started_at 2026-10-16T18:24:30Z` → `finished_at 2026-10-16T18:24:54Z`；两个检查 `exit_code: 0`）。
* 未触发 180 秒硬超时（analyze 2.7s、test ≈11s）；日志中**没有** `[E]`、`RenderFlex overflowed`、
  `hit test` 警告或待决异常 —— 即 §1.2 的 5 例失败已实际转为通过。
* `result.json` 的 `source_hashes_before` 与 `source_hashes_after` 完全一致：本 owner 执行期间未再改文件，
  通过结论对应当前源码（哈希见该文件）。
* 覆盖口径：82 例 = 控制器 26 + 日期计算 10 + 布局 16 + 控件/交互 30。
* 本轮仍未做：真机/浏览器视觉验收、与真实业务后端的联调（见第 4 节）。

## 2. 逐 Requirement / Scenario 覆盖

### R1 默认进入月视图（1 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 打开视图页面 | `field_calendar_page.dart`（`CalendarController` 初始 `level = month`，`visibleMonth = 业务当前月`）；`calendar_month_view.dart` 为唯一初始视图 | `calendar_controller_test.dart` › 默认层级与月份导航 › 「默认进入月视图，显示月份为业务当前月」；`field_calendar_page_test.dart` › 默认进入月视图 › 「打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格」（并断言无周/日视图） | 代码 + 测试（已执行通过，见 §1.3） |

### R2 视图呈现的内容为任务（1 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 某日的日视图内容 | `calendar_models.dart` 只有任务模型（无日志类型）；`calendar_controller.dart` `_loadDayFirstPage` 以日范围查询；`calendar_day_view.dart` `_DayTaskCard` 呈现任务名与四状态 | `field_calendar_page_test.dart` › 日视图 › 「只包含归属所选日期的任务，不含其它日期任务」（并断言查询范围 = 该日）；`calendar_controller_test.dart` › 日视图 › 「只含所选日期，且按视口需求延续到该日完整任务」 | 代码 + 测试（已执行通过，见 §1.3） |

### R3 参考实现不构成要求（2 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 参考图含本系统不需要的能力 | 实现中不存在「日程/待办」双分栏、无「专注/统计」入口、无年视图、无第六个底部入口（三级视图是同一页面的页内状态） | `field_calendar_page_test.dart` › 状态与边界 › 「参考实现的能力不构成本系统要求：无日程/待办分栏、无专注/统计入口、无年视图」（文字断言 + 无 `NavigationBar`） | 代码 + 测试（已执行通过，见 §1.3） |
| 参考图仅约束风格取向 | 视觉全部引用 `core/ui/paper_ui.dart` 与 `core/theme/app_theme.dart`（纸面色板、手绘图标、胶囊按钮、低饱和半透明任务色），页面不自建取值 | `calendar_week_view` 的着色断言与 `field_calendar_page_test.dart` › 「任务条使用低饱和半透明底色与细边界」；`flutter analyze`（本 owner 已执行，exit 0 / `No issues found!`）确认本范围无自建色值告警 | 代码 + 测试（已执行通过，见 §1.3） |

### R4 月周日三级视图与逐级返回（8 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 月视图的样子 | `calendar_month_view.dart`（`_MonthTitleBar`/`_WeekdayHeader`/`_MonthGrid`，7 列整月） | 控件测试 › 默认进入月视图 › 「月份标题 + 星期表头 + 整月七列网格」 | 代码 + 测试（已执行通过，见 §1.3） |
| 点击日期或剩余省略号 | `_MonthDayCell`（整格 `onTap → openWeekFor`）与 `_MonthHiddenHint`（同一入口） | 控件测试 › 月格 › 「点击日期格、省略号与任务行都进入同一个周视图」 | 代码 + 测试（已执行通过，见 §1.3） |
| 月点击任务行 | `_MonthTaskRow.onTap → onOpenWeek(day)`（**不**调用详情导航）；测试同时断言 `openedTaskIds` 为空 | 同上（第三个 Finder 为任务行） | 代码 + 测试（已执行通过，见 §1.3） |
| 由周进入日 | `_WeekAxis` 日期表头 `onTap → openDay` | 控件测试 › 默认进入月视图 › 「点击日期格进入该日期所在周」+ › 日视图 › 「只包含归属所选日期的任务」 | 代码 + 测试（已执行通过，见 §1.3） |
| 周与日点击任务项 | `_WeekTaskBar.onTap`/`_DayTaskCard`（`PaperCard.onTap`）→ `FieldPageActions.openTaskDetail(taskId)` | 控件测试 › 日视图 › 「点任务项进入完整详情（周视图与日视图一致）」（断言两次 `openTaskDetail` 的 id） | 代码 + 测试（已执行通过，见 §1.3） |
| 逐级返回 | `FieldCalendarController.goBackOneLevel`（日→周→月）+ 页眉返回 + `PopScope` 接管系统返回 | 控件测试 › 逐级返回 › 「日返回原周、周返回原月，不直接从日跳回月」；控制器测试 › 「月点日期进入所在周，周点日期进入该日，返回逐级回退」 | 代码 + 测试（已执行通过，见 §1.3） |
| 从任务详情返回 | 详情由 navigation owner 经 `openTaskDetail` 打开，本页 State 不被销毁；返回后 `level`/`weekStart`/`selectedDay` 不变 | 控制器测试 › 同上（返回后 `weekStart` 不变）；控件测试 › 日视图 › 「点任务项进入完整详情」（点击后仍停留日视图，再点返回回到同一周） | 代码 + 测试（已执行通过，见 §1.3；端到端返回需真实详情页，见第 4 节） |
| 跨月周的返回 | `visibleMonth` 只在月视图导航中改变；周/日只改 `weekStart`/`selectedDay` | 控制器测试 › 「跨月的一周：日返回同一周，周返回最初进入的月份」；控件测试 › 逐级返回 › 「跨月周：日返回同一周，周返回最初进入的月份」 | 代码 + 测试（已执行通过，见 §1.3） |

### R5 月格最多三个任务行并可进入所在周（5 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 三个任务行以内 | `CalendarTaskLayout.monthCell`（≤3 全部展示，`hiddenCount = 0`）；`_MonthDayCell` 三个固定槽位 | 布局测试 › 月格摘要 › 「0、1、2、3 条都不显示省略号提示」；控件测试 › 「三条以内显示任务行且没有省略号提示」 | 代码 + 测试（已执行通过，见 §1.3） |
| 超过三个任务行 | 同上（`sublist(0,3)` + `hiddenCount`）；`_MonthHiddenHint` 用 `PaperGlyph.more`，**不写 `+n`** | 布局测试 › 「5 条任务显示前 3 行 + 下方省略号提示」；控件测试 › 「五条任务显示前三条与省略号提示，且不写 +n 计数」（含 `find.textContaining('+')` 为空） | 代码 + 测试（已执行通过，见 §1.3） |
| 省略号进入所在周 | `_MonthHiddenHint.onTap → onOpenWeek(day)` | 控件测试 › 「点击日期格、省略号与任务行都进入同一个周视图」 | 代码 + 测试（已执行通过，见 §1.3） |
| 查看未显示任务 | 周/日视图读取同一日期范围（日视图按日查询并分页到完整任务） | 控件测试 › 「日视图可看到该日完整任务，包含月格中未显示的任务」（5 条全部出现） | 代码 + 测试（已执行通过，见 §1.3） |
| 计数按任务而非文字行 | `MonthCellSummary.rows` 按**任务条目**计数；任务名走 `OverflowText` 单行自动滚动/拖动，不折行 | 布局测试 › 「计数按任务条目而不是标题折成的文字行数」；控件测试 › 「计数按任务条目：超长标题仍是一条任务行」 | 代码 + 测试（已执行通过，见 §1.3） |

### R6 年月选择面板确认后生效（5 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 选择并确认 | `calendar_month_picker.dart`（年箭头 + 12 个月 + 确认按钮）→ `CalendarController.applyMonthSelection` → `showMonth` → 新月份重新读取 | 控件测试 › 年月面板 › 「选择年月并确认后标题与网格切换到所选月份」（并断言按新月份重新查询） | 代码 + 测试（已执行通过，见 §1.3） |
| 未确认不切换 | 面板返回 `null`（取消 / 点遮罩）时页面直接返回，不调用 `applyMonthSelection` | 控件测试 › 「取消不切换月份」「点面板外关闭（未确认）不切换月份」 | 代码 + 测试（已执行通过，见 §1.3） |
| 非本月时按需出现 | `showsBackToCurrentMonth`（仅当显示月份 ≠ 业务当前月）；`_MonthTitleBar` 条件渲染 | 控件测试 › 「切到相邻月份后出现「回到本月」，点击即回到当前月」；控制器测试 › 「「回到本月」按需出现」 | 代码 + 测试（已执行通过，见 §1.3） |
| 当前月不占控件 | 当前月时该分支不产生任何 Widget（无占位、无置灰），文案统一为「回到本月」 | 控件测试 › 「当前月不呈现「回到本月」，也不为它保留占位或置灰控件」（`find.byKey`/`find.text` 均为空，且无「回到今天」） | 代码 + 测试（已执行通过，见 §1.3） |
| 保留快捷入口 | `showPreviousMonth`/`showNextMonth`/`backToCurrentMonth` 独立于面板 | 控件测试 › 「前后月箭头无需打开面板即可切换相邻月份」 | 代码 + 测试（已执行通过，见 §1.3） |

### R7 周视图按周一开始（4 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 周的范围 | `CalendarDateMath.weekDays`（周一为首日，7 天）；`_WeekAxis` 逐日表头 | 日期测试 › 周范围 › 「以周一为首日、周日为末日」；控件测试 › 「点击日期格进入该日期所在周」 | 代码 + 测试（已执行通过，见 §1.3） |
| 跨月或跨年 | `weekDays` 用「年月日」构造连续 7 天，不截断 | 日期测试 › 「跨年的一周仍是连续七天，不截断于年末」；控件测试 › 「从月末日期进入的周仍覆盖连续七天（可跨月）」 | 代码 + 测试（已执行通过，见 §1.3） |
| 不补充任务时刻 | 视图只有 7 个自然日列与任务条，无小时槽/时刻/全天区；模型无新增时间字段 | 控件测试 › 「周视图不新增小时槽、具体时刻或全天区」（`全天`/`00:00`/`09:00`/`12:00` 均不存在） | 代码 + 测试（已执行通过，见 §1.3） |
| 日期重叠的任务分行 | 用户取消互相遮盖；当前要求重叠任务向下分行、独立阅读和点击 | 旧绘制层级用例不再作为验收依据；按本轮最新验证记录验收 | 本轮待验证 |

### R8 日视图按日期筛选并覆盖该日完整任务（4 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 只含所选日期 | `_loadDayFirstPage` 查询 `start = end = selectedDay`；`calendar_day_view.dart` 只渲染该日结果 | 控件测试 › 「只包含归属所选日期的任务，不含其它日期任务」；控制器测试（断言查询范围与结果集） | 代码 + 测试（已执行通过，见 §1.3） |
| 完整列表可达 | `_DayTaskList` 按视口可见需求（400 逻辑像素内 / 内容不足一屏）请求下一页；末页由 `hasMore == false` 显式给出 | 控件测试 › 「多于一屏时继续加载到该日完整任务并可到达末页」（25 条 + 「没有更多了」）；控制器测试 › 「按视口需求延续到该日完整任务」 | 代码 + 测试（已执行通过，见 §1.3） |
| 空日 | `dayIsEmpty` → `AsyncRegion(empty)`，不填充其它日期任务或占位条目 | 控件测试 › 「该日没有任务时呈现空状态，不用其它日期任务或占位条目填充」 | 代码 + 测试（已执行通过，见 §1.3） |
| 点任务进详情 | `_DayTaskCard` → `onOpenTask` → `FieldPageActions.openTaskDetail` | 控件测试 › 「点任务项进入完整详情（周视图与日视图一致）」 | 代码 + 测试（已执行通过，见 §1.3） |

### R9 月视图在加载与失败时保持整月平铺（3 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 加载中的网格 | 月视图恒渲染 `_MonthGrid`；加载指示只占固定 44 高的 `CalendarStatusStrip`，不缩略、不压缩网格 | 控件测试 › 「首取加载中整月网格照常平铺，数据到达后日期格位置不变」（挂起读取 + 逐格存在断言 + `getRect` 对比） | 代码 + 测试（已执行通过，见 §1.3） |
| 失败时的网格 | 失败走同一条状态条（**面向用户的失败文字** + 数据区「重新读取」），网格形状与格位不变；技术原因不呈现给用户 | 控件测试 › 「取数失败时网格仍平铺，失败说明与重试在不改变网格形状的位置呈现」（并断言 `OpenAPI`/`契约` 一词都不出现在界面上） | 代码 + 测试（已执行通过，见 §1.3） |
| 数据到达后不变形 | 月格高度由 `CalendarMetrics.monthCellHeight` 固定（日号行 + 3 任务行 + 省略号行），与数据量无关 | 同「加载中的网格」（数据到达前后 `getRect` 相等） | 代码 + 测试（已执行通过，见 §1.3） |

### R10 周视图任务条加高可读且不重叠者合行（4 Scenario）

| Scenario | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 不重叠的条合并到同一行 | `weekLayout` 合行：按起始列 first-fit 放进第一条不冲突的行 | 布局测试 › 「日期范围互不重叠的条合并在同一行，按起始日期从左到右」「同一行永远不出现重叠的条」；控件测试 › 「互不重叠的两条排在同一行，按起始日期从左到右」（`getRect.top` 相等、left 递增） | 代码 + 测试（已执行通过，见 §1.3） |
| 重叠的条向下排布 | 重叠者另起一行，超高时整体纵向滚动，取消跨度绘制层级 | 以本轮不相交几何、长列表末条可达和实际渲染证据验收 | 本轮待验证 |
| 条内名称可读 | `CalendarMetrics.weekBarHeight`（随文字缩放，≥28 逻辑像素）；条内 `OverflowText` 使用密集数据档字号 | 控件测试 › 「重叠的条分别占行，条高与字号足以看清单行名称」（高度 ≥28、字号 = `AppDims.denseSize`） | 代码 + 测试（已执行通过，见 §1.3） |
| 条不使用高饱和实心色 | `CalendarTaskTint` 复用 `AppColors.taskTint`（0.60 叠加内容表面）+ `taskBorder` 细边界 | 控件测试 › 「任务条使用低饱和半透明底色与细边界」（底色 == `AppColors.light.taskTint(ongoing)`，且 ≠ `AppPalette.skyLight`） | 代码 + 测试（已执行通过，见 §1.3） |

### 跨规格的适用项（design-language / visual-style / navigation）

| 项 | 实现位置 | 测试与证据 | 等级 |
|---|---|---|---|
| 页眉不放刷新、失败重试在数据区 | `FieldPageFrame(header: PageHeader(...))` + `CalendarStatusStrip(onRetry:)`；失败文字取 `CalendarFailure.userMessage`（面向用户，不含实现细节） | 控件测试 › 失败态（「重新读取」在状态条、界面无 `OpenAPI`/`契约` 字样）；控制器测试 › 「面向用户的失败文案」两条；`PageHeader.exposesRefreshAction == false`（core 侧保证） | 代码 + 测试（已执行通过，见 §1.3） |
| 下拉刷新保留上下文 | `CalendarController.refresh` 只重读当前查询；层级/日期/月份不变 | 控件测试 › 「下拉刷新重新读取当前上下文，保留层级与所选日期」（真实 220 像素下拉手势）；控制器测试 › 「刷新保留层级、所选日期与显示月份」 | 代码 + 测试（已执行通过，见 §1.3） |
| 同一查询不重复并发 | `LoadCoordinator`（同 key 合并）+ `_rangeLoadedKey`/`_dayInFlight` 守卫 | 控制器测试 › 「重复读取同一查询不重复请求（首屏一次、切回复用）」「切换月份后旧响应返回也不改写当前月份的视图」「切换到别的日期时作废旧的在途读取」 | 代码 + 测试（已执行通过，见 §1.3） |
| 页面不可见不请求、不留加载态 | `FieldPageVisibilityScope.isPageVisible` → `setVisible` → `cancel` / 世代号递增；`phase` 在不可见时为 `idle` | 控件测试 › 「页面不在可见范围时不发起读取，也不呈现加载态」；控制器测试 › 可见性两条 | 代码 + 测试（已执行通过，见 §1.3） |
| 日期格式统一 | 月标题 `AppDate.month`；周/日表头 `AppDate.dayShort` + `AppDate.weekdayLabel`（同一 `YYYY.MM.DD 周X` 内容，两行呈现）；月格 `Semantics` 用 `AppDate.day` | 控件测试 › 周视图范围（`dayShort`/`weekdayLabel` 断言）；日期测试 | 代码 + 测试（已执行通过，见 §1.3） |
| 任务名称单行完整可读（不移动任务条） | 月格任务行与周条内均用共用 `OverflowText`（自动滚动 + 按住横向拖动；不改容器尺寸/条宽） | 控件测试 › 长标题仍为一条任务行（不折行、不改变计数）；`OverflowText` 行为由 design-language owner 自测 | 代码 + 测试（已执行通过，见 §1.3；拖动细节归 core） |
| 不新增视觉常量 | 本页面无颜色/字号字面量：色与字级取 `AppTheme.colors/text`，圆角/轮廓取 `AppRadius/AppStroke`；几何在 `calendar_metrics.dart` 按文字缩放计算 | `flutter analyze`（本 owner 已执行：`No issues found!`，含本页与 `features/calendar` 全部文件）+ 人工核对 | 代码（analyze 已执行通过，见 §1.3） |

## 3. 命令（本 owner 已执行 + 父集成复跑）

本 owner 已执行的权威命令与结果见 §1.3（helper 会串行 `analyze` / `test`，每套件 180 秒硬超时）。
父做集成/全库复跑时可用：

```powershell
cd E:\AI\pandora-actions
python .cache/frontend-implementation/self_check.py frontend--field-calendar   # 本范围，已通过
cd pandora_actions
flutter analyze && flutter test test/field/calendar                            # 等价的手工复跑
flutter test                                                                   # 全库（含其他 owner）
```

## 4. 未完成 / 外部依赖（不隐藏）

1. **真实后端联调未完成**：业务 OpenAPI 无 paths/schemas，本页没有生产适配器；
   `UnavailableCalendarRepository` 对任何读取都真实抛 `CalendarUnavailable`
   （`code = BACKEND_UNAVAILABLE`），页面显示失败与重试，**不显示假数据、不假成功**。
   用户看到的是普通说法（`CalendarFailure.userMessage`），技术原因只留在
   `CalendarUnavailable.message` / `CalendarFailure.message`（诊断、测试、联调用）。
   契约到位后只需实现 `FieldCalendarRepository.readTasks` 一个方法。
2. **路由接线已由 navigation owner 完成**：`lib/field/navigation/field_page_slots.dart` 的
   `buildCalendar() => calendar?.call() ?? const FieldCalendarPage();` 已接真实页面
   （`const` 构造、无必填参数，与契约一致）。本 owner 未改他人文件。
3. **任务详情页由他人交付**：点任务项调用 `FieldPageActions.openTaskDetail(taskId)`；
   详情主类为 `frontend--field-task-detail` 的 `FieldTaskDetailPage({required String taskId})`
   （兼容入口 `TaskDetailPage({required String id})`），由 navigation owner 在路由里构造。
   详情页落地后需补一次端到端「详情返回原周/原日」验证（本页 State 保活，
   已由控件测试间接覆盖「点击任务不回退层级」）。
4. **本范围检查已由本 owner 实际执行并通过**（§1.3：analyze exit 0 / `No issues found!`；
   test exit 0 / `+82: All tests passed!`，哈希前后一致）。仍未由本 owner 执行的是**全库**
   `flutter analyze` / `flutter test` 与两端发布构建 —— 那属于父的集成范围，本 owner 不并发跑全库。
5. **未做真机/浏览器验证**：小屏、两主题、文字缩放的行为已由代码路径覆盖
   （几何随 `MediaQuery.textScalerOf` 缩放、颜色取主题语义角色），但**未做视觉验收**。

## 5. Pending decisions（决策歧义，报父裁决；不擅自改需求）

1. **任务日期归属**：`backend--task` 只规定任务有开始时间与结束时间，未给跨天归属条款；
   业务 OpenAPI 为空。本页取最小解释 —— 任务覆盖 `[开始日, 结束日]` 的每一天，
   月格 / 周条 / 日列表用同一口径（`CalendarTask.covers`）。若后端查询口径是
   「按开始日归属」或「按截止日归属」，只需改 `calendar_repository.dart` 的适配器与
   `CalendarTask.covers`，页面与布局不变。**待服务端派生的查询契约确认。**
2. **排序对未关闭状态的处理**：`backend--task` 的 ① 只写「进行中先于已关闭」；
   日历呈现四种状态，本页把「未关闭」（进行中 / 待审核 / 已驳回 / 未知状态）
   统一排在进行中一组、已关闭之后不改变其余比较键（② 结束时间近者先 ③ 创建时间新者先
   ④ id 兜底）。这是对 ① 的最小推广，**未新增业务优先级**，也未使用已废除的优先级字段。
   若后端对日历场景另给排序口径，改 `CalendarTaskLayout.compareTasks` 一处即可。
3. **月格内日期文字的粒度**：规格要求日粒度统一 `YYYY.MM.DD 周X`。月格只有约 1/7 屏宽，
   本页格内显示**日号**（列头给 `周X`、标题给 `YYYY.MM`），整格的 `Semantics`
   使用完整 `AppDate.day(day)`。周视图与日视图表头使用完整格式（周表头按
   `YYYY.MM.DD` / `周X` 两行呈现同一字符串）。若要求格内也出现完整字符串，需要
   放宽网格密度，请明确取舍。
4. **月/周范围的取数上限**：为保证「完整任务」可算（周条跨度、月格省略号判据），
   月/周按 `hasMore` 连续取到末页，上限 `maxRangePages = 10`、每页 200 条；
   达到上限仍未到末页时状态条如实写「任务较多，未全部载入」，不假装完整。
   若后端支持整月一次返回，可把上限调到 1 页。
5. **状态条固定高度 44**：加载 / 失败 / 未全部载入共用同一条固定高度提示带，
   这是「加载与失败时保持整月平铺、数据到达不变形」的实现代价（就绪态留白）。
   若评审不接受就绪态的留白，需要另定「不改变网格形状」的提示位置。
6. **`CalendarClock` 是东八区业务时钟的第二处实现**（另一处在
   `lib/field/features/home/home_models.dart` 的 `FieldHomeClock`）。跨页面共用同一判据更稳妥，
   建议由父收敛到 `core`（`frontend--design-language` 或 entrypoints owner）；
   本 owner 不越权改他人目录，故先在本 capability 内实现并单测。
7. **`FieldCalendarPage` 增加可选 `clock` 参数**（与 `FieldHomePage` 的做法一致），
   用于测试固定「今天」；`repository` 仍为唯一业务注入点，路由接线签名兼容。
