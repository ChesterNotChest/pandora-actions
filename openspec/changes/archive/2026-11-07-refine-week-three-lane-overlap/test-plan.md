# Test Plan

<!-- Mapping only, not execution. [X] means the existing test was read and its declared
     assertions match; [ ] means unconfirmed or no adequate evidence. The REMOVED requirements
     `同日重叠任务按真实边界分段` and `重叠聚合计数与不吞并` have no scenarios and are
     intentionally omitted. -->

## frontend--field-calendar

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
- Assertion scope: UTC 时刻进入 `CalendarTask` 后保留业务时区墙钟分钟，不重复偏移。

#### Scenario: 深夜任务仍可定位

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart::weekGrid_splitsLateNightSegment
- Assertion scope: 跨业务午夜的深夜片段按日切分并在对应日期列保留真实分钟位置。

#### Scenario: 缺失时刻如实失败

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::calendarApi_missingTimeFailsWithoutPlaceholder
- Assertion scope: 缺失时间字段时读取失败，不用 00:00 或占位任务伪造成功。

#### Scenario: 普通块进详情而聚合块进浮窗

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::点任务项进入完整详情（周视图与日视图一致）
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_popover_listsAllFourIncludingDirectTasks
- Assertion scope: 普通任务块点击进入既有详情；第三列聚合块点击打开浮窗，不直接进入某一条任务详情。

### Requirement: 周视图任务名称按块内高度换行

#### Scenario: 周块名称按可用高度自然换行

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_wrapsNameWithinBlockBounds
- Assertion scope: 名称在块内可用宽度/高度内自然换行，不横向溢出，不自动滚动。

#### Scenario: 块高不足不改时间坐标

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart::weekGrid_wrapDoesNotMoveTimeGeometry
- Assertion scope: 换行前后块顶/底时间坐标不变，文字布局不改变任务几何。

#### Scenario: 续接提示不占名称列

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart::weekReference_continuationMarkDoesNotConsumeNameWidth
- Assertion scope: 周边界续接标记使用独立空间，不挤占任务名称的可用宽度。

#### Scenario: 聚合块不显示单条任务名

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_aggregateBlock_hidesAggregatedTaskNames — 计划中，文件尚未创建
- Assertion scope: 第三列聚合块显示 `+4` 等总数，C/D 不绘制普通任务块；该用例没有在 `+4` 子树内查找被聚合任务名。
- Coverage note: 现有用例证明 C/D 不渲染独立任务块，但没有断言聚合块内部不出现 C/D 名称；计划中的 `weekThreeLane_aggregateBlock_hidesAggregatedTaskNames` 尚未创建，故保持未勾选。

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
- Assertion scope: 短任务提升后的命中矩形和零时长标记不增加 `+n`；真实起止与零时长语义保留。

#### Scenario: 全天任务不参与泳道聚合

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_allDay_doesNotIncreaseIntervalCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_allDayAndZeroDuration_doNotIncreaseCount
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_allDayWithTwoAfternoonOverlaps_showTwoColumns — 计划中，文件尚未创建
- Assertion scope: 完整全天任务只进顶部全天区，不进入下方泳道或 `+n`；零时长标记不增加计数；现有用例没有断言下午 A/B 形成两列。
- Coverage note: 当前 delta 与主规格写“单行横条容量（另有一行 `+N` 计数）”；测试断言 `allDayLaneCount=1`，即一条横条加一行计数，与之一致。另有缺口：现有用例只断言 `overlapBlocks` 为空和零时长 marker 的 `columnCount == 1`，没有断言下午两条普通任务按峰值 2 两列直显；计划中的用例尚未创建。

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
- Assertion scope: 窄列下八个标签色标仍可见，`+8` 可读，色标不挤占计数。

### Requirement: 重叠段浮窗锚定与尺寸

#### Scenario: 浮窗锚定且不遮挡所点聚合块

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_popover_listsAllFourIncludingDirectTasks
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::点击浮窗外关闭并回到周视图，不误进日视图
- Assertion scope: 浮窗锚定到所点聚合块且不遮住该块，位置限制在安全区内；关闭用例断言点浮窗外关闭后回到原周泳道，不误进日视图。

#### Scenario: 窄屏与大字号边界不溢出

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_narrowScale_staysInSafeArea
- Assertion scope: 窄屏与大字号下浮窗保持在安全区内，内容可滚动，不溢出屏幕。

