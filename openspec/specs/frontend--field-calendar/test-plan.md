# frontend--field-calendar Test Plan

Spec: [spec.md](spec.md)









## Current Mapping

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

### Requirement: 视图页眉提供人员查找入口

#### Scenario: 从视图查找人员后返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::人员视图拒绝访问不显示目标数据且返回仍保留查找层级
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 月、周、日页眉均打开共享 `PeopleLookupPage` 并注入同一只读 repository/当前会话；点击人员行进入对应 `FieldPersonCalendarPage`，personId、会话与依赖正确；从目标页返回保留部门层级与搜索词，退出查找保留原日期和视图；logout 关闭查找页、清空旧行并 invalidate repository。拒绝概览时显示“没有访问权限”，资料卡、目标日历与日志标记均不出现，返回仍保留人员查找层级。“唯一入口”由日志页用例的否定断言保证：日志页眉没有人员查找按钮。
- Coverage note: 未直接断言查找列表滚动位置，也未单独覆盖 A→B 换账号；测试没有可触发“人员维护/选择提交”的写入口，因此该否定行为只有路径层面保障。拒绝路径在当前 main spec 中无独立 scenario，归入本 requirement 的服务端权限约束。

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
  - [ ] pandora_actions/test/field/calendar/calendar_approval_transition_test.dart::approvalTransitionRefreshesCalendarVisibility — 计划中，文件尚未创建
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
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_aggregateBlock_hidesAggregatedTaskNames — 计划中，文件尚未创建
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
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_partialTwoTasks_keepHalfWidthOutsideIntersection — 计划中，文件尚未创建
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
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_allDayWithTwoAfternoonOverlaps_showTwoColumns — 计划中，文件尚未创建
- Assertion scope: 完整全天任务只进顶部全天区，不进入下方泳道或 `+n`；零时长标记不增加计数；现有用例没有断言下午 A/B 形成两列。
- Coverage note: 当前主规格写「单行横条容量（另有一行 `+N` 计数）」，测试断言 `allDayLaneCount=1`，与之一致。另有缺口：现有用例只断言 `overlapBlocks` 为空和零时长 marker 的 `columnCount == 1`，没有断言下午两条普通任务按峰值 2 两列直显；计划中的用例尚未创建。

### Requirement: 聚合块与相邻任务条的连续适配

#### Scenario: 聚合块与相邻块连续贴合

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_thirdColumnAdjacentSegments_stayContiguous — 计划中，文件尚未创建
- Assertion scope: 前两列 A/B 与第三列 `+4` 水平等宽，三列边界不互相覆盖；该用例只有一个 `+4` 块，没有 C 在 `09:30–10:00`、`10:30–11:00` 的相邻第三列任务块。
- Coverage note: 现有用例证明水平等宽，不证明 delta 场景要求的三个第三列段纵向贴合；计划中的相邻第三列用例尚未创建，故保持未勾选。

#### Scenario: 窄屏色标仍可辨认

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_eightTasks_showPlus8_withEightColorTabs
- Assertion scope: 窄列下八个标签色标仍可见，`+8` 可读，色标不挤占计数；色标不是唯一信息，读屏仍可取得任务数与浮窗入口。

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

### Requirement: 同日重叠按真实半开边界分段

#### Scenario: 部分重叠只按交集并排

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_partialTwoTasks_renderTwoColumns_withoutPlusN — 计划中，文件尚未创建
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
