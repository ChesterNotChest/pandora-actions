# frontend--field-calendar Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 任务名称不拼接展示前缀

#### Scenario: 保留真实名称

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::390×844 浅色：状态、起止与发起/接收层级完整
- Assertion scope: 日卡显示真实任务名「需求评审」；状态作为独立文字「进行中」出现在同一卡片内，不拼进名称；待审核、已驳回不出现，待关闭独立显示。

#### Scenario: 效果图沿用真实任务集合

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_visual_fixture_contract_test.dart::日历视觉夹具仅使用实际视图允许的任务状态
- Assertion scope: 日历视觉夹具的状态仅为 `ongoing/toBeClosed/closed`，待审核与已驳回只作为排除边界输入，不作为截图中的可显示任务。
- Coverage note: 该用例覆盖截图夹具的状态合法性，不逐项断言所有日历截图中的任务名称都来自真实业务集合。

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
  - [X] `pandora_actions/test/field/calendar/calendar_holiday_return_test.dart::恢复月视图时重读过期节假日标记`
- Assertion scope: 从周视图、详情及后台返回后无需等待轮询即可展示新任务；返回周视图后读取期间原任务保留。
<!-- Coverage note: 进入月视图后的滚动位置保持尚无独立断言。 -->

#### Scenario: 离开后立即返回

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_inflight_cancel_test.dart::取消后重新进入月视图，旧读取不继续分页`
  - [X] `pandora_actions/test/core/ui/load_coordinator_test.dart::读取重建后旧读取仍被视为取消`
- Assertion scope: 旧分页读取在重新进入及条目重建后保持取消；重新进入会启动新的读取。

### Requirement: 默认进入月视图

#### Scenario: 打开视图页面

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格
- Assertion scope: 页面顶层是真实 `PageHeader` 加月份标题、星期表头与整月七列网格，且 `weekStack`、`dayList` 均不存在。

### Requirement: 视图呈现的内容为任务

#### Scenario: 某日的日视图内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::日视图可看到该日完整任务，包含月格中未显示的任务
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::只包含归属所选日期的任务，不含其它日期任务
- Assertion scope: 日视图显示所选日期的完整任务集合，包含月格未显示的条目；其它日期任务不混入。用例断言的是页面呈现与日期归属，不是任务与日志的对象类型区分。

#### Scenario: 只出现我参与且已通过的任务

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在本人日历 1 天查询中
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::本人创建且本人关联的任务保留在日历结果中
- Assertion scope: 客户端请求的 `status` 恰为 `IN_PROGRESS/TO_BE_CLOSED/CLOSED`，并带 `associatedOnly=true`；本人创建且本人关联的任务仍保留在日历结果中。
- Coverage note: 该映射证明客户端请求过滤合同，不证明服务端实际只返回该集合；没有伪造服务端响应来验证“只出现”结果。`待关闭保留在...` 是 `calendar_api_test.dart` 中 personId/days 循环生成的运行时名称。

#### Scenario: 自己创建且自己也被关联

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::本人创建且本人关联的任务保留在日历结果中
- Assertion scope: 同一任务 creatorId 与当前用户关联同时成立时仍进入日历结果，`total` 为 1；创建者身份不导致额外排除。
- Coverage note: 用例夹具设置 `creatorId=42`（与测试当前用户一致）并断言请求带 `associatedOnly=true`；夹具没有单独的关联字段，“也关联本人”是从请求合同推断，不是响应中观察到的第二条关联记录。

#### Scenario: 审批通过后进入视图

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::进行中先于已关闭，即使已关闭任务截止时间更近
  - [ ] 覆盖缺口：无现成用例（原计划 approvalTransitionRefreshesCalendarVisibility 尚未创建）。
- Assertion scope: 已关闭任务可参与日历布局排序，证明 `CLOSED` 不是布局层排除状态；布局仍能把进行中与已关闭放在同一日期范围。
- Coverage note: 现有测试只证明 `CLOSED` 任务能进入布局；审批动作、服务端状态变更和重新读取后的可见性没有端到端用例。计划中的 `calendar_approval_transition_test.dart` 尚未创建，故保持未勾选，不能把本行当作“审批通过后刷新出现”的完整证据。

#### Scenario: 关闭审核期间仍可见

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在本人日历 1 天查询中
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在本人日历 31 天查询中
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在人员详情日历 1 天查询中
- Assertion scope: 1/7/31 天及人员详情请求均包含 `TO_BE_CLOSED`，不排除待关闭；响应中的待关闭任务保留 `TaskStatus.toBeClosed`，total 不丢失。
- Coverage note: 测试名由 `calendar_api_test.dart` 的 personId/days 循环生成；本行使用运行时名称，文件内模板为 `待关闭保留在${personId == null ? '本人' : '人员详情'}日历 $days 天查询中`。这些是静态请求/响应映射，不覆盖“进行中 → 待关闭”“关闭被驳回 → 进行中”“审批通过 → 已关闭”的状态转换，也不覆盖刷新后月/周/日视图重新读取的可见性。

#### Scenario: 全部被过滤时保持空态

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_controller_test.dart::该日没有任务：空状态而不是失败或加载中
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::该日没有任务时呈现空状态，不用其它日期任务或占位条目填充
- Assertion scope: 无任务时 controller 进入真实空态；页面显示「这一天没有任务」，不显示重试，也不混入其他日期任务或占位条目。
- Coverage note: 两个用例只构造“完全没有任务”或“任务在其它日期”的夹具；没有在空态夹具中混入仅本人创建未关联、待审核或已驳回任务，因此不证明这三类被排除后的空态。排除集合的请求过滤另见“只出现我参与且已通过的任务”，不是本场景的页面级证明。

### Requirement: 月周日三级视图与逐级返回

#### Scenario: 月视图的样子

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点击日期格进入该日期所在周（周一起始的七个自然日）
- Assertion scope: 月标题、星期表头与全部日期格铺开；点日期格进入周一起始的七天周，前一日不在其中。

#### Scenario: 点击日期或剩余 `+n`

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点击日期格、`+n` 提示与任务行都进入同一个周视图，任务行不直接进详情
- Assertion scope: 日期格与 `hiddenHint`（`+n`）分别触发后都出现该日期所在周的七个表头，两路径进入同一周视图。

#### Scenario: 月点击任务行

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点击日期格、`+n` 提示与任务行都进入同一个周视图，任务行不直接进详情
- Assertion scope: 点月格任务行后进入该任务日期的周视图，且 `recorder.openedTaskIds` 为空，证明未直接进详情。

#### Scenario: 由周进入日

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_dateColumnOpensDay
  - [X] pandora_actions/test/field/calendar/calendar_controller_test.dart::月点日期进入所在周，周点日期进入该日，返回逐级回退
- Assertion scope: 周日期列点击后呈现该日的 `CalendarDayView`；控制器层级与所选日期同步切到日。

#### Scenario: 周与日点击任务项

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点任务项进入完整详情（周视图与日视图一致）
- Assertion scope: 周任务块与日任务卡点击都调用同一 `openTaskDetail`，传入对应任务 id。

#### Scenario: 逐级返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::日返回原周、周返回原月，不直接从日跳回月
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::系统返回同样逐级回退：日→周→月，不落到退出应用
- Assertion scope: 页眉返回与系统返回都先回周、再回月，中间不停留在日或直接跳月。

#### Scenario: 从任务详情返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::浮窗任务行打开详情，返回后仍是周视图
- Assertion scope: 由周视图进入详情后返回仍是 `weekStack`，`dayList` 与浮窗都不出现，层级与日期未变。

#### Scenario: 跨月周的返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::跨月周：日返回同一周，周返回最初进入的月份（不跟随周里其它月份）
- Assertion scope: 跨月一周内日返回仍回该周；周返回落到最初进入的月份，不跟随周里其它月份。

### Requirement: 翻页时固定页眉并同步日期上下文

#### Scenario: 固定页眉与新日期上下文

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::月视图向上连续滚动跨月：正文移动、页眉固定、无整页轨道
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::周视图翻页保持周视图，两个七日轴滑入滑出
- Assertion scope: 跨月滚动后 `PageHeader` 矩形与滚动前完全一致而页眉年月更新为目标月；翻周后页眉周范围文字为新周。

#### Scenario: 页眉操作保持可用

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::翻页中途返回上一层级，不残留半程日页
  - [ ] 覆盖缺口：翻页进行中点击页眉新建入口仍可操作、且点半程旧页不改层级的断言
- Assertion scope: 翻日动画中间帧点击页眉「返回上一页」可立即回周且无半程日页残留；新建入口在动画期间的可用性未被断言。

### Requirement: 视图页眉提供新建任务入口

#### Scenario: 从任一视图新建任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::$width 宽放大字号：月周日页眉加号均调用同一个新建入口
- Assertion scope: 页眉「新建任务」在月、周、日三种视图下分别点击都使同一 `openTaskCreate` 计数递增。

### Requirement: 视图页眉提供个人十大任务入口

#### Scenario: 从视图页眉进入个人十大任务面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入后底部仍选视图，地址是视图栏子路由
- Assertion scope: 点视图页眉「个人十大任务」后地址为 `FieldRoutes.calendarPersonalTopTasks`，底部仍选中视图栏而非新增顶层入口。

#### Scenario: 日志页眉不再提供同一入口

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::日志页眉不含个人十大任务入口
- Assertion scope: 日志页眉找不到「个人十大任务」tooltip，也不存在「切换到…」面切换入口。

### Requirement: 月格最多三个任务行并可进入所在周

#### Scenario: 三个任务行以内

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::三条以内显示任务行且没有 `+n` 提示
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::0、1、2、3 条都不显示 `+n` 提示
- Assertion scope: 当天不超过三条时每个任务行 key 都在，且 `hiddenHint` 不出现。

#### Scenario: 超过三个任务行

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::五条任务显示前三条，并以 +2 提示未显示的条数
- Assertion scope: 只画出前三条任务行，第四条位置显示 `+2`，不出现省略号提示。

#### Scenario: `+n` 进入所在周

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点击日期格、`+n` 提示与任务行都进入同一个周视图，任务行不直接进详情
- Assertion scope: 点 `hiddenHint` 后出现该日期所在周七个表头，且未打开任何任务详情。

#### Scenario: 查看未显示任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::日视图可看到该日完整任务，包含月格中未显示的任务
- Assertion scope: 从 `+n` 进周再点该日进日视图后，五个任务项全部出现，含月格未画出的条目。

#### Scenario: 计数按任务而非文字行

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::计数按任务条目：超长标题仍是一条任务行
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::计数按任务条目而不是标题折成的文字行数
- Assertion scope: 两条任务（其一标题极长）各占一个任务行，不因文字折行产生 `+n`；计数等于任务条目数。

#### Scenario: 长标题静态可读路径

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::monthBar_longTitle_staticEllipsis
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_fullTitleInSemanticsAndDetail
- Assertion scope: 月条超长名称静态省略且不自动移动；读屏与任务详情仍可取得完整原文名称。

#### Scenario: 跨天条不重复计数

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::跨天条与当天任务共同占用覆盖数，隐藏计数不重复
- Assertion scope: 同一天普通任务与跨天条各计一次，`+n` 等于当天覆盖任务数减去实际画出条数，跨天条不重复累加。

#### Scenario: 优先显示跨天较长任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::长跨度任务优先展示，短任务隐藏数准确
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::同跨度使用既有排序，跨月长任务在边界周保持显示
- Assertion scope: 按实际覆盖业务日数从大到小取条，等跨度沿用原查询顺序；隐藏数等于覆盖总数减绘制数。

### Requirement: 月视图跨天任务连续连接

#### Scenario: 同周连续跨天

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::同一周跨天任务只生成一根连续条，不按天拆成多个 pill
- Assertion scope: 周一到周三连续可见的同一任务生成一条跨三列的 segment，只有一条标题，不拆成三个孤立条。

#### Scenario: 跨周与可见上限

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::跨周任务在周边界分成两根条，并标注续接方向
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::每天只取前 3 条可见；第 4 条计入隐藏计数，不给它虚构日期
- Assertion scope: 只在周边界分段并带续接标记；超限日期只计入隐藏数，可见片段不虚构跨越隐藏日期的连接。

### Requirement: 月周任务条仅显示任务名称

#### Scenario: 月周名称与日状态

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekBlock_showsNameOnly_statusInSemantics
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::390×844 浅色：状态、起止与发起/接收层级完整
- Assertion scope: 周块内只有任务名称、无可见状态文字；日视图卡片仍独立显示「进行中」等真实状态，状态未被删改。

#### Scenario: 周时间块不省略状态语义

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekBlock_showsNameOnly_statusInSemantics
- Assertion scope: 语义 label 同时包含名称「需求评审」、真实状态「待审核」与完整起止 `2026.09.10 09:15`–`10:45`。

### Requirement: 年月选择面板确认后生效

#### Scenario: 年月与翻月操作位于页眉

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格
- Assertion scope: `monthTitle` 位于真实 `PageHeader` 内，正文紧接星期行与日期网格，没有重复的年月工具栏；实现已移除页眉前后月箭头。

#### Scenario: 选择并确认

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::选择年月并确认后标题与网格切换到所选月份
- Assertion scope: 点击年月标题打开 `monthPicker`，确认后标题文字与日期格集合切到所选月份。

#### Scenario: 未确认不切换

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::取消不切换月份
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点面板外关闭（未确认）不切换月份
- Assertion scope: 取消与点面板外关闭两条路径都保留打开面板前的显示月份与网格。

#### Scenario: 非本月时按需出现

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::切到相邻月份后出现「回到本月」，点击即回到当前月
- Assertion scope: 非当前月时出现 `backToCurrentMonth`，点击后回到当前月并再次隐藏该入口。

#### Scenario: 当前月不占控件

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::当前月不呈现「回到本月」，也不为它保留占位或置灰控件
- Assertion scope: 当前月下 `backToCurrentMonth`、文字「回到本月」「回到今天」均不存在，无占位控件。

#### Scenario: 保留快捷入口

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::连续滚动无需打开面板即可切换相邻月份
- Assertion scope: 不打开选择面板，仅靠连续滚动即可前后切换相邻月份并回到当前月。

### Requirement: 月视图页眉在窄屏完整显示年月

#### Scenario: 窄屏与放大字号

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::360×800 浅色 1.3：页眉内非本月紧凑「回到本月」仍可操作且不溢出
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::$width 宽放大字号：月周日页眉加号均调用同一个新建入口
- Assertion scope: 360 宽 1.3 字号下 `2026.09` 未超行且保留年份，「回到本月」在 `PageHeader` 内、tooltip「显示当前月份」、命中区 48×48。

#### Scenario: 翻月与固定页眉

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::360×800 浅色 1.3、6 周月：整网格滚动可达第 6 行且不裁切
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::月视图向上连续滚动跨月：正文移动、页眉固定、无整页轨道
- Assertion scope: 窄屏滚动跨月时页眉保持原位并完整更新年月；回到当前月后 `backToCurrentMonth` 消失。

### Requirement: 日视图按日期筛选并覆盖该日完整任务

#### Scenario: 只含所选日期

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::只包含归属所选日期的任务，不含其它日期任务
- Assertion scope: 日列表只出现归属于所选日期的任务项，其它日期任务不渲染。

#### Scenario: 完整列表可达

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::多于一屏时继续加载到该日完整任务并可到达末页
- Assertion scope: 多于一屏时继续加载可到达末页并展示该日全部任务，不停在首屏。

#### Scenario: 空日

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::该日没有任务时呈现空状态，不用其它日期任务或占位条目填充
- Assertion scope: 空日显示空状态文案，不出现其它日期任务或占位条目，也不显示重试。

#### Scenario: 点任务进详情

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点任务项进入完整详情（周视图与日视图一致）
- Assertion scope: 日任务卡点击调用既有 `openTaskDetail`，传入该任务 id 进入完整详情。

### Requirement: 日期范围读取使用服务端闭区间交集

#### Scenario: 日期范围包含最后一天下午与末秒毫秒

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::末毫秒任务进入范围：rangeEnd 精确到 23:59:59.999
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::日视图只补当前页人员，且单日 rangeEnd 不漏当日下午任务
- Assertion scope: 请求 `rangeEnd` 为结束日 `23:59:59.999`，23:59:59.500 与 15:00 开始的任务都进入结果。

### Requirement: 日期范围分页与服务端 total/last 一致

#### Scenario: 按需读取窗口分页

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::limit 超过后端 100 时拆页读取，total 保留服务端过滤后总数
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::服务端日期交集与按需分页：日粒度归一、offset 非对齐、total/last 判末页
- Assertion scope: 超过 100 的窗口拆成连续页、非页边界 offset 跳过页内前几条；`hasMore` 由服务端 `last`/`total` 判定而非满页推断。

### Requirement: 月视图在加载与失败时保持整月平铺

#### Scenario: 加载中的网格
- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::首取加载中整月网格照常平铺，数据到达后日期格位置不变
  - [X] flutter test test/field/calendar
- Assertion scope: 请求未返回与返回后保持七列整月几何，无加载浮层；失败保留说明与重试。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 失败时的网格

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::取数失败时网格仍平铺，失败说明与重试在不改变网格形状的位置呈现
- Assertion scope: 读取失败时网格与日期格矩形保持不变，失败说明与重试入口在不改形状的位置出现。

#### Scenario: 数据到达后不变形

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::首取加载中整月网格照常平铺，数据到达后日期格位置不变
- Assertion scope: 数据到达并填入任务行后日期格矩形与加载中一致，不发生重排。

### Requirement: 日视图人员信息使用真实任务详情与用户资料

#### Scenario: 显示真实发起人与接收人

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_people_integration_test.dart::真实适配器到日视图人员显示，${dark ? '暗色' : '浅色'} 360 宽 1.3 字号
- Assertion scope: 日卡显示「创建人 李维 · 关联者 苏文岚」真实姓名，不出现用户 ID 或「姓名未提供」；同用户只读取一次未单独断言。

#### Scenario: 人员读取部分失败

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_people_integration_test.dart::真实无接收人与人员读取失败在日视图区分显示，任务仍可进入详情
- Assertion scope: 失败任务显示「人员信息暂不可用」且仍可点击进详情，不渲染「接收 未提供」这类虚假空名单。

#### Scenario: 正常空名单与刷新

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_people_integration_test.dart::真实无接收人与人员读取失败在日视图区分显示，任务仍可进入详情
- Assertion scope: 详情成功且接收人为空时显示「创建人 李维 · 关联者 暂无」；刷新后重查并展示新增接收人的断言未覆盖。

### Requirement: 参考图只限定周视图主体结构

#### Scenario: 采用主体结构而不照搬内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_referenceStructure_noChrome
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::参考实现的能力不构成本系统要求：无日程/待办分栏、无专注/统计入口、无年视图
- Assertion scope: 周视图只有七列泳道、小时刻度与全天区，无会员、广告、兔子角色或底部导航等参考内容。

#### Scenario: 全天区按真实整日覆盖派生

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_connectsConsecutiveDaysIntoOneBar
- Assertion scope: 周二/周三整日在顶部连成一根横条，周一 15:00–24:00 与周四 00:00–11:00 只留在下方泳道，分区由起止时刻派生。

### Requirement: 周视图按周一开始并采用固定日期轴

#### Scenario: 周的范围

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_sevenColumns_mondayToSunday_headerRange
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点击日期格进入该日期所在周（周一起始的七个自然日）
- Assertion scope: 进入周视图后覆盖该日期的周一至周日七天，页眉给出完整起止范围，同时存在日期轴、全天区与 24 小时时间轴。

#### Scenario: 跨月或跨年

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_crossMonthAndYear_keepsSevenDays
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::从月末日期进入的周仍覆盖连续七天（可跨月）
- Assertion scope: 跨月与跨年的一周仍是连续七天，不截断于月末或年末，页眉保留完整起止日期。

#### Scenario: 窄屏七列日期可读

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_narrowScale_keepsSevenColumnsReadable
- Assertion scope: 360/390 宽 1.3 字号下七个日号与星期分行显示、互不覆盖，点击某列仍进入该日日视图。

#### Scenario: 日期轴与全天区固定而泳道滚动

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_fixedDateAxis_whileTimelineScrolls
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_staysFixedWhileTimelineScrolls
- Assertion scope: 纵向滚动时间轴后日期轴与全天区的矩形位置不变，只有下方泳道内容移动。

### Requirement: 周视图使用七列日期泳道与二十四小时时间轴

#### Scenario: 七列与小时刻度同时成立

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_rendersSevenColumnsAndHourRuler
- Assertion scope: 390 宽下左侧出现两位小时刻度，七个日期泳道等宽并与日期轴逐列对齐，无横向滚动。

#### Scenario: 紧凑小时刻度为日期列让宽

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart::weekReference_compactHourLabels_leaveWidthToDateColumns
  - [X] pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart::weekReference_fullWidthSevenColumns_360And390
- Assertion scope: 刻度只占两位小时与必要间距，七个日期列取得剩余全宽；完整 `HH:00` 由读屏取得。

#### Scenario: 小时泳道高度按可读性增大

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart::weekReference_hourLaneHeight_matchesReference
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::外观参数：小时跨度 36，泳道与全天标题字号 12
- Assertion scope: 每小时纵向跨度为 36 并随 `textScaler` 放大，短任务仍保留可点击区域。

#### Scenario: 时间轴不画满横向小时格线

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart::weekReference_noHourGridLines_leaveCleanSwimlanes
- Assertion scope: 无任务覆盖的小时不出现横贯七列的深色格线，日期泳道分隔线保持轻量。

#### Scenario: 泳道与全天字号紧凑但语义完整

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::外观参数：小时跨度 36，泳道与全天标题字号 12
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_singleRowShowsMergedHiddenCount
- Assertion scope: 泳道块与全天横条可见名称均为 12sp 基线，全天区固定一行横条加一行 `+N`；横条读屏完整名称与起止未被该用例断言。

#### Scenario: 空周仍保留泳道与刻度

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_emptyWeek_keepsGrid
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_failed_keepsGrid
- Assertion scope: 空数据与读取失败时七列日期轴与 24 小时刻度仍在，状态说明不替换结构也不改列宽。

#### Scenario: 纵向滚动不翻周

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_verticalScrollDoesNotChangeWeek
- Assertion scope: 时间网格内纵向拖动只改时间轴偏移，周范围与日期上下文不变，也不触发横向翻周。

#### Scenario: 闭区间日末的全天任务进入顶部全天区

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_singleDayEndingAtLastMillisecond
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_crossWeekLastDayEndingAtLastMillisecond
- Assertion scope: 结束为当日 `23:59:59.999` 的整日任务只进顶部全天区，不再出现在下方时间轴；跨日与跨周末日同样处理。

### Requirement: 周视图以固定全天区承载连续整日片段

#### Scenario: 首末不足整日与中间整日互斥分区

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive
- Assertion scope: 周一 15:00–24:00 与周四 00:00–11:00 只在泳道，周二/周三只在全天区，任何一天不同时出现在两处。

#### Scenario: 连续整日跨列连接

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_connectsConsecutiveDaysIntoOneBar
- Assertion scope: 周二、周三合并为一根跨两列的连续横条，不按天拆成两根；周四片段留在下方泳道。

#### Scenario: 两行容量在后续日期恢复

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable
- Assertion scope: 周一显示 A 并计 `+2`、周二轮到 B、周三轮到 C，隐藏计数逐日回落且不出现空行加 `+N`。

#### Scenario: 隐藏日期断开横条且恢复后仍可点击

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable
- Assertion scope: 被折叠的整日任务恢复后从轮到它的首日重新起条、不与折叠日虚构连接，点击该横条仍打开同一任务详情。

#### Scenario: 同日超过两行按日计数

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_overlappingRunsShareSingleRowAndHideExtras
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_singleRowShowsMergedHiddenCount
- Assertion scope: 同一天三条整日任务只画一条，计数行显示 `+2`，点击 `+N` 进入该日日视图且列表含被隐藏的两条。

#### Scenario: 跨天同数合并为一个 +N

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_singleRowShowsMergedHiddenCount
- Assertion scope: 三条整日任务都覆盖周三与周四时只在周四列显示一个 `+2`，周三列不再重复该数字。

#### Scenario: 全天区与 +N 不随泳道滚动

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_staysFixedWhileTimelineScrolls
- Assertion scope: 纵向滚动时间轴后全天区与 `+N` 的矩形位置完全不变，不进入滚动容器也不滚出视口。

#### Scenario: 无整日片段不占高

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_withoutFullDay_hasNoAllDayBand
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::周视图使用二十四小时时间轴且无整日片段不显示全天区
- Assertion scope: 本周无完整整日片段时不渲染 `weekAllDayBand`，时间轴直接从日期轴下方开始，初始滚动不变。

#### Scenario: UTC 时刻按业务日判断整日覆盖

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::calendarApi_utcFullDaysUseBusinessDayAllDayPartition
- Assertion scope: `2026-10-21T16:00Z`–`2026-10-23T16:00Z` 按 +08:00 换算为 10.22 00:00–10.24 00:00，整日分区落在 10.22 与 10.23。

### Requirement: 周视图初始滚动取本周可见片段

#### Scenario: 默认定位到 07:00

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_initialScroll_defaultsTo0700_whenRangeIsSufficient
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_initialScroll_clampsWhenRangeIsInsufficient
- Assertion scope: 无早于 07:00 的可见片段时初始偏移对齐 07:00；范围不足时停在最大合法偏移仍显示该时刻。

#### Scenario: 更早任务进入初始视口

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_initialScroll_usesVisibleSegment
- Assertion scope: 本周最早可见片段 05:30 开始时初始偏移改为 5*60 分钟，该片段落在首屏。

#### Scenario: 跨周任务按本周裁剪后的片段定位

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_initialScroll_clipsCrossWeekTask
- Assertion scope: 上周 20:00 延续到本周的任务按裁剪后的周一 00:00 片段定位，初始偏移为 0，不使用周外原始时刻。

#### Scenario: 只有全天片段时不改变初始位置

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_allDay_ignoredByInitialScroll
- Assertion scope: 只有完整整日片段时初始滚动仍按 07:00 计算，全天区不把初始偏移拉到 00:00。

### Requirement: 周视图任务按业务时刻定位

#### Scenario: 按分钟定位任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_positionsByBusinessMinute
- Assertion scope: 09:15/18:45 等业务墙钟分钟直接决定块的上下位置，不按整点或日期条近似。

#### Scenario: 周任务块为无边框浅色矩形

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_blockFillUsesTagTint_notOnlyAccent
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::任务块使用低饱和半透明浅色矩形且无边框圆角
- Assertion scope: 任务块整块使用标签低饱和底色，不是仅左侧色条；无边框/圆角装饰，块顶底仍对应真实起止分钟。

#### Scenario: UTC 时刻按业务时区定位

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::calendarApi_keepsBusinessWallClockMinutes
- Assertion scope: UTC 时刻进入 `CalendarTask` 后保留业务时区墙钟分钟，不重复偏移；周视图按该墙钟定位。

#### Scenario: 深夜任务仍可定位

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_splitsLateNightSegment
- Assertion scope: 跨业务午夜的深夜片段按日切分，并在对应日期列保留真实分钟位置；结束恰为 `00:00` 时不在次日生成正时长片段。

#### Scenario: 缺失时刻如实失败

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::calendarApi_missingTimeFailsWithoutPlaceholder
- Assertion scope: 缺失开始或结束时刻时读取失败，不用 `00:00` 或占位任务伪造成功；页面走失败态。

#### Scenario: 普通块进详情而聚合块进浮窗

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点任务项进入完整详情（周视图与日视图一致）
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_popover_listsAllFourIncludingDirectTasks
- Assertion scope: 普通任务块点击进入既有详情；第三列 `+n` 聚合块点击打开浮窗，不直接进入某一条任务详情；浮窗列出该区间全部活动任务。

### Requirement: 周视图任务名称按块内高度换行

#### Scenario: 周块名称按可用高度自然换行

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_wrapsNameWithinBlockBounds
- Assertion scope: 名称在块内可用宽度/高度内自然换行，不横向溢出，不自动滚动；换行不改变块的时间坐标与日期列。

#### Scenario: 块高不足不改时间坐标

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_wrapDoesNotMoveTimeGeometry
- Assertion scope: 换行前后块顶/底时间坐标不变，文字布局不改变任务几何与真实时长。

#### Scenario: 续接提示不占名称列

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart::weekReference_continuationMarkDoesNotConsumeNameWidth
- Assertion scope: 周边界续接标记使用独立空间，不挤占任务名称的可用宽度；名称仍按该块列宽换行。

#### Scenario: 聚合块不显示单条任务名

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns
  - [ ] 覆盖缺口：无现成用例（原计划 weekThreeLane_aggregateBlock_hidesAggregatedTaskNames 尚未创建）。
- Assertion scope: 第三列聚合块显示 `+4` 等总数，C/D 不绘制普通任务块；该用例没有在 `+4` 子树内查找被聚合任务名。
- Coverage note: 现有用例证明 C/D 不渲染独立任务块，但没有断言聚合块内部不出现 C/D 名称；计划中的用例尚未创建，故保持未勾选。

### Requirement: 周视图跨天任务按日切分

#### Scenario: 两日任务分段

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_splitsCrossDayAtBusinessMidnight
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::weekGrid_splitsCrossDayAtBusinessMidnight
- Assertion scope: 纯布局用例断言周一/周二两个日索引与同一任务对象；页面用例只断言两个“跨日任务”文字出现和一个 `weekBar('cross')`，不断言两段分别落在周一/周二列，也不断言两段点击进入同一详情。
- Coverage note: 页面级列归属和“同一详情”点击没有断言；布局用例覆盖日切分与共享任务对象，页面用例覆盖实际页面出现两个片段。

#### Scenario: 跨多日的首末边界留泳道、中间整日到顶部

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_clipsToWeekAndMarksContinuation
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes
- Assertion scope: 周一 15:00–24:00 与周四 00:00–11:00 留在下方泳道；周二/周三只进顶部全天区并连成横条，不重复落入泳道。

#### Scenario: 周边界续接

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_clipsToWeekAndMarksContinuation
- Assertion scope: 周前已开始或周后未结束只在周一/周日边界显示续接，不画到相邻周或不存在的日期列。

#### Scenario: 结束于午夜不进入次日

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_endAtMidnight_hasNoNextDaySegment
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::weekGrid_endAtMidnight_hasNoNextDaySegment
- Assertion scope: 23:00–24:00 只在开始日显示，次日不生成零长度片段。

#### Scenario: 零时长任务可见

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_zeroDurationMarkerStaysAtStart
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekGrid_zeroDurationMarkerStaysAtStart_semanticsClickable
- Assertion scope: 零时长在开始时刻显示最小可点击标记，语义保留零时长事实，不显示为全天块或虚构一小时。

#### Scenario: 同日多段普通块

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores
- Assertion scope: A/B 各自连续，C 在聚合前后多段恢复直显，D 只切断冲突段；相邻普通块无重复标题或缝隙。

### Requirement: 重叠分段排除端点与全天对象

#### Scenario: 正常相交任务仍计入该段

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN
  - [ ] 覆盖缺口：无现成用例（原计划 weekThreeLane_partialTwoTasks_keepHalfWidthOutsideIntersection 尚未创建）。
- Assertion scope: 两条完全重叠 A/B 属于峰值 2 连通组，两列直显且不产生 `+n`，不因端点/最小矩形规则漏计；该夹具没有非交集段。
- Coverage note: delta 的 GIVEN 是 A 09:00–11:00、B 10:00–12:00，并要求 09:00–10:00 与 11:00–12:00 的单任务段仍保持半宽；现有用例不能证明该非交集几何。计划中的 partial 用例尚未创建，故保持未勾选。

#### Scenario: 最小矩形与零时长不参与统计

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_minimumHitRect_noOverlapCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_allDayAndZeroDuration_doNotIncreaseCount
- Assertion scope: 短任务提升后的命中矩形和零时长标记不增加 `+n`；真实起止与零时长语义保留，最小高度不参与分段或计数。

#### Scenario: 全天任务不参与泳道聚合

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_allDay_doesNotIncreaseIntervalCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_allDayAndZeroDuration_doNotIncreaseCount
  - [ ] 覆盖缺口：无现成用例（原计划 weekThreeLane_allDayWithTwoAfternoonOverlaps_showTwoColumns 尚未创建）。
- Assertion scope: 完整全天任务只进顶部全天区，不进入下方泳道或 `+n`；零时长标记不增加计数；现有用例没有断言下午 A/B 形成两列。
- Coverage note: 当前主规格写「单行横条容量（另有一行 `+N` 计数）」，测试断言 `allDayLaneCount=1`，与之一致。另有缺口：现有用例只断言 `overlapBlocks` 为空和零时长 marker 的 `columnCount == 1`，没有断言下午两条普通任务按峰值 2 两列直显；计划中的用例尚未创建。

### Requirement: 聚合块与相邻任务条的连续适配

#### Scenario: 聚合块与相邻块连续贴合

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns
  - [ ] 覆盖缺口：无现成用例（原计划 weekThreeLane_thirdColumnAdjacentSegments_stayContiguous 尚未创建）。
- Assertion scope: 前两列 A/B 与第三列 `+4` 水平等宽，三列边界不互相覆盖；该用例只有一个 `+4` 块，没有 C 在 `09:30–10:00`、`10:30–11:00` 的相邻第三列任务块。
- Coverage note: 现有用例证明水平等宽，不证明 delta 场景要求的三个第三列段纵向贴合；计划中的相邻第三列用例尚未创建，故保持未勾选。

#### Scenario: 窄屏色标仍可辨认

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_eightTasks_showPlus8_withEightColorTabs
- Assertion scope: 窄列下八个标签色标仍可见，`+8` 可读，色标不挤占计数；色标不是唯一信息，读屏仍可取得任务数与浮窗入口。

### Requirement: 短任务与零时长最小矩形不参与重叠统计

#### Scenario: 短任务提升高度仍不覆盖

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_minimumHitRect_noOverlapCount
- Assertion scope: 短任务真实起止不变、视觉高度可扩到最小点击矩形，但不生成 `+n`、不横向并排，也不覆盖下一块。

#### Scenario: 一分钟端点相接不并排且语义可定位

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekGrid_oneMinuteEndpoints_notPlus2_semanticsLocatable
- Assertion scope: 一分钟端点相接的两个任务不并排、不产生旧聚合计数；各自保留真实时刻、语义与可点击定位。

#### Scenario: 相邻半小时任务各自可点击

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_adjacentHalfHours_areVisibleAndIndependentlyClickable
- Assertion scope: 390×844 下相邻半小时任务矩形不互相覆盖，分别点击打开对应任务 id。

#### Scenario: 日终短任务留在画布内

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_dayEndMinimumRect_clipsToCanvas
- Assertion scope: 23:59 的短任务以 24:00 为底边向上扩展到最小高度，仍留在当日画布内，不进入次日。

#### Scenario: 零时长任务可见且语义完整

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekGrid_zeroDurationMarkerStaysAtStart_semanticsClickable
- Assertion scope: 零时长标记位于真实开始时刻，可点击且语义保留零时长事实；纯布局用例另断言它不参与正时长重叠计数。

### Requirement: 重叠段浮窗锚定与尺寸

#### Scenario: 浮窗锚定且不遮挡所点聚合块

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_popover_listsAllFourIncludingDirectTasks
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::点击浮窗外关闭并回到周视图，不误进日视图
- Assertion scope: 浮窗锚定到所点聚合块且不遮住该块，位置限制在安全区内；关闭用例断言点浮窗外关闭后回到原周泳道，不误进日视图，聚合块仍可再次点击。

#### Scenario: 窄屏与大字号边界不溢出

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_narrowScale_staysInSafeArea
- Assertion scope: 360/390 宽、1.3 字号且聚合块靠近日终或屏幕边缘时，浮窗仍在安全区内完整可读，长标题换行、内容可纵向滚动，无水平溢出。

### Requirement: 重叠段浮窗任务清单

#### Scenario: 打开浮窗列出此段确切任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_popover_listsAllFourIncludingDirectTasks
- Assertion scope: 浮窗列出该段全部活动任务，包括前两列已直显的 A/B，名单条数等于 `+4` 的 4，不按隐藏任务数少列；不混入段外任务。
- Coverage note: 用例确认 A/B/C 标题与 A/B/C/D 条目 key，但不单独断言 D 的标题或每行真实起止；跨段用例覆盖 A 的真实起止和长标题换行。

#### Scenario: 跨多个聚合段的任务保持真实起止与顺序

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle
- Assertion scope: 跨多个聚合段的任务每行显示真实完整起止，按既有查询顺序去重，长标题换行不改变顺序。

#### Scenario: 段外任务不进入浮窗

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_excludesOutsideTasks
- Assertion scope: 不属于该聚合段的任务不进入浮窗，段外数据不混入；浮窗条数仍等于该段活动任务数。

#### Scenario: 每条任务整行使用标签底色

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_eachTaskRowUsesFullTagTint
- Assertion scope: 浮窗每条任务整行背景取该任务标签低饱和色，无标签行取中性底；不是只有左侧色条或标签 chip。

### Requirement: 重叠段浮窗交互与无障碍

#### Scenario: 点项进详情并返回保留滚动

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_detailUsesFieldPageActionsAndRealDeps
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::浮窗任务行打开详情，返回后仍是周视图
- Assertion scope: 浮窗任务行复用真实 `FieldPageActions.openTaskDetail` 与依赖打开详情；返回后仍停在周视图，日期、层级与滚动保留。

#### Scenario: 浮窗详情复用依赖快照并显示真实内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_detailUsesFieldPageActionsAndRealDeps
- Assertion scope: 浮窗详情使用页面注入的真实依赖快照，不新建第二套详情入口；显示的是该任务真实数据。

#### Scenario: 关闭浮窗回到原泳道

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::点击浮窗外关闭并回到周视图，不误进日视图
- Assertion scope: 点击遮罩关闭浮窗后回到原周泳道，日期与层级不变，不误进日视图；关闭后仍可再次打开。

#### Scenario: 读屏与键盘可操作

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_a11y_focusSemantics48dp
- Assertion scope: `+n` 语义包含时间段与任务数；浮窗焦点、任务项和关闭动作均可操作且命中区至少 48dp；关闭后焦点回到 `+n`。

### Requirement: 周/月日期标记不以黑色轮廓表示选中

#### Scenario: 今天保留黄色提示

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图
- Assertion scope: 今天仍使用 butter/黄色提示并保留「今天」读屏；选中日期没有 ink 黑色边框。

#### Scenario: 选中日期没有黑色圈或框

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::月视图去掉所选日黑色圆圈，今天仍为黄色，点击日期仍进周
- Assertion scope: 月格选中日没有 ink 圆圈，selected 语义保留；今天仍为黄色，点击日期仍进周。

#### Scenario: 今天与选中同日不叠加轮廓

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::calendarDateMarker_todaySelected_noDoubleOutline
- Assertion scope: 今天与选中同一天时只显示 butter + selected，不出现黑色边框或双圈。

#### Scenario: 日期点击与日视图不变

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图
- Assertion scope: 点击周日期仍进入日视图；月格与省略号路径由既有日期点击用例保留。
- Coverage note: 本行只映射周日期点击；月格/省略号进入周或日的路径没有在本行单独断言。

#### Scenario: 窄屏与大字号不因去轮廓而溢出

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::calendarDateMarker_narrowScale_noOverflow
- Assertion scope: 360/390 宽、1.3 字号下日号与星期分行，无裁切、重叠或横向溢出。

### Requirement: 日历视图文本不自动滚动

#### Scenario: 月条长名称保持不动

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_monthBarStaysStatic
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::monthBar_longTitle_staticEllipsis
- Assertion scope: 静置观察与滚动后月条文字相对任务条偏移不变，显示省略号，任务条位置与日期归属不变。

#### Scenario: 周时间块长名称保持不动

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_weekBlockWrapsWithoutAutoScroll
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_doesNotConsumePageSwipe
- Assertion scope: 块内名称静态换行不自动滚动；从块上横向拖动达到阈值时翻周而非移动文字，时间坐标不变。

#### Scenario: 日卡名称最多两行

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_dayCardMaxTwoLines
- Assertion scope: 日卡名称最多两行后省略，不启动自动滚动，点击仍打开完整详情。

#### Scenario: 完整名称可由语义与详情取得

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_fullTitleInSemanticsAndDetail
- Assertion scope: 被省略的日历任务名称在读屏语义与任务详情中取得同一份完整原文，不因省略丢失。

### Requirement: 授权任务总表入口

#### Scenario: 从任一日历层级查看全部任务

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart::FieldApp 把注入的真实适配器集交给生产路由页面
- Assertion scope: 从日历页眉点「授权任务总表」打开 `TaskOverviewPage` 并注入真实 repository；返回后日历 State、周起始与所选日期不变。

### Requirement: 周与日视图左右滑动翻阅相邻周与日

#### Scenario: 周与日按各自粒度翻阅

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::上下连续滚动跨月、左右滑动翻周与翻日，保持层级并更新日期查询
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::跨年翻周、闰年翻日以及返回上下文
- Assertion scope: 周视图滑动只切相邻七天、日视图只切一天，视图类型不变，查询范围同步更新且返回上下文正确。

#### Scenario: 翻日跨周及快速连续翻阅

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::快速翻日清除旧日任务与分页，迟到响应不能覆盖当前日期
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::翻日读取中：新页不沿用旧日任务，迟到响应只落到新日期
- Assertion scope: 跨周连续翻日时新日期不显示旧日任务、不沿用旧分页，迟到响应不回写当前日期，返回回到当前日期所在周。

#### Scenario: 文字上横拖达到阈值仍翻页

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_doesNotConsumePageSwipe
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_dragStaysStatic_andUsesPageThreshold
- Assertion scope: 从周块或日卡名称起手横拖达到阈值时翻周/翻日，文字自身不移位，也不进入详情。

#### Scenario: 短横拖与纵向手势不翻页

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::periodFlip_taskTextShortDrag_andCrossAxisDrag_doNotFlip
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_nonTopVerticalDragScrollsWithoutRefresh
- Assertion scope: 短横拖、纵向滚动与下拉都不改变日期范围，文字静止；纵向手势按既有滚动/刷新合同处理。

### Requirement: 主月视图连续双向滚动

#### Scenario: 向后连续跨月

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::月视图向上连续滚动跨月：正文移动、页眉固定、无整页轨道
- Assertion scope: 连续上滑越过月份边界后新月份日期格按自然顺序出现，正文随滚动移动，不存在整页翻月轨道与吸附。

#### Scenario: 向前连续跨月

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::月视图向下连续滚动回到上个月
- Assertion scope: 向下滚动可连续回到上一个月，页眉年月随之更新，不出现边界卡点或整页翻月轨道。

#### Scenario: 长距离快速滑动与反向

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::长距离滚动与中途反向：连续经过多个日期，不按月吸附
- Assertion scope: 连续两次长距离滚动跨到 10 月、11 月，反向滚动立即回 10 月，不强制落到某月边界。

#### Scenario: 跨年闰日和月份天数变化

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::连续上滑跨年继续滚动，没有可翻阅上限
  - [X] pandora_actions/test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::连续滑过一年后反向滑回，不存在月份边界卡点
- Assertion scope: 连续上滑可达次年 2 月且无月份上限，反向滑回同样连续；每个真实业务日期按顺序可达。

#### Scenario: 短位移与静止落点

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::短距离拖动释放后停在当前位置而不是按月吸附
  - [X] pandora_actions/test/field/calendar/calendar_period_release_continuity_test.dart::月视图滚动后页面被覆盖再返回：保持真实落点，不回到月初
- Assertion scope: 短距离拖动释放后停在真实滚动位置、不回到整月起点；离开再返回仍保留该落点。

#### Scenario: 小屏大字号与六周月份

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::$width 小屏大字号连续滚动穿过六周月份：方向 $direction
- Assertion scope: 360/390 宽、矮屏与 1.3 字号下五周与六周月份两个方向都能跨越月份，日期与任务仍可读可点。

#### Scenario: 数据加载期间连续浏览

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::跨入尚未加载的月份：连续滚动不被拦截，加载态真实可见
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::跨入读取失败的月份：失败态可见且重试后恢复
- Assertion scope: 跨入未加载或失败的月份仍可继续滚动，加载与失败状态真实呈现并可重试恢复，迟到请求不改写当前日期。

#### Scenario: 保留既有行为和权限

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_default_regression_test.dart::默认overlay为空且laneCount为3时任务月历保留+n状态层和点击
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::任务条上纵向拖动由连续月历消费，不打开任务详情
- Assertion scope: 连续月历保留 `+n` 状态层与点击，任务条上纵向拖动只滚动月历、不误开详情，原有导航与过滤仍有效。

### Requirement: 跨月边界与月中展示一致

#### Scenario: 任务跨月连续展示

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_month_test.dart::跨月任务在月份边界与月中使用同一任务条，不断裂
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::跨月任务在月末格里连续，月末后在次月网格续接
- Assertion scope: 边界处的日期排列、任务条外观与延续关系和月中一致，每个实际覆盖日期准确显示，不断开、不漏显。

#### Scenario: 跨年和闰年任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_month_test.dart::跨年任务在 12 月与次年 1 月的真实周上连续显示
  - [X] pandora_actions/test/field/calendar/calendar_continuous_month_test.dart::闰年 2 月末到 3 月的任务覆盖 2 月 29 日且连续
- Assertion scope: 12 月到次年 1 月与闰年 2 月末到 3 月的任务按同一任务条规则显示，覆盖正确年份与 2 月 29 日。

#### Scenario: 边界重叠与点击

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::跨月周与月中周的重叠任务使用相同条数及隐藏数量
- Assertion scope: 跨月边界周与月中周的重叠条数与隐藏数量一致，说明边界不产生额外断条或不同遮挡；点击目标一致性未单独断言。

#### Scenario: 加载回收后保持跨月一致

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::跨多年移动窗口并反向返回时，迟到的旧窗口不会污染当前任务
  - [X] pandora_actions/test/field/calendar/calendar_continuous_scroll_acceptance_test.dart::相邻月份中较早发起的迟到请求不能覆盖新任务
- Assertion scope: 迟到响应不把旧日期任务覆盖到当前可见日期，滚远再返回后跨月任务仍按月中规则显示，不重复不断条。

### Requirement: 翻阅使用与手势方向一致的滑移动效

#### Scenario: 月视图中间帧上下错位

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::月视图向上连续滚动跨月：正文移动、页眉固定、无整页轨道
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_visual_test.dart::390×844 月视图连续滚动起点/中间帧/松手落点
- Assertion scope: 中间位置相邻月份日期连续可见，正文随实际滚动位置移动，不以整月卡扣或重叠旧页代替。

#### Scenario: 周与日中间帧左右错位

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::周视图翻页保持周视图，两个七日轴滑入滑出
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::日视图翻页保持日视图，空日也随页面一起滑入
- Assertion scope: 翻页中间帧旧页 left<0、新页 left>0 同时可见，动画结束后只剩目标日期范围一页。

#### Scenario: 跟手后连续滑入

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::长距离滚动与中途反向：连续经过多个日期，不按月吸附
  - [ ] 覆盖缺口：周/日拖动达到阈值抬手后从抬手位置继续滑入、不先归零的断言
- Assertion scope: 主月历拖动与松手后都停在真实滚动轨迹上、不按月落位；周/日跟手续接的连续滑入未被断言。

#### Scenario: 减少动画

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::系统 reduce motion：月历仍可自由滚动
  - [X] pandora_actions/test/field/calendar/calendar_period_release_continuity_test.dart::减少动画：短拖仍保留中间位置，继续滚动可跨月
- Assertion scope: 开启减少动画后月历仍可自由停在中间位置、不出现月边界吸附；周/日直接呈现目标页未被这两个用例断言。

### Requirement: 翻页加载状态、快速连续与中断收束

#### Scenario: 加载或失败状态随页运动
- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::跨入尚未加载的月份：连续滚动不被拦截，加载态真实可见
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::跨入读取失败的月份：失败态可见且重试后恢复
  - [X] flutter test test/field/calendar
- Assertion scope: 月周读取无加载浮层、失败仍对应日期；原日视图状态、连续翻阅、中断收束与短滑/点击/刷新断言保持。
- Coverage note: 只修改周/月加载浮层预期，日视图的页内加载不删除。

#### Scenario: 快速连续与中途离开

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::翻页中途返回上一层级，不残留半程日页
- Assertion scope: 翻页过程中返回上一层级后只留周视图，无半程日页与错误层级残留。

#### Scenario: 各方向短滑与轻触不误翻

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_period_swipe_test.dart::短纵向拖动保留落点但不翻月，横向滑动也不翻月
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::periodFlip_taskTextShortDrag_andCrossAxisDrag_doNotFlip
- Assertion scope: 月视图短纵向拖动保持实际落点不吸附、横向滑动不翻月；周/日短横拖不改变日期范围且文字不自滚动。

#### Scenario: 标题手势达到阈值仍翻页

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_text_gesture_test.dart::calendarText_dragStaysStatic_andUsesPageThreshold
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::任务条上纵向拖动由连续月历消费，不打开任务详情
- Assertion scope: 从任务条起手纵向拖动使月历正文连续滚动并跨月，文字不单独移动，也不误触任务详情或刷新。

### Requirement: 视图页眉提供人员查找入口

#### Scenario: 从视图查找人员后返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::人员视图拒绝访问不显示目标数据且返回仍保留查找层级
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 月、周、日页眉均打开共享 `PeopleLookupPage` 并注入同一只读 repository/当前会话；点击人员行进入对应 `FieldPersonCalendarPage`，personId、会话与依赖正确；从目标页返回保留部门层级与搜索词，退出查找保留原日期和视图；logout 关闭查找页、清空旧行并 invalidate repository。拒绝概览时显示“没有访问权限”，资料卡、目标日历与日志标记均不出现，返回仍保留人员查找层级。“唯一入口”由日志页用例的否定断言保证：日志页眉没有人员查找按钮。
- Coverage note: 未直接断言查找列表滚动位置，也未单独覆盖 A→B 换账号；测试没有可触发“人员维护/选择提交”的写入口，因此该否定行为只有路径层面保障。拒绝路径在当前 main spec 中无独立 scenario，归入本 requirement 的服务端权限约束。

### Requirement: 同日重叠按真实半开边界分段

#### Scenario: 部分重叠只按交集并排

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN
  - [ ] 覆盖缺口：无现成用例（原计划 weekThreeLane_partialTwoTasks_renderTwoColumns_withoutPlusN 尚未创建）。
- Assertion scope: 两条完全重叠任务各占半宽且不出现 `+n`；该夹具没有非交集段，不证明 A 的 `09:00–10:00`、`11:00–12:00` 单任务段仍保持半宽。
- Coverage note: delta 场景要求 A `09:00–12:00`、B `10:00–11:00` 的部分重叠几何；现有用例是全重叠夹具。计划中的 partial 用例尚未创建，故保持未勾选。

#### Scenario: 真实端点相接不计重叠

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_endpointTouch_startsNewGroup
- Assertion scope: 09:00–10:00 与 10:00–11:00 端点相接时各为独立组，两个普通块全宽，不显示 `+n`，也不因最小命中矩形被算成同一重叠段。

### Requirement: 周视图连通组峰值决定列宽

#### Scenario: 独立单条与纯两条、纯三条组使用各自宽度

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_independentSingleGroup_usesFullWidth
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN
- Assertion scope: 完全独立单条组整列宽；纯两条组半宽；纯三条组三分之一宽；三组均不显示 `+n`。

#### Scenario: 连通组峰值决定列宽且组内暂时单条不扩宽

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_peakFourGroup_keepsFixedThirds_whenOnlyOneTaskRemains
- Assertion scope: 峰值 4 的组固定三列；组内活动数回落到 1 时，任务保留原列位和三分之一宽，不扩宽、不居中、不换列填空。

### Requirement: 周视图第三列承载区间总数聚合

#### Scenario: 两条完全重叠显示两列

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN
- Assertion scope: 两条完全重叠显示两列普通块，不出现第三列 `+n`；两列等宽且均在日期列内。

#### Scenario: 三条完全重叠显示三列

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN
- Assertion scope: 三条完全重叠显示三个三分之一宽普通块，全部直显，不出现 `+n`。

#### Scenario: 四条重叠前两列直显且第三列为 +4

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_fourSimultaneous_thirdShowsPlus4_totalCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns
- Assertion scope: 前两列各直显一条，第三列显示 `+4`（区间活动总数，不是隐藏数），三列等宽；不显示旧的两条聚合计数。

#### Scenario: 八条重叠第三列为 +8

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_eightSimultaneous_thirdShowsPlus8_notHiddenCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_eightTasks_showPlus8_withEightColorTabs
- Assertion scope: 八条同时活动时第三列显示 `+8` 和八个色标，不是隐藏数 `+6`；前两列各直显一条。

#### Scenario: 长任务可多个不连续聚合区间且中间恢复直显

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longTask_multipleAggregateSections_thenReturns
- Assertion scope: 长任务可先聚合、中间恢复直显、再次聚合；列位/宽度变化点与真实活动边界一致，不把整条长任务吞并成一个聚合块。

### Requirement: 周视图重叠列位保持连续

#### Scenario: 长任务 A/B 跨多次密度变化保持列位与宽度

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_longAB_stayContinuousInCompactHeight396
- Assertion scope: A/B 跨多次密度变化保持同 x、同 width 的连续矩形；C 在聚合前后恢复第三列；人员紧凑周复用同一列位算法，396 高卡内不溢出。

### Requirement: 同任务相邻直显区间合并

#### Scenario: A/B 整矩形连续且 C 在聚合前后多段恢复

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_longAB_stayContinuousInCompactHeight396
- Assertion scope: A/B 相邻同列同宽直显区间合并为连续矩形；C 在聚合段前后多段恢复，不因其他任务边界重复切段；人员紧凑周同样保持连续。

#### Scenario: 长任务多个聚合区间之间的直显段合并

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longTask_multipleAggregateSections_thenReturns
- Assertion scope: 长任务多个聚合区间之间的同列同宽直显段合并，真实起止、计数和跨日归属不变；只有自身进入第三列聚合或列位/宽度变化时才切断。

### Requirement: 日视图任务卡整卡使用首标签底色

#### Scenario: 带标签日卡整卡着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::日视图完整卡与紧凑卡的最外层背景都取标签底色
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::390×844 浅色：状态、起止与发起/接收层级完整
- Assertion scope: 日视图完整卡最外层 `PaperCard.color` 等于 `AppColors.light.tagTint('#AABBCC')`；同一循环也断言紧凑卡。视觉用例在真实日视图渲染带标签卡片并写出截图，不是只看左侧色条或标签 chip。

#### Scenario: 无标签日卡保持中性回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::日视图完整卡与紧凑卡的最外层背景都取标签底色
- Assertion scope: 无标签任务的最外层 `PaperCard.color` 等于 `AppColors.light.tagTint(null)`；完整卡和紧凑卡都走同一中性回退。

### Requirement: 主视图页眉支持月周日切换

#### Scenario: 直接切换视图

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart::FieldApp 把注入的真实适配器集交给生产路由页面
- Assertion scope: 点页眉 `calendar-mode-week` 后页面切为 `CalendarWeekView` 并保留同一日历 State；当前模式标示与其他模式方向的切换未被断言。

### Requirement: 任务长按拖动发起日期变更

#### Scenario: 跨日任务拖动

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_move_integration_test.dart::从月历拖动打开预填表单并提交
  - [X] pandora_actions/test/field/calendar/calendar_task_move_test.dart::拖到被任务条覆盖的日期仍按释放列定位
- Assertion scope: 拖到另一日期释放后按释放列设置开始日并打开预填变更表单，被任务条覆盖的日期也按释放列而非遮挡层定位。

### Requirement: 月视图静默更新任务

#### Scenario: 分页读取途中离开月视图

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_inflight_cancel_test.dart::月刷新第一页返回前切到周视图，不再请求下一页
  - [X] pandora_actions/test/field/calendar/calendar_inflight_cancel_test.dart::月刷新第一页返回前退到后台，不再请求下一页
- Assertion scope: 第一页在途时切到周视图或退到后台，返回后不再请求下一页，也不回写旧结果。

#### Scenario: 切换到周视图

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::切到周视图后停止轮询
- Assertion scope: 切到周视图或日视图后月视图计时立即停止，不再发起月视图轮询读取。

#### Scenario: 页面不可见或退到后台

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::页面不可见时不启动轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::被详情遮挡时切后台再恢复，不重启月视图轮询
  - [X] pandora_actions/test/field/calendar/calendar_controller_test.dart::不可见时不发起读取，重新可见时才读取
- Assertion scope: 页面被路由遮挡或应用进入后台时计时停止；恢复可见且仍处于月视图时重新计时（被详情遮挡恢复不重启，属于遮挡语义）。

#### Scenario: 应用在后台首次构建月视图

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::应用在后台时首次构建不发起读取
- Assertion scope: 应用已在后台时月视图首次构建不发首次读取；回前台且页面可见后才读取。

#### Scenario: 刷新失败不打断阅读

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::轮询和返回月视图读取期间保留已有任务
  - [X] pandora_actions/test/field/calendar/calendar_period_animation_test.dart::跨入读取失败的月份：失败态可见且重试后恢复
  - [ ] 覆盖缺口：没有用例直接断言「定时刷新请求失败」这一路径（在途读取保留已有任务覆盖了在途竞争，月份读取失败覆盖了进入失败月份），定时失败回包到达后的呈现未单列。
- Assertion scope: 在途轮询与重新进入不丢失已有任务；失败月份呈现失败态并有数据区重试；定时刷新失败的直接断言缺失。

### Requirement: 视图页眉图标动作显示底部小字

#### Scenario: 页眉动作保留可见小字

- Test/check:
  - [X] pandora_actions/lib/core/ui/paper_icon_button.dart:95-120（源码人工复核，非自动化断言）：图标动作渲染底部小字并按 `AppDims.iconLabelMaxScale` 钳制放大
  - [X] pandora_actions/lib/field/features/calendar/calendar_compact_action.dart:55-70（源码人工复核，非自动化断言）：日历页眉紧凑动作同样带底部小字
  - [ ] 覆盖缺口：没有针对日历页眉逐个动作「各有简短底部小字」的页面级断言；同类行为仅首页铃铛有用例（48 紧凑尺寸最大字号不溢出）。
- Assertion scope: 组件实现按源码人工复核带底部小字且字号放大受钳制；日历页眉动作小字的自动化断言缺失。

#### Scenario: 窄屏动作行保持小字

- Test/check:
  - [ ] 覆盖缺口：没有 360 宽或系统字号放大下「页眉动作移到下方动作行且小字不换行、不溢出、不遮挡相邻动作」的日历用例。
- Assertion scope: 无自动化断言。检查范围为对 `calendar_compact_action.dart` 布局逻辑的人工复核，运行时行为未验证。

### Requirement: 月视图 15 秒轮询使用条件读取

#### Scenario: 定时轮询 304 保持现有内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::真实条件请求304保留月视图任务与滚动
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::定时轮询使用条件读取且无变化保留任务
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::15秒条件请求304保持任务滚动与选择
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::304不显示加载或刷新提示
- Assertion scope: 15 秒后发出带 `If-None-Match` 的请求并返回 304；任务、滚动位置、选择状态不变；模拟仓储的在途和完成状态无加载或刷新指示器。
- Coverage note: 当前页面测试经模拟仓储确认条件意图、任务和滚动位置；模拟仓储的在途和完成状态不显示加载/刷新指示器；真实条件头、模拟 HTTP 304、滚动位置和选择日期已在页面测试确认；其他错误提示仍待确认。

#### Scenario: 定时轮询 200 替换完整范围

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::条件轮询200替换月视图任务
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::200替换完整月份与分页
- Assertion scope: 模拟仓储返回 200 等效的新范围后，页面旧任务消失，两个新任务出现。
- Coverage note: 当前页面测试仅确认模拟仓储返回的两个新任务替换旧任务；真实 200 分页、total、缓存和滚动位置仍待确认。

#### Scenario: 进入返回与主动刷新仍为普通 GET

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::数据区重试发普通GET
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::进入返回不发If-None-Match
  - [X] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::下拉手势发普通GET
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::返回月视图时在途304不吞掉完整读取
  - [ ] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::下拉刷新与重试发普通GET
- Assertion scope: 页面测试断言进入、切换返回、数据区重试及刷新回调的请求不带 `If-None-Match`；重试成功后重试控件消失，刷新竞态测试确认新任务显示。
- Coverage note: 页面使用模拟 HTTP 验证下拉手势发出普通 GET、重试恢复任务及下一次条件请求；返回月视图时在途 304 不吞掉完整读取，并验证新任务和下一次 ETag。首次进入时的界面及缓存更新未单独断言。

#### Scenario: 主动完整读取播种缓存且旧 304 不回放

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET，迟到304不回放
  - [ ] pandora_actions/test/field/calendar/calendar_active_refresh_test.dart::主动刷新播种缓存
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::旧轮询304不回放覆盖主动刷新
- Assertion scope: 主动完整读取不带条件头，200 后播种同一查询缓存；旧轮询 304 迟到时按代次丢弃；下一次定时轮询 304 复用主动刷新后的数据与 ETag。
- Coverage note: 页面刷新回调与模拟 HTTP 链路已验证新任务不被迟到 304 覆盖；单独的实际下拉手势测试确认发出普通 GET。

#### Scenario: 同一查询主动刷新不被轮询合并吞掉

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::页面主动刷新不被在途304覆盖
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET，迟到304不回放
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::主动完整刷新不被在途条件轮询合并
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::轮询在途主动刷新仍发起完整GET
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::主动刷新不被轮询合并吞掉
- Assertion scope: 同一 key 的 conditionalPoll 在途时，`LoadCoordinator` 不得直接返回旧 inFlight 吞掉 fullRefresh；旧轮询 epoch 作废，新的完整 GET 发出且不带 `If-None-Match`。
- Coverage note: 控制器及页面刷新回调经真实 BackendApi 与模拟 HTTP 验证完整 GET、旧轮询作废及新 ETag；返回月视图在途竞态及实际下拉手势分别有页面测试，首次进入时的在途竞态未单独断言。

#### Scenario: 全部 304 与混合 200/304 分页

- Test/check:
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::条件轮询无变化保留对象且不通知
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::真实条件请求304保留月视图任务与滚动
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::304不显示加载或刷新提示
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::混合 304 与 200 分页组成完整范围
  - [ ] pandora_actions/test/core/ui/load_coordinator_test.dart::LoadNoChange保留原data与ready相位
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::全部304保留原范围且无loading刷新
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::混合200304组成完整范围
- Assertion scope: 协调器的 `LoadNoChange` 保留原对象与 ready 相位且不通知重建；单页模拟 HTTP 304 的页面保留任务、滚动与选择，模拟仓储用例断言无加载或刷新指示；仓储与控制器的混合分页结果保留缓存页并加入新数据。
- Coverage note: 已确认用例覆盖协调器无变化和仓储混合分页的部分行为；仓储和控制器层已断言混合结果中的缓存页完整保留；单页全 304 的页面选择与加载状态已有测试；多页全 304 的页面选择与加载状态及页面层混合分页仍待确认。

#### Scenario: 部分分页更新后读取失败并恢复

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::真实条件缓存部分分页失败后全304恢复完整范围
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::部分分页已更新但后页失败，随后全304仍发布完整范围
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::达到超时即失败，随后响应不改写页面
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::范围超时后旧轮次停止分页且重试发布缓存
- Assertion scope: 后页失败时不发布部分范围；后续全部 304 仍从缓存组合并发布之前未发布的变化。超时回调标记范围需发布、作废旧轮次，迟到请求不能继续分页或覆盖新范围。
- Coverage note: 页面测试使用模拟仓储；控制器集成测试经真实条件缓存和 HTTP 304 验证多页重组与保留。

#### Scenario: 非静默失败后条件读取恢复

- Test/check:
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::非静默失败后的304通知恢复，但不替换原数据
  - [X] pandora_actions/test/core/ui/load_coordinator_test.dart::条件轮询无变化保留对象且不通知
- Assertion scope: 原范围对象保持不变，失败相位恢复 ready 时通知一次；已经 ready 的全 304 不通知重建。

#### Scenario: 401 或 403 停止定时器

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401清缓存并停止日历轮询，同时保持会话语义
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::403清缓存并停止日历轮询，同时保持会话语义
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401条件请求失败后页面停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::403条件请求失败后页面停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::拒绝访问后停止轮询
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401403经CalendarFailure停止计时
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::401停止计时并清缓存
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::403停止计时保持登录
- Assertion scope: 401/403 经 `CalendarFailure(kind: denied)` 传到控制器，`pollingStopped` 置位并通知页面取消 15 秒计时；401 触发既有会话失效，403 保持登录；缓存清空，重新读取不使用旧 ETag。
- Coverage note: 页面测试经真实 BackendApi 与模拟 HTTP 验证停轮询；控制器链路另外验证缓存清理、会话回调和重新读取不带旧 ETag，页面层单一完整链路仍待确认。

#### Scenario: TLS 或网络失败保留内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::连接失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::超时失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::TLS失败保留任务与滚动位置
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::退避期间主动完整刷新不受阻且成功后重置计时
  - [ ] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::TLS超时保留内容与会话
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::网络失败退避并在成功后恢复
- Assertion scope: 页面用例用真实会话控制器及模拟传输验证 TLS、连接失败及超时时任务、滚动位置和登录状态保留，无错误对话框或指定错误提示，恢复后继续带 ETag；模拟超时用例验证退避间隔 30、60、120 秒并封顶，主动刷新不受阻且成功后恢复 15 秒。
- Coverage note: 以上页面链路使用模拟鉴权仓储及传输，并未验证真实网络或服务端会话；其他未确认用例仍保留。

#### Scenario: 计时与停启规则不变

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::切到日视图后停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::月视图可见时每 15 秒静默刷新一次
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::切到周视图后停止轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::页面不可见时不启动轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::被详情遮挡时切后台再恢复，不重启月视图轮询
  - [X] pandora_actions/test/field/calendar/calendar_month_polling_test.dart::应用在后台时首次构建不发起读取
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::耗时成功后从完成时刻重新计时
  - [X] pandora_actions/test/field/calendar/calendar_conditional_polling_test.dart::网络失败退避并在成功后恢复
- Assertion scope: 既有用例断言月视图可见时 15 秒触发一次仓库读取、切周视图/不可见/后台/被详情遮挡时停止计时、恢复月视图后重新计时；不涉及 HTTP 头或缓存。新增测试以受控耗时请求及虚拟时钟断言成功完成前不重叠，完成后未满 15 秒不读取、满 15 秒读取；网络失败退避测试覆盖失败例外和恢复。
- Coverage note: 日、周视图切换停止计时均已有断言；这些是计时与可见性回归；条件请求头、304/200、缓存代次和主动刷新竞态由本变更拟建日历/客户端用例覆盖。