### Requirement: 重叠段浮窗任务清单

#### Scenario: 打开浮窗列出此段确切任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_popover_listsAllFourIncludingDirectTasks
- Assertion scope: 浮窗列出该段全部活动任务，包括前两列已直显任务，不按 `+n` 隐藏数少列。
- Coverage note: 用例确认 A/B/C 标题与 A/B/C/D 条目 key，但不单独断言 D 的标题或每行真实起止；跨段用例覆盖 A 的真实起止和长标题换行，两行组合才能覆盖“完整标题/真实起止”的大部分要求。

#### Scenario: 跨多个聚合段的任务保持真实起止与顺序

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle
- Assertion scope: 跨多个聚合段的任务每行显示真实完整起止，按查询顺序去重，长标题换行不改变顺序。

#### Scenario: 段外任务不进入浮窗

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_excludesOutsideTasks
- Assertion scope: 不属于该聚合段的任务不进入浮窗，段外数据不混入。

#### Scenario: 每条任务整行使用标签底色

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::overlapPopover_eachTaskRowUsesFullTagTint
- Assertion scope: 浮窗每条任务整行背景取该任务标签低饱和色，不是只有左侧色条或标签 chip。

### Requirement: 同日重叠按真实半开边界分段

#### Scenario: 部分重叠只按交集并排

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN
  - [ ] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_partialTwoTasks_renderTwoColumns_withoutPlusN — 计划中，文件尚未创建
- Assertion scope: 两条完全重叠任务各占半宽且不出现 `+n`；该夹具没有非交集段，不证明 A 的 `09:00–10:00`、`11:00–12:00` 单任务段仍保持半宽。
- Coverage note: delta 场景要求 A `09:00–12:00`、B `10:00–11:00` 的部分重叠几何；现有用例是全重叠夹具。计划中的 partial 用例尚未创建，故保持未勾选，不能把本行当作非交集几何证明。

#### Scenario: 真实端点相接不计重叠

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_endpointTouch_startsNewGroup
- Assertion scope: 09:00–10:00 与 10:00–11:00 端点相接时各为独立组，两个普通块全宽，不显示 `+n`。

### Requirement: 周视图连通组峰值决定列宽

#### Scenario: 独立单条与纯两条、纯三条组使用各自宽度

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_independentSingleGroup_usesFullWidth
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN
- Assertion scope: 单条全宽；纯两条半宽；纯三条三分之一宽，均不显示 `+n`。

#### Scenario: 连通组峰值决定列宽且组内暂时单条不扩宽

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_peakFourGroup_keepsFixedThirds_whenOnlyOneTaskRemains
- Assertion scope: 峰值 4 的组固定三列；活动数回落到 1 时保留原列位/宽度，不扩宽或换列。

### Requirement: 周视图第三列承载区间总数聚合

#### Scenario: 两条完全重叠显示两列

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN
- Assertion scope: 两条完全重叠显示两列普通块，不出现第三列 `+n`。

#### Scenario: 三条完全重叠显示三列

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN
- Assertion scope: 三条完全重叠显示三列普通块，不出现 `+n`。

#### Scenario: 四条重叠前两列直显且第三列为 +4

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_fourSimultaneous_thirdShowsPlus4_totalCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns
- Assertion scope: 前两列各直显一条，第三列显示 `+4`（区间活动总数，不是隐藏数），三列等宽。

#### Scenario: 八条重叠第三列为 +8

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_eightSimultaneous_thirdShowsPlus8_notHiddenCount
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_eightTasks_showPlus8_withEightColorTabs
- Assertion scope: 八条同时活动时第三列显示 `+8` 和八个色标，不是隐藏数 `+6`。

#### Scenario: 长任务可多个不连续聚合区间且中间恢复直显

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longTask_multipleAggregateSections_thenReturns
- Assertion scope: 长任务可先聚合、中间恢复直显、再次聚合；列位/宽度变化点与真实活动边界一致。

### Requirement: 周视图重叠列位保持连续

#### Scenario: 长任务 A/B 跨多次密度变化保持列位与宽度

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_longAB_stayContinuousInCompactHeight396
- Assertion scope: A/B 跨多次密度变化保持同 x/同 width 连续矩形；C 在聚合前后恢复；人员紧凑周复用同一列位算法。

