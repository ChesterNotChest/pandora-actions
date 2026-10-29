# frontend--field-calendar 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与测试 nodeid；本轮映射修正未重跑测试，执行结果见下文历史记录。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

> 个人十大任务入口迁移相关两行只做源码映射核对，未在本轮重跑；「已覆盖」不表示执行通过。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 视图呈现的内容为任务 | 某日的日视图内容 | 部分覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::只包含归属所选日期的任务，不含其它日期任务 | 断言任务卡只含所选日期；未单独断言日志不混入。 |
| 视图呈现的内容为任务 | 只出现我参与且已通过的任务 | 部分覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::服务端日期交集与按需分页：日粒度归一、offset 非对齐、total/last 判末页（每页都经 `expectViewFilters`）<br>[TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations | 前端请求契约与后端服务过滤分层验证；没有真实后端 + 页面端到端。 |
| 视图呈现的内容为任务 | 自己创建且自己也被关联 | 部分覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | 服务层与 SQLite 实际执行包含本人创建且关联的任务；calendar_api_test.dart 验证客户端保留该任务。页面没有单独构造该夹具。 |
| 视图呈现的内容为任务 | 审批通过后进入视图 | 未覆盖 | — | 没有“审核通过→刷新视图出现”的跨层用例；审核状态转换与视图过滤分别有测试。 |
| 视图呈现的内容为任务 | 全部被过滤时保持空态 | 部分覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::该日没有任务时呈现空状态，不用其它日期任务或占位条目填充 | 只覆盖日视图；月/周空态未在本轮新增断言。 |
| 横向滑动翻阅相邻日期范围 | 三种视图按各自粒度翻阅 | 已覆盖 | [calendar_period_swipe_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_swipe_test.dart)::左右滑动翻月、翻周、翻日，保持层级并更新日期查询 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 横向滑动翻阅相邻日期范围 | 翻日跨周及快速连续翻阅 | 已覆盖 | [calendar_period_swipe_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_swipe_test.dart)::快速翻日清除旧日任务与分页，迟到响应不能覆盖当前日期 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 横向滑动翻阅相邻日期范围 | 文字上横拖达到阈值仍翻页 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::periodSwipe_taskTextReachesThreshold_flips | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 横向滑动翻阅相邻日期范围 | 短横拖与纵向手势不翻页 | 已覆盖 | [calendar_period_swipe_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_swipe_test.dart)::短横拖和纵向下拉不翻月，纵向刷新仍可用 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 加载或失败状态随页运动 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::新月份读取中也能看到页面滑入，数据到达后就地更新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 快速连续与中途离开 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::快速连续左滑三次仍逐次前进，落位后不残留中间页 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 纵向与标题手势不误翻 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::periodFlip_taskTextShortDrag_andVertical_doNotFlip | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 标题手势达到阈值仍翻页 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::periodSwipe_taskTextReachesThreshold_flips | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 三个任务行以内 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::三条以内显示任务行且没有 `+n` 提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 超过三个任务行 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条，并以 +2 提示未显示的条数 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | `+n` 进入所在周 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::点击日期格、`+n` 提示与任务行都进入同一个周视图，任务行不直接进详情 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 查看未显示任务 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::日视图可看到该日完整任务，包含月格中未显示的任务 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 计数按任务而非文字行 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::计数按任务条目：超长标题仍是一条任务行 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 长标题静态可读路径 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::monthBar_longTitle_staticEllipsis | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 跨天条不重复计数 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::跨天条与当天任务共同占用覆盖数，隐藏计数不重复 | 布局层直接断言隐藏计数为 1；跨天条只计一次。 |
| 月周任务条仅显示任务名称 | 月周名称与日状态 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::任务块使用低饱和半透明浅色矩形且无边框圆角<br>[calendar_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_visual_test.dart)::状态、起止与发起/接收层级完整 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月周任务条仅显示任务名称 | 周时间块不省略状态语义 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_showsNameOnly_statusInSemantics | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 参考图只限定周视图主体结构 | 采用主体结构而不照搬内容 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_referenceStructure_noChrome | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 参考图只限定周视图主体结构 | 全天区按真实整日覆盖派生 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 周的范围 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_sevenColumns_mondayToSunday_headerRange | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 跨月或跨年 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_crossMonthAndYear_keepsSevenDays | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 窄屏七列日期可读 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_narrowScale_keepsSevenColumnsReadable | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 日期轴与全天区固定而泳道滚动 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_fixedDateAxis_whileTimelineScrolls<br>::weekGrid_allDayBand_staysFixedWhileTimelineScrolls | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 七列与小时刻度同时成立 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_rendersSevenColumnsAndHourRuler<br>[calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_compactHourLabels_leaveWidthToDateColumns | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 紧凑小时刻度为日期列让宽 | 已覆盖 | [calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_compactHourLabels_leaveWidthToDateColumns<br>::weekReference_fullWidthSevenColumns_360And390 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 时间轴不画满横向小时格线 | 已覆盖 | [calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_noHourGridLines_leaveCleanSwimlanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 空周仍保留泳道与刻度 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_emptyWeek_keepsGrid | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 纵向滚动不翻周 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_verticalScrollDoesNotChangeWeek | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 小时泳道高度为 36dp | 已覆盖 | [calendar_week_overlap_markers_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart)::外观参数：小时跨度 36，泳道与全天标题字号 12 | 当前为 36dp/h、12sp；最终验证见下方 PR #37 审阅收尾。 |
| 周视图以固定全天区承载连续整日片段 | 首末不足整日与中间整日互斥分区 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 连续整日跨列连接 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_connectsConsecutiveDaysIntoOneBar<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 两行容量在后续日期恢复 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable<br>[calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_capture_allDayCapacityRecovery | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 隐藏日期断开横条且恢复后仍可点击 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_hiddenCountsRespectTwoRowCapPerDay<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 同日超过两行按日计数 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_twoRowsShowPerDayHiddenCount | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 全天区与 +N 不随泳道滚动 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_staysFixedWhileTimelineScrolls<br>::weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 无整日片段不占高 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_withoutFullDay_hasNoAllDayBand | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | UTC 时刻按业务日判断整日覆盖 | 已覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::calendarApi_utcFullDaysUseBusinessDayAllDayPartition | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 默认定位到 07:00 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_defaultsTo0700_whenRangeIsSufficient | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 更早任务进入初始视口 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_usesVisibleSegment | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 跨周任务按本周裁剪后的片段定位 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_clipsCrossWeekTask | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 只有全天片段时不改变初始位置 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_ignoredByInitialScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 按分钟定位任务 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_positionsByBusinessMinute | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | 已覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::calendarApi_keepsBusinessWallClockMinutes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 深夜任务仍可定位 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_splitsLateNightSegment | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 缺失时刻如实失败 | 已覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::calendarApi_missingTimeFailsWithoutPlaceholder | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 周任务块为无边框浅色矩形 | 已覆盖 | [calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_weekBlockIsPlainRectangularFill<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_usesLowSaturationTint | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_wrapsNameWithinBlockBounds | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_wrapDoesNotMoveTimeGeometry | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务名称按块内高度换行 | 续接提示不占名称列 | 已覆盖 | [calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_continuationMarkDoesNotConsumeNameWidth | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 两日任务分段 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_splitsCrossDayAtBusinessMidnight | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 跨多日的首末边界留泳道、中间整日到顶部 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 周边界续接 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_clipsToWeekAndMarksContinuation | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 结束于午夜不进入次日 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_endAtMidnight_hasNoNextDaySegment | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 零时长任务可见 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_zeroDurationMarkerStaysAtStart | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 月条长名称保持不动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_monthBarStaysStatic | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 周时间块长名称保持不动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 日卡名称最多两行 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_dayCardMaxTwoLines | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 完整名称可由语义与详情取得 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_fullTitleInSemanticsAndDetail | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 授权任务总表入口 | 从任一日历层级查看全部任务 | 部分覆盖 | [field_page_slots_api_injection_test.dart](../../../pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart)::FieldApp 把注入的真实适配器集交给生产路由页面<br>[field_header_followup_v2_visual_test.dart](../../../pandora_actions/test/field/followup/field_header_followup_v2_visual_test.dart)::周视图 360x800-scale-1.3-light：完整周范围在实际 PageHeader，不占正文日期栏 | 月视图已走真实 FieldApp 路由进入总表、返回并断言日历 State 保留；周视图页眉入口存在，且窄屏动作行不再挤压完整周范围。日视图入口与周/日点击进入总表尚未端到端覆盖。 |
| 视图页眉提供个人十大任务入口 | 从视图页眉进入个人十大任务面 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::从视图页眉进入后底部仍选视图，地址是视图栏子路由<br>[field_page_router_test.dart](../../../pandora_actions/test/field/navigation/field_page_router_test.dart)::个人十大任务已接真实页面：视图栏子路由、底部仍选视图 | 生产路由断言点击视图页眉入口后呈现个人十大任务、底部选中视图、地址为 `/calendar/personal-top-tasks`；日历页保活为同一个 State。入口与新建/授权任务总表并列及窄屏/放大字号可达未单独断言；现有窄屏页眉视觉测试只覆盖周范围不截断。 |
| 视图页眉提供个人十大任务入口 | 日志页眉不再提供同一入口 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::日志页眉不含个人十大任务入口<br>[field_page_router_test.dart](../../../pandora_actions/test/field/navigation/field_page_router_test.dart)::「个人十大任务」入口只在视图页眉，日志页眉不再提供 | 日志页眉不显示该入口；视图页眉保留入口。 |

| 月视图跨天任务连续连接 | 同周连续跨天 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::同一周跨天任务只生成一根连续条，不按天拆成多个 pill<br>::跨月任务在月末格里连续，月末后在次月网格续接<br>::跨年任务在 12 月网格尾部与次年 1 月网格头部分别续接<br>::闰年 2 月含 29 日，跨到 3 月的条在最后一周连续 | 新增边界用例断言 weekIndex、起止列、续接方向与闰年天数；纯布局层。 |
| 月视图跨天任务连续连接 | 跨周与可见上限 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::跨周任务在周边界分成两根条，并标注续接方向<br>::恰好四周的 2 月网格不补相邻月份日期格，跨天条仍落在最后一周<br>::同日四条覆盖时只显示三行，第四条只记为省略号 | 新增 4 周月与每日三条上限边界；未覆盖 6 周网格。 |
| 月格最多三个任务行并可进入所在周 | 超过三个任务行 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::同日四条覆盖时只显示三行，第四条只记为省略号<br>[field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条与省略号提示，且不写 +n 计数 | 四条只显示三行并隐藏 1 条；页面级 5 条由既有用例覆盖。 |
| 月周日三级视图与逐级返回 | 点击日期或剩余省略号 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::点击相邻月份的日期格也进入该日期所在周 | 相邻月份日期格点击后进入该日期所在周；页面级断言周头与周视图结构。 |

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

## 2026-10-24 月视图改纵向卡扣翻月

- `calendar_period_swipe_test.dart::上下滑动翻月、左右滑动翻周与翻日，保持层级并更新日期查询`：月视图纵向翻月、周与日仍横向。
- `calendar_period_swipe_test.dart::连续上滑跨年继续翻月，没有可翻阅上限`：连续 4 次上滑从 2026-09 到 2027-01，查询范围随月份更新。
- `calendar_period_swipe_test.dart::短纵向拖动回弹不翻月，横向滑动也不翻月`：未达阈值回弹，横向手势不再翻月。
- `calendar_period_animation_test.dart`：上/下滑中间帧分别断言旧页向上/向下、新页自下方/上方进入，页眉矩形不变；`calendar_period_release_continuity_test.dart` 断言跟手续接与减少动画的纵向落位。
- 运行：`flutter test test/field/calendar` → 256 通过、0 失败。6 周月格内滚动用例（`calendar_visual_test.dart` 360×800 1.3）保持通过；格内可滚动时纵向手势先给格内（见 QUESTIONS `feat-u-shall-not-DELETE-2`）。

## Current Mapping

### Requirement: 视图页眉提供人员查找入口

#### Scenario: 从视图查找人员后返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::人员视图拒绝访问不显示目标数据且返回仍保留查找层级
- Assertion scope: 月、周、日页眉均打开共享 `PeopleLookupPage` 并注入同一只读 repository/当前会话；点击人员行进入对应 `FieldPersonCalendarPage`，personId、会话与依赖正确；从目标页返回保留部门层级与搜索词，退出查找保留原日期和视图；logout 关闭查找页、清空旧行并 invalidate repository。拒绝概览时显示“没有访问权限”，资料卡、目标日历与日志标记均不出现，返回仍保留人员查找层级。
- Coverage note: 未直接断言查找列表滚动位置，也未单独覆盖 A→B 换账号；测试没有可触发“人员维护/选择提交”的写入口，因此该否定行为只有路径层面保障。拒绝路径在当前 main spec 中无独立 scenario，归入本 requirement 的服务端权限约束。
