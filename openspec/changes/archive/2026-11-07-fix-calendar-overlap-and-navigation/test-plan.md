# Test Plan

> 归档准备复核（2026-11-06）：本表记录当时 2479 项运行时的 `+2`/72dp 口径，其中「外观参数：小时跨度 72」等具名测试已被当前「小时跨度 36」及三列重叠测试取代。勿把本表当作当前行为或当前测试存在性的证据；归档使用 `--skip-specs`。当前事实见 [archive-review.md](archive-review.md)。

## Test Plan

| Requirement | Scenario | Test File | Test Name | 历史状态 |
|---|---|---|---|---|
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 七列与小时刻度同时成立 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_rendersSevenColumnsAndHourRuler | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 紧凑小时刻度为日期列让宽 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_compactHourLabels_leaveWidthToDateColumns | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 小时泳道高度按可读性增大 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 外观参数：小时跨度 72，泳道与全天标题字号 12 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 时间轴不画满横向小时格线 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_noHourGridLines_leaveCleanSwimlanes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 泳道与全天字号紧凑但语义完整 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 外观参数：小时跨度 72，泳道与全天标题字号 12 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 空周仍保留泳道与刻度 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_emptyWeek_keepsGrid | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 纵向滚动不翻周 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_verticalScrollDoesNotChangeWeek | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 按分钟定位任务 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_positionsByBusinessMinute | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 周任务块为无边框浅色矩形 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekBlock_usesLowSaturationTint | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_keepsBusinessWallClockMinutes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 深夜任务仍可定位 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsLateNightSegment | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 缺失时刻如实失败 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_missingTimeFailsWithoutPlaceholder | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 普通块进详情而聚合块进浮窗 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapsNameWithinBlockBounds | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapDoesNotMoveTimeGeometry | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 续接提示不占名称列 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_continuationMarkDoesNotConsumeNameWidth | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 聚合块不显示单条任务名 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 完全相同的时段只有 +2，不画任一任务普通条 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 两日任务分段 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsCrossDayAtBusinessMidnight | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 跨多日的首末边界留泳道、中间整日到顶部 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 周边界续接 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_clipsToWeekAndMarksContinuation | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 结束于午夜不进入次日 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_endAtMidnight_hasNoNextDaySegment | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 零时长任务可见 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_zeroDurationMarkerStaysAtStart | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 同日多段普通块 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | weekGrid_sameDayMultiplePieces_withPlus2 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务按真实边界分段 | 部分重叠只聚合交集 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 部分重叠只拆出冲突段，被完全覆盖的任务没有普通条 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务按真实边界分段 | 真实端点相接不计重叠 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 端点相接不算重叠，两个任务都保留普通条 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠聚合计数与不吞并 | 完全重叠只显示 +2 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 完全相同的时段只保留聚合区段，不保留任一任务普通条 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠聚合计数与不吞并 | 一长任务多处独立 +2 且中间仍显示 A | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 多个分离冲突各自分段，不合并成一条长冲突 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠聚合计数与不吞并 | 起止变化时 +n 随区间准确改变 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 传递重叠按三个真实边界分段，不完全覆盖的尾段保留 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠分段排除端点与全天对象 | 正常相交任务仍计入该段 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | weekOverlap_normalIntersection_counts | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠分段排除端点与全天对象 | 最小矩形与零时长不参与统计 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 零时长标记不参与重叠拆分，也不虚构时长 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠分段排除端点与全天对象 | 全天任务不参与泳道聚合 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 完整全天任务不参与下方冲突，也不因冲突被拆成普通条 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 聚合块与相邻任务条的连续适配 | 聚合块与相邻块连续贴合 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 部分重叠：10:00 显示 +2，B 无普通条，标记占满泳道宽 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 聚合块与相邻任务条的连续适配 | 窄屏色标仍可辨认 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapBlock_narrowScale_showsColorTabs | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 短任务提升高度仍不覆盖 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_minimumHitRect_noOverlapCount | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 一分钟端点相接不并排且语义可定位 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | weekGrid_oneMinuteEndpoints_notPlus2_semanticsLocatable | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 日终短任务留在画布内 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_dayEndMinimumRect_clipsToCanvas | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 零时长任务可见且语义完整 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | weekGrid_zeroDurationMarkerStaysAtStart_semanticsClickable | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗锚定与尺寸 | 浮窗锚定且不遮挡所点聚合块 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗锚定与尺寸 | 窄屏与大字号边界不溢出 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_narrowScale_staysInSafeArea | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗任务清单 | 打开浮窗列出此段确切任务 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗任务清单 | 跨多个聚合段的任务保持真实起止与顺序 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗任务清单 | 段外任务不进入浮窗 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_excludesOutsideTasks | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 点项进详情并返回保留滚动 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_detailUsesFieldPageActionsAndRealDeps<br>浮窗任务行打开详情，返回后仍是周视图 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 浮窗详情复用依赖快照并显示真实内容 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_detailUsesFieldPageActionsAndRealDeps | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 关闭浮窗回到原泳道 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击浮窗外关闭并回到周视图，不误进日视图 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 读屏与键盘可操作 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_a11y_focusSemantics48dp | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 今天保留黄色提示 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 选中日期没有黑色圈或框 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 月视图去掉所选日黑色圆圈，今天仍为黄色，点击日期仍进周 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 今天与选中同日不叠加轮廓 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | calendarDateMarker_todaySelected_noDoubleOutline | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 日期点击与日视图不变 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 窄屏与大字号不因去轮廓而溢出 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | calendarDateMarker_narrowScale_noOverflow | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 有授权待审核任务时启用并进入带筛选总表 | pandora_actions/test/field/home/home_review_entry_test.dart | 授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 无授权待审核任务时保持禁用 | pandora_actions/test/field/home/home_review_entry_test.dart | 加载中、真实空结果、失败三种状态可区分且失败不当成 0 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 注入回调后进入 | pandora_actions/test/field/home/home_review_entry_test.dart | 授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 未注入回调时禁用 | pandora_actions/test/field/home/home_page_test.dart | bell_disabledWithoutProbeOrAction | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 加载中与读取失败不伪装成空 | pandora_actions/test/field/home/home_review_entry_test.dart | 加载中、真实空结果、失败三种状态可区分且失败不当成 0 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 返回或刷新后重算资格 | pandora_actions/test/field/home/home_review_entry_test.dart | 下拉刷新重算，旧请求迟到不能覆盖新结果 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 会话切换不继承旧资格 | pandora_actions/test/field/home/home_review_entry_test.dart | 账号切换后旧账号迟到响应不能启用新账号铃铛 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 资格与列表竞态为空仍显示空态 | pandora_actions/test/field/home/home_review_entry_test.dart | 预选待审核后真实为空仍显示空态，失败可重试且保留筛选 | 历史（当时运行，未重跑） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 只可见不等于有审核资格 | pandora_actions/test/field/home/home_review_entry_test.dart | bell_visibleButNotReviewable_doesNotGrantReviewActions | 历史（当时运行，未重跑） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 逐级返回 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 历史（当时运行，未重跑） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 详情始终顶层可见 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 历史（当时运行，未重跑） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 依赖跨根路由仍可用 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 历史（当时运行，未重跑） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 权限变化或刷新失败后的返回 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | homeExpanded_detailReturn_removedTaskNotShown<br>homeExpanded_detailReturn_deniedClearsOldItems<br>homeExpanded_sessionInvalidated_detailHidden | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 待审核入口复用任务总表并预选状态 | 从首页铃铛进入时只预选待审核 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_selectsOnlyPending_firstRequestPending | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 待审核入口复用任务总表并预选状态 | 日历入口仍默认全选 | pandora_actions/test/field/home/home_review_entry_test.dart | 普通打开任务总表仍默认全选，不携带 status 查询 | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 待审核入口复用任务总表并预选状态 | 预选状态不授予审核动作 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_doesNotAddReviewActions | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 预选状态下的空态、失败与返回 | 预选列表正常显示并可返回 | pandora_actions/test/field/home/home_review_entry_test.dart | pendingPreset_visibleList_returnsHome | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 预选状态下的空态、失败与返回 | 状态变化后为空仍显示真实空态 | pandora_actions/test/field/home/home_review_entry_test.dart | 预选待审核后真实为空仍显示空态，失败可重试且保留筛选 | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 预选状态下的空态、失败与返回 | 读取失败与重试保留筛选 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_failureRetryKeepsFilter | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 关闭部分状态 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | 生成三个不同任务的图标卡片示例 | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 全部熄灭与重新点亮 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | 生成三个不同任务的图标卡片示例 | 历史（当时运行，未重跑） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 未知或空初始状态回退全选 | pandora_actions/test/field/home/home_review_entry_test.dart | pendingPreset_unknownStatusFallsBackToAll | 历史（当时运行，未重跑） |