### Requirement: 同任务相邻直显区间合并

#### Scenario: A/B 整矩形连续且 C 在聚合前后多段恢复

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart::weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_longAB_stayContinuousInCompactHeight396
- Assertion scope: A/B 相邻同列同宽直显区间合并为连续矩形；C 在聚合段前后多段恢复，不因其他任务边界重复切段。

#### Scenario: 长任务多个聚合区间之间的直显段合并

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart::weekThreeLane_longTask_multipleAggregateSections_thenReturns
- Assertion scope: 长任务多个聚合区间之间的同列同宽直显段合并，真实起止、计数和跨日归属不变。

## frontend--field-person-calendar

### Requirement: 共享日志 marker 与日周月任务布局

#### Scenario: 人员详情卡与日历布局

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::personDetailFirstWith358x396BoundedCalendarAndInternalScroll
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
- Assertion scope: 人员详情优先、日历卡 358×396 有界且内部滚动；资料卡在日历区外；月/周/日布局复用本人组件。

#### Scenario: 有日志的日期

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::savedLogDayUsesSharedMintFillAndOpensExistingFullText
- Assertion scope: 月份日号显示共享浅绿 marker，数字是独立按钮，点击打开既有全文；本用例只覆盖月视图，不切换周/日。
- Coverage note: 周/日视图的 marker 显示与日志动作没有在本用例中断言；目标页复用同一 marker widget 由“选中不叠加内环”中的 `targetUsesSharedJournalDayMarkerWidget` 覆盖，但该断言也不是周/日视图切换。

#### Scenario: 本人目标的今天日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_flow_test.dart::selfTodayJournalKeepsOriginalEditInFullTextOverviewHasNoEdit
- Assertion scope: self 目标点今天日志进入既有全文，本人今天仍有编辑入口；目标概览本身无编辑动作；历史/非本人只读。

#### Scenario: 今天无日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithoutLogHasBorderNoJournalAction
- Assertion scope: 不填充、显示今天边框；不出现日志动作，页面保持当前视图。

#### Scenario: 今天有日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::todayWithLogHasFillBorderAndTwoRealActions
- Assertion scope: 同时显示填充与边框；日志数字动作与视图导航各自有准确语义。

#### Scenario: 选中不叠加内环

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::selectedMarkerHasNoInnerRingOrClipping
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::targetUsesSharedJournalDayMarkerWidget
  - [X] pandora_actions/test/field/journal/journal_day_marker_test.dart::markerOnlyDrawsFillAndTodayBorder
- Assertion scope: 选中且有日志/今天时只显示浅绿填充/今天描边；无内环、缩放或第二圈；数字完整；目标页复用同一 marker widget。

#### Scenario: 无日志回调

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::missingJournalCallbackLeavesNoFakeButtonOrSemantics
- Assertion scope: 无全文回调时不渲染可点击日志数字，不保留“查看日志”读屏承诺；任务/视图路径保留。

#### Scenario: 草稿不冒充日志

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_marker_test.dart::draftOrFailureDoesNotFillDay
- Assertion scope: 只有草稿或日志读取失败不显示已写 marker，不把失败当未写成功。

#### Scenario: 月历任务条

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::crossDayBandsAndPlusNMatchOwnView
  - [X] pandora_actions/test/field/person_calendar/person_calendar_layout_test.dart::compactMonthCardKeeps3Lanes11TaskSize88RowAndThreeFullWeeks
  - [X] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::monthTaskBarOpensExistingDetail
- Assertion scope: 月卡 3 lane、任务字约 11px、周行约 88px、至少 3 个完整周；保留跨天/三行/`+n` 与任务条进详情。默认内滚到 selectedDay 附近没有由这些用例读取滚动偏移。
- Coverage note: 没有测试断言月卡初始滚动位置或 selectedDay 附近的偏移；`compactMonthCardKeeps3Lanes...` 只证明 lane/字号/行高/完整周数，不能替代“默认内滚”的证明。

