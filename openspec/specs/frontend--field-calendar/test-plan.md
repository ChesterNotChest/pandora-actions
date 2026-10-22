# frontend--field-calendar 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 视图呈现的内容为任务 | 某日的日视图内容 | 部分覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::只包含归属所选日期的任务，不含其它日期任务 | 断言任务卡只含所选日期；未单独断言日志不混入。 |
| 视图呈现的内容为任务 | 只出现我参与且已通过的任务 | 部分覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::服务端日期交集与按需分页：日粒度归一、offset 非对齐、total/last 判末页（每页都经 `expectViewFilters`）<br>[TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations | 前端请求契约与后端服务过滤分层验证；没有真实后端 + 页面端到端。 |
| 视图呈现的内容为任务 | 自己创建且自己也被关联 | 部分覆盖 | [TaskServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskServiceTest.java)::associatedOnlyKeepsMyApprovedAssociations<br>[TaskSearchSqliteTest.java](../../../pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java)::associatedOnlyFiltersCreatorStatusAndDisabledRelations | 服务层与 SQLite 实际执行排除创建者；页面没有单独构造该夹具。 |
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
| 月格最多三个任务行并可进入所在周 | 三个任务行以内 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::三条以内显示任务行且没有省略号提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 超过三个任务行 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条与省略号提示，且不写 +n 计数 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 省略号进入所在周 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::点击日期格、省略号与任务行都进入同一个周视图，任务行不直接进详情 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 查看未显示任务 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::日视图可看到该日完整任务，包含月格中未显示的任务 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 计数按任务而非文字行 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::计数按任务条目：超长标题仍是一条任务行 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 长标题静态可读路径 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::monthBar_longTitle_staticEllipsis | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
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
| 周视图使用七列日期泳道与二十四小时时间轴 | 小时泳道高度按可读性增大 | 已覆盖 | [calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_hourLaneHeight_matchesReference | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 首末不足整日与中间整日互斥分区 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 连续整日跨列连接 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_connectsConsecutiveDaysIntoOneBar<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 两行容量在后续日期恢复 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable<br>[calendar_week_reference_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart)::weekReference_capture_allDayCapacityRecovery | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 隐藏日期断开横条且恢复后仍可点击 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_allDay_hiddenCountsRespectTwoRowCapPerDay<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 同日超过两行按日计数 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_twoRowsShowPerDayHiddenCount | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 全天区与 +N 不随泳道滚动 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_allDayBand_staysFixedWhileTimelineScrolls<br>::weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | 无整日片段不占高 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_withoutFullDay_hasNoAllDayBand | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图以固定全天区承载连续整日片段 | UTC 时刻按业务日判断整日覆盖 | 已覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::calendarApi_utcFullDaysUseBusinessDayAllDayPartition | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 默认定位到 07:00 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_defaultsTo0700 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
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
| 同日重叠任务并排显示 | 两个重叠任务并排 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_overlapsSideBySide | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 同日重叠任务并排显示 | 端点相接不并排 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 同日重叠任务并排显示 | 三个重叠任务等分宽度 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_threeOverlapsEqualWidth | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 短任务与零时长最小可操作矩形 | 短任务提升高度仍不覆盖 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_minimumHitRect_staysSideBySide | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 短任务与零时长最小可操作矩形 | 一分钟端点相接仍按最终矩形并排 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_oneMinuteEndpoints_collideSideBySide | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 短任务与零时长最小可操作矩形 | 日终短任务留在画布内 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_dayEndMinimumRect_clipsToCanvas | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 月条长名称保持不动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_monthBarStaysStatic | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 周时间块长名称保持不动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 日卡名称最多两行 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_dayCardMaxTwoLines | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 完整名称可由语义与详情取得 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_fullTitleInSemanticsAndDetail | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 授权任务总表入口 | 从任一日历层级查看全部任务 | 部分覆盖 | [field_page_slots_api_injection_test.dart](../../../pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart)::FieldApp 把注入的真实适配器集交给生产路由页面<br>[field_header_followup_v2_visual_test.dart](../../../pandora_actions/test/field/followup/field_header_followup_v2_visual_test.dart)::周视图 360x800-scale-1.3-light：完整周范围在实际 PageHeader，不占正文日期栏 | 月视图已走真实 FieldApp 路由进入总表、返回并断言日历 State 保留；周视图页眉入口存在，且窄屏动作行不再挤压完整周范围。日视图入口与周/日点击进入总表尚未端到端覆盖。 |

| 月视图跨天任务连续连接 | 同周连续跨天 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::同一周跨天任务只生成一根连续条，不按天拆成多个 pill<br>::跨月任务在月末格里连续，月末后在次月网格续接<br>::跨年任务在 12 月网格尾部与次年 1 月网格头部分别续接<br>::闰年 2 月含 29 日，跨到 3 月的条在最后一周连续 | 新增边界用例断言 weekIndex、起止列、续接方向与闰年天数；纯布局层。 |
| 月视图跨天任务连续连接 | 跨周与可见上限 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::跨周任务在周边界分成两根条，并标注续接方向<br>::恰好四周的 2 月网格不补相邻月份日期格，跨天条仍落在最后一周<br>::同日四条覆盖时只显示三行，第四条只记为省略号 | 新增 4 周月与每日三条上限边界；未覆盖 6 周网格。 |
| 月格最多三个任务行并可进入所在周 | 超过三个任务行 | 已覆盖 | [calendar_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_layout_test.dart)::同日四条覆盖时只显示三行，第四条只记为省略号<br>[field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条与省略号提示，且不写 +n 计数 | 四条只显示三行并隐藏 1 条；页面级 5 条由既有用例覆盖。 |
| 月周日三级视图与逐级返回 | 点击日期或剩余省略号 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::点击相邻月份的日期格也进入该日期所在周 | 相邻月份日期格点击后进入该日期所在周；页面级断言周头与周视图结构。 |

## 最近验证

### 2026-10-23 合并后定向验证（PR #35 × dev）

- 时间：2026-10-23 02:22 +08:00（本地定向，非全量）。
- 版本：合并 `origin/dev@c849f803` 后的工作树；提交后见本分支 merge commit。
- 主 spec SHA256：`3F744FC90ED0601F884A932F578745529C1CE5E1A0626069B331446D10FA0037`。
- 运行：合并后执行 `flutter test --no-pub test/field/calendar test/api_field/calendar_api_test.dart test/field/journal test/field/navigation/field_journal_face_header_test.dart test/field/annotations test/api_field/journal_api_test.dart test/api_field/annotation_api_test.dart`；结果 454 通过、0 失败、0 跳过。日志：`.cache/integrate-pr32-pr35-20261023/view-frontend-targeted.log`。
- 覆盖：本次运行覆盖本文件既有月视图边界与 `calendar_api_test` 每次任务列表请求的 `status=IN_PROGRESS,CLOSED` + `associatedOnly=true` 断言；dev #31 的授权任务总表入口断言保留在本台账下方既有记录，本批未重跑。
- 限制：真实后端 + 页面端到端、审批通过后刷新出现、月/周空态仍未覆盖；后端 MySQL 未在本轮本地运行。

### 2026-10-23 第五轮：PR #35 视图过滤与月视图边界复核

- 时间：2026-10-23 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`8BA1084939F73240BE8F522D09561601E4225DE31127D27B38D6FB6EDD26E042`。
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
- 主 spec SHA256：`779214c3fe10b65bd70e868c40c00cc96a5f8b4b527fcaeb951b6b4792b47b30`。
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
- 主 spec SHA256：`a68443cb0307e851e26a8e1e3e9c7ba0fb1eeeead8a00b025000fada131d7a4a`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。

## 父代理最终回归（2026-10-22）

本轮最终工作树统一执行 `flutter test --no-pub -r expanded`：2350 通过、0 失败、0 跳过；`flutter analyze --no-pub`：No issues found。此结果包含上述场景及既有保护；前文的局部运行范围保留作为实施记录。