## Coverage Notes

- 本表是历史映射，不代表当前 75 个 Scenario 全覆盖：原表 73 行对应当时 delta；当前 delta 有 75 个 Scenario，缺「闭区间日末的全天任务进入顶部全天区」「详情状态在读取后变化」，已在下方给出当前定位（未执行）。
- 按精确字符串核对，表内 32 个具名定位在当前测试树中已不存在（如 `外观参数：小时跨度 72`、`weekGrid_sameDayMultiplePieces_withPlus2`、旧 `pendingPreset_*`）。代表性旧名可在历史提交中找到，说明是历史测试而非凭空编造；但不得当作当前存在性或通过证明。
- 历史证据（仅适用于当时源版本）：calendar 聚焦 251；最终整合全量 2479 通过 + overlap 定向 33 + API 标签名 12/浮窗 22；bell core 53；home/navigation 229；`home_expanded_navigation_test` 5 + `home_controller_test` 26。详见 `verify.md` 与当时缓存报告。
- 文件位置：calendar 文件当时已通过 fast-forward 整合到主 FIX 分支；本表路径是当时工作树记录，不是当前测试存在性清单。
- 外观参数当时为 72dp/12sp；当前主规格与测试为 36dp。旧测试名「外观参数：小时跨度 72」在当前树不存在；不得据此声称 72 当前有效。
- `verify.md` 的 `DECISION: PASS_WITH_WARNINGS`、2479 项与 tasks 30/30 都是当时记录；本轮未重跑，也不追加通过声明。

## 当前补充映射（未执行）

下表只补当前 delta 中历史表缺失的两个 Scenario；`当前定位存在（未执行）` 表示已在当前测试代码中找到对应具名断言，不代表运行通过。

| Requirement | Scenario | Test File | Test Name | Status |
|---|---|---|---|---|
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 闭区间日末的全天任务进入顶部全天区 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_allDay_singleDayEndingAtLastMillisecond; weekGrid_allDay_crossDayLastDayEndingAtLastMillisecond | 当前定位存在（未执行） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 详情状态在读取后变化 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | 详情状态与摘要不一致时按已选状态复核，不显示在错误筛选结果中 | 当前定位存在（未执行） |