#### Scenario: 周任务泳道与日志日轴

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekReusesOwnSwimlanesAndJournalDayAxis
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::weekDayNumberOpensJournalFullText
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_fourOverlaps_showThirdColumnPlus4_andPopoverAll
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_threeOverlaps_showThreeColumnsWithoutPlusN
- Assertion scope: 紧凑周 7 日轴、全天跨天条、真实时轴、既有三列/`+n` 算法；有日志日号优先全文，空日号进日；浮窗列全部活动任务。
- Coverage note: 旧主规格 sidecar 曾引用不存在的过期 locator；本稿使用实际存在的 `personWeek_fourOverlaps...`、`personWeek_threeOverlaps...` 与 `personWeek_longAB...`，同步后的主规格 sidecar 已按本稿替换，旧定位视为过期。

#### Scenario: 日视图今日日志区

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_day_log_test.dart::dayViewShowsSavedLogSummaryOrNotRecorded
- Assertion scope: 日视图顶部有已保存日志显示摘要/全文入口；没有日志显示真实“未记录”。
- Coverage note: 映射用例只覆盖已保存日志与空仓库，没有在日视图顶部注入草稿或日志读取失败；`draftOrFailureDoesNotFillDay` 属于月 marker/整页失败场景，不是日视图日志条。因此本行不证明“草稿/失败不冒充”的日视图行为。

#### Scenario: 日视图任务列表

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_day_log_test.dart::dayViewReusesOriginalDayTaskList
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month week day 390 png
  - [X] pandora_actions/test/field/person_calendar/big_brother_person_detail_screenshot_test.dart::person detail month 360 text130 png
- Assertion scope: 日卡 358×396；390×844/1.0 下日志摘要下方存在共享 `CalendarDayView`/`dayList` 与原日任务列表，常规 fixture 3 项可见；360×800/1.3 下卡片保持 396 高，切周/日无异常。
- Coverage note: `dayViewReusesOriginalDayTaskList` 只证明共享 `CalendarDayView`/`dayList` 结构和 1 条任务可见；两张截图只补 3 项可见与无异常。没有映射断言点击任务、权限拒绝、分页，也没有验证日列表对原权限/导航的实际委托。`person detail month 360 text130 png` 还没有断言大字号任务文字可读或卡内滚动偏移；“更大字号可卡内滚动”仍无直接断言。

#### Scenario: 目标员工的任务集合

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::targetOnlyActiveClosedAssignedAcrossLevels
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在人员详情日历 1 天查询中
- Assertion scope: 月视图 fixture 只放入 ongoing/closed 正向任务并显示其月条；人员详情请求的 `status` 包含 `TO_BE_CLOSED`，响应的待关闭任务保留 `TaskStatus.toBeClosed`。没有构造待审核、已驳回或仅创建未关联的负向夹具，也没有切换日/周/月验证排除。
- Coverage note: 该映射只证明月视图正向显示与人员详情请求状态集，不证明“待审核/已驳回/仅创建未关联不进入日/周/月”的完整排除；不能把 `targetOnlyActiveClosedAssignedAcrossLevels` 的名称当作跨视图负向断言。

#### Scenario: 业务时区边界

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_task_parity_test.dart::businessWallClockDrivesDayWeekMonthAndToday
- Assertion scope: UTC 时刻按配置业务时区换算，日/周/月范围、日归属、跨天切分、今天描边不随设备本地日改变。

#### Scenario: 任务详情权限不扩大

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::taskDetailUsesOriginalPermissionsOnly
- Assertion scope: 从月/周/日任务条或 `+n` 打开详情走原任务权限，未新增全局职位禁令。

#### Scenario: +n 简单任务列表

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_navigation_test.dart::plusNOpensSimpleTaskListNotDayOrWeekView
  - [X] pandora_actions/test/field/person_calendar/person_calendar_week_test.dart::personWeek_fourOverlaps_showThirdColumnPlus4_andPopoverAll
- Assertion scope: 月/周 `+n` 打开简单任务列表或区间浮窗，不显示日历日/周网格；列表项/浮窗项进入既有详情。

#### Scenario: 本月日志列表

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::selectedDayMonthListAndMondayStatsKeepSeparateLabels
  - [X] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::monthJournalListOpensReadOnlyFullTextAndUsesCachedSummaries
  - [X] pandora_actions/test/field/person_calendar/person_calendar_month_journal_test.dart::monthJournalListCountsUniqueSavedBusinessDatesAndDoesNotRequestNewApi
- Assertion scope: selectedDay 跨周月时资料卡月份与日志列表月份标签分离；列表从已装月份缓存读取，计数按已保存业务日期去重，不新增 API，点击进只读全文。
